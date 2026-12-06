import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models.dart';
import '../../pose/form_rules.dart';
import '../../state/providers.dart';

/// Live camera form check. Frames are analysed on the phone by ML Kit and
/// thrown away; nothing is recorded or uploaded. Pops with the form score.
class FormCheckScreen extends ConsumerStatefulWidget {
  const FormCheckScreen({super.key, required this.exercise});
  final Exercise exercise;

  @override
  ConsumerState<FormCheckScreen> createState() => _FormCheckScreenState();
}

class _FormCheckScreenState extends ConsumerState<FormCheckScreen> {
  CameraController? _camera;
  CameraDescription? _description;
  final _detector = PoseDetector(options: PoseDetectorOptions());
  final _tts = FlutterTts();
  late final FormRule _rule = ruleFor(widget.exercise.formCheck!)!;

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
    _start();
  }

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
      _say(_rule.setupHint, force: true);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.code.contains('Denied') || e.code.contains('ermission')
          ? 'Camera permission is off. Turn it on in your phone\'s Settings > Apps > AI Exercise > Permissions > Camera, then come back.'
          : 'Could not start the camera.\n\nDetails: ${e.code} ${e.description ?? ''}');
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
    final degrees = _description!.lensDirection == CameraLensDirection.front
        ? sensor % 360
        : (sensor + 360) % 360;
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

      final upright = rotation == InputImageRotation.rotation90deg ||
              rotation == InputImageRotation.rotation270deg
          ? Size(image.height.toDouble(), image.width.toDouble())
          : Size(image.width.toDouble(), image.height.toDouble());

      Skeleton skeleton = const {};
      if (poses.isNotEmpty) {
        final lm = poses.first.landmarks;
        skeleton = {
          for (final j in Joint.values)
            if (lm[PoseLandmarkType.values.byName(j.name)] case final p?)
              j: Point(p.x, p.y, p.likelihood),
        };
      }
      final fb = skeleton.isEmpty
          ? FormFeedback(
              reps: _rule.reps,
              cue: 'Step into view',
              score: _rule.score,
              inFrame: false,
            )
          : _rule.update(skeleton, dtSeconds: dt.clamp(0.0, 0.5));

      if (fb.repJustCompleted) _say('${fb.reps}', force: true);
      if (fb.cue != null) _say(fb.cue!);

      if (mounted) {
        setState(() {
          _skeleton = skeleton;
          _imageSize = upright;
          _feedback = fb;
        });
      }
    } catch (_) {
      // Skip a bad frame; the next one usually works.
    } finally {
      _busy = false;
    }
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
    final isHold = _rule is PlankRule;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('Form check: ${widget.exercise.name}'),
        actions: [
          IconButton(
            tooltip: 'Switch camera',
            icon: const Icon(Icons.cameraswitch_outlined),
            onPressed: _camera == null ? null : _switchCamera,
          ),
        ],
      ),
      body: _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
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
                  top: 112,
                  child: Material(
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
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: 16,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _Big(
                            isHold ? '${(fb?.holdSeconds ?? 0).toStringAsFixed(0)}s' : '${fb?.reps ?? 0}',
                            isHold ? 'good hold' : 'reps',
                          ),
                          _Big(fb?.score == null ? '–' : '${fb!.score}%', fb?.score == null ? 'form: not checked yet' : 'form'),
                        ],
                      ),
                    ),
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
                      Semantics(
                        liveRegion: true,
                        child: Card(
                          color: fb?.cue == null ? scheme.primaryContainer : scheme.tertiaryContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              fb?.cue ?? (fb == null ? _rule.setupHint : 'Looking good'),
                              style: Theme.of(context).textTheme.titleLarge,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => context.pop(_rule.score),
                          child: const Text('Finish'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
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
