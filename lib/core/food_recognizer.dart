import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

/// Google's free AIY food classifier (Apache 2.0, 2,023 dishes, runs on the phone).
/// The model file is downloaded by the build server; the labels are in the repo.
const foodModelAsset = 'assets/models/food_v1.tflite';
const foodLabelsAsset = 'assets/models/food_labels.txt';
const foodInputSize = 192;

class FoodGuess {
  const FoodGuess(this.name, this.confidence);
  final String name;

  /// 0..1, how sure the model is. Not a measure of accuracy.
  final double confidence;
}

/// Labels file: one dish per line, line 0 is the background class.
List<String> parseFoodLabels(String text) => text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

/// Most likely dishes from the model's uint8 scores (score / 256 = probability).
/// Skips the background class and labels that have no English name.
List<FoodGuess> topFoodGuesses(List<int> scores, List<String> labels, {int k = 5, double minConfidence = 0.02}) {
  final idx = <int>[
    for (var i = 0; i < scores.length && i < labels.length; i++)
      if (i != 0 && !labels[i].startsWith('/') && scores[i] / 256 >= minConfidence) i,
  ]..sort((a, b) => scores[b].compareTo(scores[a]));
  return [for (final i in idx.take(k)) FoodGuess(labels[i], scores[i] / 256)];
}

/// Turns a photo into the model's input: upright, centre square, 192x192 RGB bytes.
/// Returns null if the bytes aren't a readable image.
Uint8List? foodModelInput(Uint8List photo) {
  final decoded = img.decodeImage(photo);
  if (decoded == null) return null;
  final upright = img.bakeOrientation(decoded);
  final side = upright.width < upright.height ? upright.width : upright.height;
  final square = img.copyCrop(
    upright,
    x: (upright.width - side) ~/ 2,
    y: (upright.height - side) ~/ 2,
    width: side,
    height: side,
  );
  final small = img.copyResize(
    square,
    width: foodInputSize,
    height: foodInputSize,
    interpolation: img.Interpolation.average,
  );
  final out = Uint8List(foodInputSize * foodInputSize * 3);
  var o = 0;
  for (final p in small) {
    out[o++] = p.r.toInt();
    out[o++] = p.g.toInt();
    out[o++] = p.b.toInt();
  }
  return out;
}

class FoodRecognizer {
  FoodRecognizer._(this._interpreter, this._labels);
  final Interpreter _interpreter;
  final List<String> _labels;

  static FoodRecognizer? _instance;

  /// Null when this build has no model file (for example a build made without internet).
  static Future<FoodRecognizer?> load() async {
    if (_instance != null) return _instance;
    try {
      final model = await rootBundle.load(foodModelAsset);
      final labels = parseFoodLabels(await rootBundle.loadString(foodLabelsAsset));
      final interpreter = Interpreter.fromBuffer(model.buffer.asUint8List(model.offsetInBytes, model.lengthInBytes))
        ..allocateTensors();
      return _instance = FoodRecognizer._(interpreter, labels);
    } catch (e) {
      debugPrint('Food model not available: $e');
      return null;
    }
  }

  /// Most likely dishes in the photo, or an empty list if the photo can't be read.
  Future<List<FoodGuess>> recognise(Uint8List photo) async {
    final input = await compute(foodModelInput, photo);
    if (input == null) return const [];
    _interpreter.getInputTensor(0).data = input;
    _interpreter.invoke();
    return topFoodGuesses(_interpreter.getOutputTensor(0).data, _labels);
  }
}
