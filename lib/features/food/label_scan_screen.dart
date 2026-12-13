import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/label_reader.dart';
import '../../domain/models.dart';
import '../../state/providers.dart';

/// Photo of a nutrition label: the phone reads the text (no internet), fills in a form, and the person checks it.
class LabelScanScreen extends ConsumerStatefulWidget {
  const LabelScanScreen({super.key, required this.meal, required this.date});
  final String meal;
  final DateTime date;

  @override
  ConsumerState<LabelScanScreen> createState() => _LabelScanScreenState();
}

class _LabelScanScreenState extends ConsumerState<LabelScanScreen> {
  CameraController? _camera;
  String? _error;
  bool _busy = false;
  LabelValues? _read;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final cams = await availableCameras();
      final desc = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
      final c = CameraController(desc, ResolutionPreset.high, enableAudio: false);
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _camera = c);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is CameraException && e.code.contains('Denied')
              ? 'Camera permission is off. Turn it on in Settings > Apps > AI Exercise > Permissions > Camera.'
              : 'Could not start the camera. You can still type the numbers in.',
        );
      }
    }
  }

  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _snap() async {
    final cam = _camera;
    if (cam == null || _busy) return;
    setState(() => _busy = true);
    final recognizer = TextRecognizer();
    try {
      final file = await cam.takePicture();
      final result = await recognizer.processImage(InputImage.fromFilePath(file.path));
      // The photo is only needed to read the text.
      try {
        await File(file.path).delete();
      } catch (_) {}
      if (!mounted) return;
      setState(() => _read = readLabel(result.text));
    } catch (_) {
      if (mounted) setState(() => _error = 'Couldn\'t read that photo. Try again with more light, or type it in.');
    } finally {
      await recognizer.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_read != null) {
      return LabelForm(values: _read!, meal: widget.meal, date: widget.date);
    }
    final cam = _camera;
    return Scaffold(
      appBar: AppBar(title: const Text('Read a nutrition label')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _error != null
                  ? Padding(padding: const EdgeInsets.all(20), child: Text(_error!))
                  : cam == null
                  ? const Center(child: CircularProgressIndicator())
                  : Center(child: CameraPreview(cam)),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                spacing: 8,
                children: [
                  const Text(
                    'Fill the screen with the nutrition table, flat and in good light. '
                    'The text is read on your phone and the photo isn\'t kept.',
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: _busy
                          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.document_scanner_outlined),
                      label: Text(_busy ? 'Reading...' : 'Take the photo'),
                      onPressed: cam == null || _busy ? null : _snap,
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _read = const LabelValues()),
                    child: const Text('Type the numbers instead'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The numbers read from a label, for the person to check, plus how much they ate.
class LabelForm extends ConsumerStatefulWidget {
  const LabelForm({super.key, required this.values, required this.meal, required this.date});
  final LabelValues values;
  final String meal;
  final DateTime date;

  @override
  ConsumerState<LabelForm> createState() => _LabelFormState();
}

class _LabelFormState extends ConsumerState<LabelForm> {
  late final _name = TextEditingController();
  late final Map<String, TextEditingController> _c = {
    'kcal': _ctrl(widget.values.kcal),
    'protein': _ctrl(widget.values.proteinG),
    'carbs': _ctrl(widget.values.carbsG),
    'fat': _ctrl(widget.values.fatG),
    'satFat': _ctrl(widget.values.satFatG),
    'fibre': _ctrl(widget.values.fibreG),
    'sugar': _ctrl(widget.values.sugarG),
    'salt': _ctrl(widget.values.sodiumMg == null ? null : widget.values.sodiumMg! * 2.5 / 1000),
  };
  late bool _per100 = widget.values.per100g;
  late final _serving = _ctrl(widget.values.servingG);
  late final _ate = _ctrl(widget.values.servingG ?? 100);

  static TextEditingController _ctrl(double? v) => TextEditingController(
    text: v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1)),
  );

  double? _v(String k) => double.tryParse(_c[k]!.text.trim().replaceAll(',', '.'));

  Future<void> _save() async {
    final kcal = _v('kcal');
    if (_name.text.trim().isEmpty || kcal == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add a name and the calories.')));
      return;
    }
    // Scale: per 100 g values x grams eaten / 100, or per serving x servings eaten.
    final ate = double.tryParse(_ate.text.trim().replaceAll(',', '.')) ?? 0;
    final serving = double.tryParse(_serving.text.trim().replaceAll(',', '.'));
    final f = _per100 ? ate / 100 : (serving != null && serving > 0 ? ate / serving : 1.0);
    double r(double? v) => ((v ?? 0) * f * 10).round() / 10;
    final salt = _v('salt');
    await ref
        .read(foodProvider.notifier)
        .add(
          FoodEntry(
            id: uuid.v4(),
            date: widget.date,
            name: _name.text.trim(),
            calories: (kcal * f).round(),
            proteinG: r(_v('protein')),
            carbsG: r(_v('carbs')),
            fatG: r(_v('fat')),
            fibreG: r(_v('fibre')),
            sugarG: r(_v('sugar')),
            meal: widget.meal,
            micros: {
              if (_v('satFat') case final s?) 'satFat': s * f,
              if (salt != null) 'sodium': salt / 2.5 * 1000 * f,
            },
          ),
        );
    if (mounted) Navigator.of(context).pop(true);
  }

  Widget _field(String key, String label, String unit) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: _c[key],
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label, suffixText: unit),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final found = widget.values.found;
    return Scaffold(
      appBar: AppBar(title: const Text('Check the numbers')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            found == 0
                ? 'Type the numbers from the label.'
                : 'The phone read $found of 4 main numbers. Check each one against the label and fix any mistakes.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Food name'),
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Per 100 g')),
              ButtonSegment(value: false, label: Text('Per serving')),
            ],
            selected: {_per100},
            onSelectionChanged: (v) => setState(() => _per100 = v.first),
          ),
          const SizedBox(height: 12),
          _field('kcal', 'Calories', 'kcal'),
          _field('protein', 'Protein', 'g'),
          _field('carbs', 'Carbohydrate', 'g'),
          _field('fat', 'Fat', 'g'),
          _field('satFat', 'of which saturated fat', 'g'),
          _field('fibre', 'Fibre', 'g'),
          _field('sugar', 'Sugars', 'g'),
          _field('salt', 'Salt', 'g'),
          if (!_per100)
            TextField(
              controller: _serving,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'One serving is', suffixText: 'g or ml'),
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _ate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'How much you had', suffixText: 'g or ml'),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
    );
  }
}
