import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../pose/body_scan.dart';
import '../../pose/form_rules.dart';
import '../../state/providers.dart';
import 'vault_image.dart';

enum _Step { intro, front, side, measure }

/// Front and side photo scan. Photos are analysed on the phone; they are kept
/// only if the person chooses, in the app's private folder.
class BodyScanScreen extends ConsumerStatefulWidget {
  const BodyScanScreen({super.key});

  @override
  ConsumerState<BodyScanScreen> createState() => _BodyScanScreenState();
}

class _BodyScanScreenState extends ConsumerState<BodyScanScreen> {
  _Step _step = _Step.intro;
  bool _keepPhotos = true;
  bool _showGhost = true;
  bool _useFront = true;
  CameraController? _camera;
  String? _error;
  int _countdown = 0;
  bool _working = false;
  final _detector = PoseDetector(
    options: PoseDetectorOptions(model: PoseDetectionModel.accurate, mode: PoseDetectionMode.single),
  );

  /// Last scan's photo for this step, if one was kept.
  String? get _ghostPath {
    final scans = [...ref.read(bodyScanProvider)]..sort((a, b) => a.date.compareTo(b.date));
    final last = scans.lastOrNull;
    final p = _step == _Step.front
        ? last?.frontPhoto
        : _step == _Step.side
        ? last?.sidePhoto
        : null;
    return p != null && File(p).existsSync() ? p : null;
  }

  ({double ratio, double shoulderTilt, double hipTilt})? _front;
  double? _side;
  String? _frontPath;
  String? _sidePath;

  final _waist = TextEditingController();
  final _hips = TextEditingController();
  final _chest = TextEditingController();
  final _arm = TextEditingController();

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    _camera?.dispose();
    _detector.close();
    for (final c in [_waist, _hips, _chest, _arm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _openCamera() async {
    setState(() => _error = null);
    try {
      final cams = await availableCameras();
      final wanted = _useFront ? CameraLensDirection.front : CameraLensDirection.back;
      final desc = cams.firstWhere((c) => c.lensDirection == wanted, orElse: () => cams.first);
      final c = CameraController(desc, ResolutionPreset.high, enableAudio: false);
      await c.initialize().timeout(const Duration(seconds: 15));
      if (!mounted) return;
      setState(() => _camera = c);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e is CameraException && e.code.contains('Denied')
            ? 'Camera permission is off. Turn it on in Settings > Apps > AI Exercise > Permissions > Camera.'
            : 'Could not start the camera. Details: $e',
      );
    }
  }

  Future<void> _capture() async {
    final cam = _camera;
    if (cam == null || _working) return;
    for (var i = 5; i > 0; i--) {
      if (!mounted) return;
      setState(() => _countdown = i);
      HapticFeedback.selectionClick();
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    if (!mounted) return;
    setState(() {
      _countdown = 0;
      _working = true;
      _error = null;
    });
    try {
      final file = await cam.takePicture();
      final poses = await _detector.processImage(InputImage.fromFilePath(file.path));
      Skeleton skeleton = const {};
      if (poses.isNotEmpty) {
        final lm = poses.first.landmarks;
        skeleton = {
          for (final j in Joint.values)
            if (lm[PoseLandmarkType.values.byName(j.name)] case final p?) j: Point(p.x, p.y, p.likelihood),
        };
      }
      if (_step == _Step.front) {
        final r = analyseFront(skeleton);
        if (r == null) {
          setState(
            () => _error = 'Couldn\'t see your shoulders and hips clearly. Step back so your whole body is in the picture and try again.',
          );
        } else {
          _front = r;
          _frontPath = await _keep(file, 'front');
          setState(() => _step = _Step.side);
        }
      } else {
        final r = analyseSide(skeleton);
        if (r == null) {
          setState(() => _error = 'Couldn\'t see your side clearly. Turn fully side-on, step back and try again.');
        } else {
          _side = r;
          _sidePath = await _keep(file, 'side');
          await _camera?.dispose();
          setState(() {
            _camera = null;
            _step = _Step.measure;
          });
        }
      }
    } catch (e) {
      setState(() => _error = 'Something went wrong taking the photo. Details: $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<String?> _keep(XFile file, String label) async {
    if (!_keepPhotos) {
      try {
        await File(file.path).delete();
      } catch (_) {}
      return null;
    }
    final pid = ref.read(activeProfileProvider)?.id ?? 'me';
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/scans/$pid');
    await dir.create(recursive: true);
    // Photos are kept encrypted on the phone.
    final dest = await ref
        .read(storageProvider)
        .savePhotoBytes(
          await File(file.path).readAsBytes(),
          '${dir.path}/${DateTime.now().millisecondsSinceEpoch}_$label',
        );
    try {
      await File(file.path).delete();
    } catch (_) {}
    return dest;
  }

  Future<void> _save() async {
    double? n(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '.'));
    final result = BodyScanResult(
      date: DateTime.now(),
      shoulderHipRatio: _front?.ratio,
      shoulderTiltDeg: _front?.shoulderTilt,
      hipTiltDeg: _front?.hipTilt,
      headForward: _side,
      frontPhoto: _frontPath,
      sidePhoto: _sidePath,
      waistCm: n(_waist),
      hipsCm: n(_hips),
      chestCm: n(_chest),
      armCm: n(_arm),
    );
    await ref.read(bodyScanProvider.notifier).add(result);
    if (mounted) context.pushReplacement('/body-progress');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Body scan')),
      body: SafeArea(
        child: switch (_step) {
          _Step.intro => _intro(),
          _Step.front || _Step.side => _cameraStep(),
          _Step.measure => _measure(),
        },
      ),
    );
  }

  Widget _intro() {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Track how your body changes', style: text.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          'Take a front photo and a side photo. The app estimates your shoulder and hip proportions and '
          'your posture, so you can compare scans over time. Repeat it every 4 weeks.',
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'This is a rough estimate from body points, not a medical measurement, and it can\'t measure body fat. '
              'For the most accurate progress, add tape-measure numbers at the end.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Tips: wear fitted clothes, stand 2 to 3 metres from the phone, use good light, and get your whole body in the picture.',
        ),
        SwitchListTile(
          title: const Text('Keep photos for before and after'),
          subtitle: const Text('Saved only inside this app on this phone. Never uploaded.'),
          value: _keepPhotos,
          onChanged: (v) => setState(() => _keepPhotos = v),
        ),
        SwitchListTile(
          title: const Text('Use the front (selfie) camera'),
          subtitle: const Text('Turn off if someone else is taking the photo.'),
          value: _useFront,
          onChanged: (v) => setState(() => _useFront = v),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          icon: const Icon(Icons.photo_camera),
          label: const Text('Start scan'),
          onPressed: () {
            setState(() => _step = _Step.front);
            _openCamera();
          },
        ),
      ],
    );
  }

  Widget _cameraStep() {
    final isFront = _step == _Step.front;
    final cam = _camera;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            isFront
                ? 'Step 1 of 2: face the camera, arms slightly away from your sides.'
                : 'Step 2 of 2: turn side-on to the camera and stand naturally.',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
        ),
        Expanded(
          child: _error != null && cam == null
              ? Center(
                  child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)),
                )
              : cam == null
              ? const Center(child: CircularProgressIndicator())
              : Stack(
                  alignment: Alignment.center,
                  children: [
                    AspectRatio(aspectRatio: 1 / cam.value.aspectRatio, child: CameraPreview(cam)),
                    // Faint copy of last time's photo, so the new one lines up for a fair comparison.
                    if (_showGhost && _ghostPath != null)
                      IgnorePointer(
                        child: AspectRatio(
                          aspectRatio: 1 / cam.value.aspectRatio,
                          child: Opacity(opacity: 0.3, child: VaultImage(_ghostPath!)),
                        ),
                      ),
                    if (_ghostPath != null)
                      Positioned(
                        bottom: 8,
                        child: FilterChip(
                          label: const Text('Line up with last photo'),
                          selected: _showGhost,
                          onSelected: (v) => setState(() => _showGhost = v),
                        ),
                      ),
                    if (_countdown > 0)
                      Text(
                        '$_countdown',
                        style: Theme.of(context).textTheme.displayLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          shadows: const [Shadow(blurRadius: 12)],
                        ),
                      ),
                    if (_working) const CircularProgressIndicator(),
                  ],
                ),
        ),
        if (_error != null && cam != null)
          Container(
            width: double.infinity,
            color: scheme.errorContainer,
            padding: const EdgeInsets.all(12),
            child: Text(_error!),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.timer_outlined),
              label: const Text('Take photo in 5 seconds'),
              onPressed: cam == null || _working || _countdown > 0 ? null : _capture,
            ),
          ),
        ),
      ],
    );
  }

  Widget _measure() {
    Widget field(TextEditingController c, String label) => TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: '$label (cm)'),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Tape measurements (optional)', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          'If you have a tape measure, these numbers show change much more accurately than photos. Skip any you don\'t want.',
        ),
        const SizedBox(height: 16),
        field(_waist, 'Waist, at the belly button'),
        const SizedBox(height: 12),
        field(_hips, 'Hips, widest point'),
        const SizedBox(height: 12),
        field(_chest, 'Chest'),
        const SizedBox(height: 12),
        field(_arm, 'Upper arm, relaxed'),
        const SizedBox(height: 24),
        FilledButton(onPressed: _save, child: const Text('Save scan')),
      ],
    );
  }
}
