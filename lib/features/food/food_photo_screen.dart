import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/food_recognizer.dart';

/// Take a photo of a meal; the phone guesses the dish (no internet, photo not kept).
/// Returns the dish name the person picked, or null.
class FoodPhotoScreen extends StatefulWidget {
  const FoodPhotoScreen({super.key, this.recognizer});

  /// For tests.
  final Future<FoodRecognizer?> Function()? recognizer;

  @override
  State<FoodPhotoScreen> createState() => _FoodPhotoScreenState();
}

class _FoodPhotoScreenState extends State<FoodPhotoScreen> {
  CameraController? _camera;
  FoodRecognizer? _model;
  bool _loading = true;
  bool _working = false;
  String? _error;
  Uint8List? _photo;
  List<FoodGuess>? _guesses;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final model = await (widget.recognizer ?? FoodRecognizer.load)();
    if (!mounted) return;
    setState(() {
      _model = model;
      _loading = false;
    });
    if (model != null) await _openCamera();
  }

  Future<void> _openCamera() async {
    try {
      final cams = await availableCameras();
      final desc = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
      final c = CameraController(desc, ResolutionPreset.medium, enableAudio: false);
      await c.initialize().timeout(const Duration(seconds: 15));
      if (!mounted) {
        c.dispose();
        return;
      }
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

  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _snap() async {
    final cam = _camera, model = _model;
    if (cam == null || model == null || _working) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final file = await cam.takePicture();
      final bytes = await file.readAsBytes();
      // The photo is only used for this guess; don't keep it.
      try {
        await File(file.path).delete();
      } catch (_) {}
      final guesses = await model.recognise(bytes);
      if (!mounted) return;
      setState(() {
        _photo = bytes;
        _guesses = guesses;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Couldn\'t take the photo. Details: $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Photo of your food')),
    body: SafeArea(child: _body(context)),
  );

  Widget _body(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_model == null) {
      return const _Message(
        'Food photos aren\'t available in this build. Update to the latest build, or search for the food instead.',
      );
    }
    if (_guesses != null) return _results(context);
    if (_error != null && _camera == null) return _Message(_error!);
    final cam = _camera;
    return Column(
      children: [
        Expanded(
          child: cam == null
              ? const Center(child: CircularProgressIndicator())
              : Center(
                  child: AspectRatio(aspectRatio: 1, child: ClipRect(child: _SquarePreview(cam))),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            spacing: 12,
            children: [
              if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              const Text('Fill the square with one dish, from above, in good light.', textAlign: TextAlign.center),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: cam == null || _working ? null : _snap,
                  icon: _working
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.photo_camera),
                  label: Text(_working ? 'Looking...' : 'Take photo'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _results(BuildContext context) {
    final guesses = _guesses!;
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_photo != null)
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(_photo!, height: 180, fit: BoxFit.cover),
            ),
          ),
        const SizedBox(height: 16),
        Text(guesses.isEmpty ? 'Not sure what this is' : 'Which is closest?', style: t.titleLarge),
        const SizedBox(height: 4),
        Text(
          guesses.isEmpty
              ? 'Try again closer and in better light, or search for it.'
              : 'Guesses from a photo can be wrong. Pick the closest, then choose the portion. '
                    'Calories come from the food list, so they\'re an estimate.',
          style: t.bodyMedium,
        ),
        const SizedBox(height: 8),
        for (final g in guesses)
          Card(
            child: ListTile(
              title: Text(g.name),
              subtitle: Text(_sureLabel(g.confidence)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, g.name),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => setState(() {
            _guesses = null;
            _photo = null;
          }),
          icon: const Icon(Icons.refresh),
          label: const Text('Try another photo'),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('None of these, I\'ll search')),
      ],
    );
  }
}

String _sureLabel(double c) => c >= 0.5
    ? 'Fairly likely'
    : c >= 0.2
    ? 'Possible'
    : 'Less likely';

class _SquarePreview extends StatelessWidget {
  const _SquarePreview(this.cam);
  final CameraController cam;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.cover,
    child: SizedBox(
      width: cam.value.previewSize?.height ?? 480,
      height: cam.value.previewSize?.width ?? 640,
      child: CameraPreview(cam),
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}
