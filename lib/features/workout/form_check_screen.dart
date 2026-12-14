import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/watch_link.dart';
import '../../domain/exercise_library.dart';
import '../../domain/models.dart';
import '../../domain/plan_builder.dart';
import '../../pose/camera_setup.dart';
import '../../pose/form_rules.dart';
import '../../pose/rep_replay.dart';
import 'rep_replay_screen.dart';
import '../../pose/recognize.dart';
import '../../state/providers.dart';

/// Live camera form check. Frames are analysed on the phone by ML Kit and
/// thrown away; nothing is recorded or uploaded. Pops with the form score.
///
/// With no [exercise] the camera watches for a few seconds and guesses the move, then asks before counting.
class FormCheckScreen extends ConsumerStatefulWidget {
  const FormCheckScreen({super.key, required this.exercise});
  final Exercise? exercise;

  @override
  ConsumerState<FormCheckScreen> createState() => _FormCheckScreenState();
}

class _FormCheckScreenState extends ConsumerState<FormCheckScreen> {
  CameraController? _camera;
  CameraDescription? _description;
  final _detector = PoseDetector(options: PoseDetectorOptions());
  final _tts = FlutterTts();
  late Exercise? _exercise = widget.exercise;
  late FormRule? _rule = _exercise == null ? null : ruleFor(_exercise!.formCheck!);

  // Setup guide: shown until framing, distance, light and facing have all been right for a moment.
  bool _setupDone = false;
  DateTime? _setupGoodSince;
  List<SetupItem> _setup = const [];

  // Finding the person's own range.
  RangeRecorder? _recorder;

  // Guessing the move when none was chosen.
  final _recognizer = ExerciseRecognizer();
  Exercise? _offer;
  String? _offerNote;
  final _declined = <String>{};

  // Skeleton-only recording of recent reps, for "watch that rep again". Memory only, never saved.
  final _replay = RepRecorder();
  late final _buzzer = WatchBuzzer(ref.read(watchLinkProvider).buzz);

  bool _busy = false;
  String? _error;
  Skeleton _skeleton = const {};
  Size _imageSize = Size.zero;
  FormFeedback? _feedback;
  String? _lastSpoken;
  DateTime _lastSpokenAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastFrame = DateTime.now();
  bool _useFront = true;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _tts.setSpeechRate(0.5);
    _applyPrefs();
    _start();
  }

  void _applyPrefs() {
    final r = _rule;
    if (r == null) return;
    r.tempo = ref.read(tempoProvider);
    r.calibration = r is HoldRule ? null : ref.read(rangesProvider)[r.id]?.lastOrNull;
  }

  String get _hint => _rule?.setupHint ?? 'Stand 2 to 3 metres away with your whole body in view, then start moving.';

  Future<void> _start() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        setState(() => _error = 'No camera found on this phone.');
        return;
      }
      final wanted = _useFront ? CameraLensDirection.front : CameraLensDirection.back;
      _description = cams.firstWhere((c) => c.lensDirection == wanted, orElse: () => cams.first);
      final controller = CameraController(
        _description!,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await controller.initialize().timeout(const Duration(seconds: 15));
      await controller.startImageStream(_onFrame);
      if (!mounted) return;
      setState(() => _camera = controller);
      _say(_hint, force: true);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e.code.contains('Denied') || e.code.contains('ermission')
            ? 'Camera permission is off. Turn it on in your phone\'s Settings > Apps > AI Exercise > Permissions > Camera, then come back.'
            : 'Could not start the camera.\n\nDetails: ${e.code} ${e.description ?? ''}',
      );
    } on TimeoutException {
      if (!mounted) return;
      setState(() => _error = 'The camera took too long to start. Close other camera apps and try again.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Could not start the camera.\n\nDetails: $e');
    }
  }

  Future<void> _switchCamera() async {
    final old = _camera;
    setState(() {
      _camera = null;
      _useFront = !_useFront;
    });
    await old?.stopImageStream();
    await old?.dispose();
    await _start();
  }

  InputImageRotation _rotation() {
    final sensor = _description!.sensorOrientation;
    // Screen is locked to portrait, so device rotation is 0.
    final degrees = _description!.lensDirection == CameraLensDirection.front ? sensor % 360 : (sensor + 360) % 360;
    return InputImageRotationValue.fromRawValue(degrees) ?? InputImageRotation.rotation0deg;
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_busy || _paused || !mounted) return;
    _busy = true;
    try {
      final rotation = _rotation();
      final plane = image.planes.first;
      final input = InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.nv21,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
      final poses = await _detector.processImage(input);
      final now = DateTime.now();
      final dt = now.difference(_lastFrame).inMilliseconds / 1000;
      _lastFrame = now;

      final upright = rotation == InputImageRotation.rotation90deg || rotation == InputImageRotation.rotation270deg
          ? Size(image.height.toDouble(), image.width.toDouble())
          : Size(image.width.toDouble(), image.height.toDouble());

      Skeleton skeleton = const {};
      if (poses.isNotEmpty) {
        final lm = poses.first.landmarks;
        skeleton = {
          for (final j in Joint.values)
            if (lm[PoseLandmarkType.values.byName(j.name)] case final p?) j: Point(p.x, p.y, p.likelihood),
        };
      }
      final rule = _rule;
      FormFeedback? fb;
      if (!_setupDone) {
        final setup = checkSetup(skeleton, rule, width: upright.width, height: upright.height);
        if (setupReady(setup)) {
          _setupGoodSince ??= now;
          if (now.difference(_setupGoodSince!).inMilliseconds >= 1500) {
            _setupDone = true;
            _say(rule == null ? 'All set. Start moving' : 'All set. Start when you are ready', force: true);
          }
        } else {
          _setupGoodSince = null;
          final firstBad = setup.firstWhere((i) => !i.ok);
          _say(firstBad.fix);
        }
        if (mounted) setState(() => _setup = setup);
      }
      if (_recorder != null) {
        _recorder!.add(skeleton);
      } else if (rule == null) {
        if (_setupDone && _offer == null && skeleton.isNotEmpty) _watchForMove(skeleton);
      } else if (_setupDone) {
        fb = skeleton.isEmpty
            ? FormFeedback(reps: rule.reps, cue: 'Step into view', score: rule.score, inFrame: false)
            : rule.update(skeleton, dtSeconds: dt.clamp(0.0, 0.5));
        if (skeleton.isNotEmpty) _replay.add(skeleton, now, cue: fb.cue);
        if (fb.repJustCompleted) {
          _replay.repDone(fb.reps);
          _say('${fb.reps}', force: true);
          _buzzer.rep();
        }
        if (fb.cue != null) {
          _say(fb.cue!);
          if (fb.inFrame) _buzzer.tip(fb.cue!, now);
        }
      }

      if (mounted) {
        setState(() {
          _skeleton = skeleton;
          _imageSize = upright;
          if (fb != null) _feedback = fb;
        });
      }
    } catch (_) {
      // Skip a bad frame; the next one usually works.
    } finally {
      _busy = false;
    }
  }

  void _watchForMove(Skeleton skeleton) {
    _recognizer.add(skeleton);
    final g = _recognizer.guess;
    if (g == null || _declined.contains(g)) return;
    final e = _exerciseFor(g);
    if (e == null) {
      // Recognised, but not one of this person's safe moves: say so and don't count it.
      _declined.add(g);
      _offerNote =
          'That looks like ${recognizableMoves[g]!.toLowerCase()}, which isn\'t in your safe moves, so I won\'t count it.';
      _say(_offerNote!, force: true);
      return;
    }
    _offer = e;
    _offerNote = null;
    _say('Looks like ${e.name}. Tap yes to count it.', force: true);
  }

  /// The person's own exercise for a recognised move: one in their plan first, else any library move that suits them.
  Exercise? _exerciseFor(String ruleId) {
    final profile = ref.read(activeProfileProvider);
    if (profile == null) return null;
    final suits = suitsPerson(profile);
    final plan = ref.read(planProvider);
    final inPlan = [
      for (final d in plan?.days ?? const <PlanDay>[])
        for (final p in d.all)
          if (p.exercise.formCheck == ruleId && suits(p.exercise)) p.exercise,
    ];
    return inPlan.firstOrNull ?? exercisesById.values.where((e) => e.formCheck == ruleId && suits(e)).firstOrNull;
  }

  void _acceptOffer() {
    final e = _offer!;
    setState(() {
      _exercise = e;
      _rule = ruleFor(e.formCheck!);
      _offer = null;
      _feedback = null;
    });
    _applyPrefs();
    _say('Counting ${e.name}', force: true);
  }

  void _declineOffer() {
    final id = _offer?.formCheck;
    setState(() {
      if (id != null) _declined.add(id);
      _offer = null;
    });
    _recognizer.reset();
  }

  void _startRange() {
    final r = _rule;
    if (r == null) return;
    setState(() => _recorder = RangeRecorder(ruleFor(r.id)!));
    _say('Move slowly through your comfortable range, 3 times. Only go as far as feels OK.', force: true);
  }

  Future<void> _finishRange() async {
    final r = _rule;
    final c = _recorder?.result(DateTime.now());
    if (r == null || c == null) return;
    await ref.read(rangesProvider.notifier).add(r.id, c);
    r.calibration = c;
    setState(() => _recorder = null);
    _say(
      r.usingPersonalRange
          ? 'Saved. Reps now count to your own range.'
          : 'Saved. Your range already covers a full rep.',
      force: true,
    );
  }

  Future<void> _pickTempo() async {
    final current = ref.read(tempoProvider);
    final picked = await showDialog<Tempo>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Rep speed'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              'Slower reps are safer and work the muscle more. The camera says "slow down" when a rep is quicker than this. Quick moves like jumping jacks are never timed.',
            ),
          ),
          for (final t in Tempo.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, t),
              child: Row(
                children: [
                  Icon(t == current ? Icons.check_circle : Icons.circle_outlined, size: 20),
                  const SizedBox(width: 12),
                  Expanded(child: Text(tempoLabel(t))),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked == null) return;
    await ref.read(tempoProvider.notifier).set(picked);
    _rule?.tempo = picked;
  }

  void _say(String text, {bool force = false}) {
    if (!ref.read(settingsProvider).voiceCues) return;
    final now = DateTime.now();
    if (!force && text == _lastSpoken && now.difference(_lastSpokenAt).inSeconds < 6) return;
    if (!force && now.difference(_lastSpokenAt).inMilliseconds < 2500) return;
    _lastSpoken = text;
    _lastSpokenAt = now;
    _tts.speak(text);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    _camera?.stopImageStream().catchError((_) {});
    _camera?.dispose();
    _detector.close();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fb = _feedback;
    final rule = _rule;
    final isHold = rule is HoldRule;
    final scheme = Theme.of(context).colorScheme;
    final ranges = rule == null ? const <RangeCalibration>[] : ref.watch(rangesProvider)[rule.id] ?? const [];
    final tempo = ref.watch(tempoProvider);
    final showTempo = rule != null && !isHold && rule.checksTempo && tempo != Tempo.off;
    return Scaffold(
      appBar: AppBar(
        title: Text(_exercise == null ? 'Camera: just move' : 'Form check: ${_exercise!.name}'),
        actions: [
          IconButton(
            tooltip: 'Switch camera',
            icon: const Icon(Icons.cameraswitch_outlined),
            onPressed: _camera == null ? null : _switchCamera,
          ),
          if (rule != null && !isHold)
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (v) async {
                switch (v) {
                  case 'range':
                    _startRange();
                  case 'standard':
                    await ref.read(rangesProvider.notifier).clear(rule.id);
                    rule.calibration = null;
                    setState(() {});
                  case 'tempo':
                    await _pickTempo();
                  case 'setup':
                    setState(() {
                      _setupDone = false;
                      _setupGoodSince = null;
                    });
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'range', child: Text('Find my range')),
                if (ranges.isNotEmpty) const PopupMenuItem(value: 'standard', child: Text('Use the standard range')),
                const PopupMenuItem(value: 'tempo', child: Text('Rep speed')),
                const PopupMenuItem(value: 'setup', child: Text('Check my setup again')),
              ],
            ),
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)),
            )
          : _camera == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: AspectRatio(
                    aspectRatio: 1 / _camera!.value.aspectRatio,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CameraPreview(_camera!),
                        CustomPaint(
                          painter: SkeletonPainter(
                            _skeleton,
                            _imageSize,
                            mirror: _description?.lensDirection == CameraLensDirection.front,
                            color: fb?.cue == null ? Colors.greenAccent : Colors.orangeAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      if (rule != null)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                                  children: [
                                    _Big(
                                      isHold ? '${(fb?.holdSeconds ?? 0).toStringAsFixed(0)}s' : '${fb?.reps ?? 0}',
                                      isHold ? 'good hold' : 'reps',
                                    ),
                                    _Big(
                                      fb?.score == null ? '–' : '${fb!.score}%',
                                      fb?.score == null ? 'form: not checked yet' : 'form',
                                    ),
                                    if (showTempo)
                                      _Big(
                                        rule.lastRepSeconds == null
                                            ? '–'
                                            : '${rule.lastRepSeconds!.toStringAsFixed(1)}s',
                                        'last rep',
                                      ),
                                  ],
                                ),
                                if (ranges.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    rangeLine(ranges, usingPersonal: rule.usingPersonalRange),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      Material(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => setState(() => _paused = !_paused),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.circle, size: 10, color: _paused ? Colors.amber : Colors.redAccent),
                                const SizedBox(width: 6),
                                Text(
                                  _paused ? 'Paused · tap to resume' : 'Camera on · stays on this phone · tap to pause',
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      if (!_setupDone)
                        SetupGuideCard(hint: _hint, items: _setup, onSkip: () => setState(() => _setupDone = true))
                      else if (_recorder != null)
                        _RangeCard(
                          recorder: _recorder!,
                          onCancel: () => setState(() => _recorder = null),
                          onDone: _finishRange,
                        )
                      else if (_offer != null)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              spacing: 12,
                              children: [
                                Text(
                                  'Looks like: ${_offer!.name}',
                                  style: Theme.of(context).textTheme.titleLarge,
                                  textAlign: TextAlign.center,
                                ),
                                Row(
                                  spacing: 12,
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: _declineOffer,
                                        child: const Text('No, keep watching'),
                                      ),
                                    ),
                                    Expanded(
                                      child: FilledButton(onPressed: _acceptOffer, child: const Text('Yes, count it')),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Semantics(
                          liveRegion: true,
                          child: Card(
                            color: fb?.cue == null ? scheme.primaryContainer : scheme.tertiaryContainer,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                rule == null
                                    ? (_offerNote ??
                                          'Start your exercise. I\'ll guess it in a few seconds. I know: '
                                              '${recognizableMoves.values.join(', ').toLowerCase()}.')
                                    : fb?.cue ?? (fb == null ? rule.setupHint : 'Looking good'),
                                style: Theme.of(context).textTheme.titleLarge,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                      if (_replay.clips.isNotEmpty)
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.replay),
                            label: Text(
                              _replay.worst == null ? 'Watch a rep again' : 'Watch rep ${_replay.worst!.number} again',
                            ),
                            onPressed: () {
                              setState(() => _paused = true);
                              Navigator.of(context)
                                  .push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => RepReplayScreen(
                                        clips: List.of(_replay.clips),
                                        start: _replay.worst,
                                        mirror: _useFront,
                                        imageSize: _imageSize,
                                      ),
                                    ),
                                  )
                                  .then((_) {
                                    if (mounted) setState(() => _paused = false);
                                  });
                            },
                          ),
                        ),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(onPressed: () => context.pop(rule?.score), child: const Text('Finish')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// "Your range" line: how much movement the latest range covers, and how that compares with the first time.
String rangeLine(List<RangeCalibration> ranges, {required bool usingPersonal}) {
  final last = ranges.last;
  final first = ranges.first;
  final now = 'Your range: ${last.span.round()}° of movement';
  final change = ranges.length < 2
      ? ''
      : ' (first time ${first.span.round()}° on ${first.date.day} ${_months[first.date.month - 1]})';
  return '$now$change${usingPersonal ? '. Counting reps to your range.' : '.'}';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Checklist shown before counting starts, so the camera can actually see the move.
class SetupGuideCard extends StatelessWidget {
  const SetupGuideCard({super.key, required this.hint, required this.items, required this.onSkip});
  final String hint;
  final List<SetupItem> items;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Text('Get set up', style: Theme.of(context).textTheme.titleLarge),
              Text(hint),
              for (final i in items)
                Row(
                  spacing: 8,
                  children: [
                    Icon(
                      i.ok ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: i.ok ? scheme.primary : scheme.outline,
                      size: 20,
                    ),
                    Expanded(child: Text(i.ok ? i.label : '${i.label}: ${i.fix}')),
                  ],
                ),
              if (items.isEmpty) const Text('Looking for you…'),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: onSkip, child: const Text('Skip')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RangeCard extends StatelessWidget {
  const _RangeCard({required this.recorder, required this.onCancel, required this.onDone});
  final RangeRecorder recorder;
  final VoidCallback onCancel;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final ready = recorder.result(DateTime.now()) != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Text('Find my range', style: Theme.of(context).textTheme.titleLarge),
            const Text(
              'Move slowly through your comfortable range 3 times. Only go as far as feels OK, never into pain.',
              textAlign: TextAlign.center,
            ),
            Text('Movement seen so far: ${recorder.span.round()}°'),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: onCancel, child: const Text('Cancel')),
                ),
                Expanded(
                  child: FilledButton(onPressed: ready ? onDone : null, child: const Text('Save my range')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Big extends StatelessWidget {
  const _Big(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(value, style: Theme.of(context).textTheme.displaySmall),
      Text(label),
    ],
  );
}

const _bones = <(Joint, Joint)>[
  (Joint.leftShoulder, Joint.rightShoulder),
  (Joint.leftShoulder, Joint.leftElbow),
  (Joint.leftElbow, Joint.leftWrist),
  (Joint.rightShoulder, Joint.rightElbow),
  (Joint.rightElbow, Joint.rightWrist),
  (Joint.leftShoulder, Joint.leftHip),
  (Joint.rightShoulder, Joint.rightHip),
  (Joint.leftHip, Joint.rightHip),
  (Joint.leftHip, Joint.leftKnee),
  (Joint.leftKnee, Joint.leftAnkle),
  (Joint.rightHip, Joint.rightKnee),
  (Joint.rightKnee, Joint.rightAnkle),
];

class SkeletonPainter extends CustomPainter {
  SkeletonPainter(this.skeleton, this.imageSize, {required this.mirror, required this.color});
  final Skeleton skeleton;
  final Size imageSize;
  final bool mirror;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (skeleton.isEmpty || imageSize == Size.zero) return;
    final sx = size.width / imageSize.width;
    final sy = size.height / imageSize.height;
    Offset map(Point p) => Offset(mirror ? size.width - p.x * sx : p.x * sx, p.y * sy);
    final bone = Paint()
      ..color = color
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final dot = Paint()..color = Colors.white;
    for (final (a, b) in _bones) {
      final pa = skeleton[a], pb = skeleton[b];
      if (pa == null || pb == null || pa.likelihood < 0.5 || pb.likelihood < 0.5) continue;
      canvas.drawLine(map(pa), map(pb), bone);
    }
    for (final p in skeleton.values) {
      if (p.likelihood >= 0.5) canvas.drawCircle(map(p), 6, dot);
    }
  }

  @override
  bool shouldRepaint(SkeletonPainter old) =>
      old.skeleton != skeleton || old.color != color || old.imageSize != imageSize;
}
