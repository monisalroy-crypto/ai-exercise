import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/sms.dart' show quietly;
import '../../domain/kids_games.dart';
import '../../pose/form_rules.dart';

/// Picks a camera game. Shown on Today for children and in Progress for everyone.
class KidsGamesScreen extends StatelessWidget {
  const KidsGamesScreen({super.key});

  static const _icons = {
    KidsGame.bubbles: Icons.bubble_chart_outlined,
    KidsGame.freeze: Icons.music_note_outlined,
    KidsGame.mirror: Icons.accessibility_new,
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Camera games')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Lean the phone against something so it can see your whole body, then step back 2 to 3 metres. '
            'Clear a space around you first. The camera follows one player at a time, so take turns.',
            style: text.bodyLarge,
          ),
          const SizedBox(height: 4),
          Text('Nothing is recorded. The phone only looks for body points while you play.', style: text.bodySmall),
          const SizedBox(height: 12),
          for (final g in KidsGame.values)
            Card(
              child: ListTile(
                leading: Icon(_icons[g]),
                title: Text(g.title),
                subtitle: Text(g.how),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/kids-games/${g.name}'),
              ),
            ),
        ],
      ),
    );
  }
}

/// One game, full screen, with the camera.
class KidsGamePlayScreen extends StatefulWidget {
  const KidsGamePlayScreen({super.key, required this.game});
  final KidsGame game;

  @override
  State<KidsGamePlayScreen> createState() => _KidsGamePlayScreenState();
}

class _KidsGamePlayScreenState extends State<KidsGamePlayScreen> {
  CameraController? _camera;
  CameraDescription? _description;
  final _detector = PoseDetector(options: PoseDetectorOptions());
  final _tts = FlutterTts();
  String? _error;
  bool _busy = false;
  DateTime _last = DateTime.now();
  Skeleton _skeleton = const {};

  final _bubbles = BubbleGame();
  final _freeze = FreezeGame();
  final _mirror = MirrorGame();

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    quietly(_tts.setSpeechRate(0.5));
    _start();
  }

  void _say(String s) => quietly(_tts.speak(s));

  Future<void> _start() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        setState(() => _error = 'No camera found on this phone.');
        return;
      }
      _description = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => cams.first);
      final c = CameraController(
        _description!,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await c.initialize().timeout(const Duration(seconds: 15));
      await c.startImageStream(_onFrame);
      if (!mounted) return;
      setState(() => _camera = c);
      _say(widget.game.how);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e.code.contains('Denied') || e.code.contains('ermission')
            ? 'Camera permission is off. Turn it on in your phone\'s Settings > Apps > AI Exercise > Permissions > Camera.'
            : 'Could not start the camera.',
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not start the camera. Close other camera apps and try again.');
    }
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_busy || !mounted) return;
    _busy = true;
    try {
      final sensor = _description!.sensorOrientation % 360;
      final rotation = InputImageRotationValue.fromRawValue(sensor) ?? InputImageRotation.rotation0deg;
      final plane = image.planes.first;
      final poses = await _detector.processImage(
        InputImage.fromBytes(
          bytes: plane.bytes,
          metadata: InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: rotation,
            format: InputImageFormat.nv21,
            bytesPerRow: plane.bytesPerRow,
          ),
        ),
      );
      final turned = rotation == InputImageRotation.rotation90deg || rotation == InputImageRotation.rotation270deg;
      final w = (turned ? image.height : image.width).toDouble();
      final h = (turned ? image.width : image.height).toDouble();
      Skeleton raw = const {};
      if (poses.isNotEmpty) {
        final lm = poses.first.landmarks;
        raw = {
          for (final j in Joint.values)
            if (lm[PoseLandmarkType.values.byName(j.name)] case final p?) j: Point(p.x, p.y, p.likelihood),
        };
      }
      final s = normalise(raw, w, h, mirror: _description!.lensDirection == CameraLensDirection.front);
      final now = DateTime.now();
      final dt = (now.difference(_last).inMilliseconds / 1000).clamp(0.0, 0.5);
      _last = now;
      _play(s, dt);
      if (mounted) setState(() => _skeleton = s);
    } catch (_) {
      // Skip a bad frame.
    } finally {
      _busy = false;
    }
  }

  void _play(Skeleton s, double dt) {
    switch (widget.game) {
      case KidsGame.bubbles:
        final n = _bubbles.step(s, dt);
        if (n > 0) quietly(HapticFeedback.lightImpact());
      case KidsGame.freeze:
        final changed = _freeze.step(s, dt);
        if (changed == FreezePhase.freeze) _say('Freeze!');
        if (changed == FreezePhase.dance) _say('Dance!');
      case KidsGame.mirror:
        if (_mirror.step(s, dt)) _say('Great! Next shape');
    }
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    _camera?.stopImageStream().catchError((_) {});
    _camera?.dispose();
    _detector.close();
    quietly(_tts.stop());
    super.dispose();
  }

  String get _score => switch (widget.game) {
    KidsGame.bubbles => '${_bubbles.popped} popped',
    KidsGame.freeze => '${_freeze.statues} statues',
    KidsGame.mirror => '${_mirror.matched} shapes',
  };

  String get _prompt => switch (widget.game) {
    KidsGame.bubbles => 'Pop the bubbles!',
    KidsGame.freeze =>
      _freeze.phase == FreezePhase.dance
          ? 'Dance!'
          : _freeze.wobbledThisTime
          ? 'Freeze! (a little wobble)'
          : 'Freeze!',
    KidsGame.mirror => _mirror.shape.name,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.game.title)),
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
                    child: LayoutBuilder(
                      builder: (context, box) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: widget.game == KidsGame.bubbles
                            ? (d) {
                                final hit = _bubbles.tapAt(
                                  d.localPosition.dx / box.maxWidth,
                                  d.localPosition.dy / box.maxHeight,
                                );
                                if (hit) {
                                  quietly(HapticFeedback.lightImpact());
                                  setState(() {});
                                }
                              }
                            : null,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CameraPreview(_camera!),
                            CustomPaint(
                              painter: GamePainter(
                                game: widget.game,
                                skeleton: _skeleton,
                                bubbles: _bubbles.bubbles,
                                shape: _mirror.shape,
                                hold: _mirror.progress,
                                bubbleColor: scheme.primaryContainer,
                                lineColor: scheme.tertiary,
                              ),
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
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(child: Text(_prompt, style: text.titleLarge)),
                          Text(_score, style: text.titleMedium),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_skeleton.isEmpty || widget.game == KidsGame.bubbles)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 24,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          _skeleton.isEmpty
                              ? (widget.game == KidsGame.bubbles
                                    ? 'Stand the phone up and step back so it can see all of you. Or tap the bubbles.'
                                    : 'Step back so the phone can see all of you')
                              : 'The white dots are your hands and feet. Move them onto a bubble, or tap it.',
                          style: text.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Draws bubbles, the shape to copy, and the player's own outline on top of the camera.
class GamePainter extends CustomPainter {
  GamePainter({
    required this.game,
    required this.skeleton,
    required this.bubbles,
    required this.shape,
    required this.hold,
    required this.bubbleColor,
    required this.lineColor,
  });
  final KidsGame game;
  final Skeleton skeleton;
  final List<Bubble> bubbles;
  final Shape shape;
  final double hold;
  final Color bubbleColor;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    Offset at(double x, double y) => Offset(x * size.width, y * size.height);
    if (game == KidsGame.bubbles) {
      final fill = Paint()..color = bubbleColor.withValues(alpha: 0.55);
      final ring = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      for (final b in bubbles) {
        final r = b.radius * size.width;
        canvas.drawCircle(at(b.x, b.y), r, fill);
        canvas.drawCircle(at(b.x, b.y), r, ring);
      }
    }
    if (game == KidsGame.mirror) _drawShape(canvas, size);
    // Hands and feet, so children can see what pops.
    final dot = Paint()..color = Colors.white;
    for (final j in BubbleGame.poppers) {
      if (skeleton[j] case final p? when p.likelihood >= 0.5) canvas.drawCircle(at(p.x, p.y), 10, dot);
    }
  }

  /// A small figure in the corner showing the shape, mirrored like the camera so it reads like a mirror.
  void _drawShape(Canvas canvas, Size size) {
    final box = Rect.fromLTWH(size.width - 130, size.height - 170, 110, 150);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(12)),
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );
    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final cx = box.center.dx;
    final neck = Offset(cx, box.top + 45);
    final hip = Offset(cx, box.top + 95);
    canvas.drawCircle(Offset(cx, box.top + 28), 12, line);
    canvas.drawLine(neck, hip, line);
    canvas.drawLine(hip, Offset(cx - 18, box.bottom - 12), line);
    canvas.drawLine(hip, Offset(cx + 18, box.bottom - 12), line);
    // Mirror view: the player's left arm shows on the left of the screen.
    for (final (deg, side) in [(shape.left, -1.0), (shape.right, 1.0)]) {
      final rad = deg * math.pi / 180;
      final shoulder = Offset(cx + side * 10, neck.dy + 4);
      canvas.drawLine(shoulder, shoulder + Offset(side * math.sin(rad) * 40, math.cos(rad) * 40), line);
    }
    // Hold bar.
    final bar = Rect.fromLTWH(box.left + 10, box.bottom - 6, (box.width - 20) * hold, 4);
    canvas.drawRect(bar, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(GamePainter old) => true;
}
