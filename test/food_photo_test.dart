import 'dart:io';
import 'dart:typed_data';

import 'package:ai_exercise/core/food_recognizer.dart';
import 'package:ai_exercise/domain/food_library.dart';
import 'package:ai_exercise/features/food/food_photo_screen.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('labels file matches the model: background plus 2,023 dishes', () {
    final labels = parseFoodLabels(File(foodLabelsAsset).readAsStringSync());
    expect(labels.length, 2024);
    expect(labels.first, '__background__');
    expect(labels, contains('Butter chicken'));
  });

  test('top guesses skip background and unnamed labels, best first', () {
    const labels = ['__background__', 'Pizza', '/g/123', 'Dosa', 'Pancake'];
    final g = topFoodGuesses([250, 40, 200, 120, 2], labels);
    expect(g.map((e) => e.name), ['Dosa', 'Pizza']); // Pancake below 2%
    expect(g.first.confidence, closeTo(120 / 256, 1e-9));
  });

  test('photo is turned into a 192x192 RGB square', () {
    final photo = img.Image(width: 400, height: 300);
    img.fill(photo, color: img.ColorRgb8(200, 30, 20));
    final input = foodModelInput(Uint8List.fromList(img.encodePng(photo)))!;
    expect(input.length, 192 * 192 * 3);
    expect(input.sublist(0, 3), [200, 30, 20]);
    expect(foodModelInput(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('a guessed dish finds the closest foods in the list, or nothing', () async {
    await loadWorldFoods();
    expect(bestQueryFor('Chicken tikka masala'), 'Chicken tikka masala');
    expect(bestQueryFor('Muamba chicken'), 'chicken');
    expect(bestQueryFor('Sailor sandwich'), 'sandwich');
    expect(bestQueryFor('Efo riro'), ''); // no unrelated matches
  });

  testWidgets('says so when the build has no food model', (tester) async {
    Hive.init(Directory.systemTemp.createTempSync().path);
    final storage = (await tester.runAsync(Storage.memory))!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageProvider.overrideWithValue(storage)],
        child: MaterialApp(home: FoodPhotoScreen(recognizer: () async => null)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('aren\'t available in this build'), findsOneWidget);
  });
}
