import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ai_exercise/core/online_food.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/food_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/features/settings/online_food_section.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

// Trimmed from a real FoodData Central search response (December 2026).
const usdaSample = {
  'totalHits': 849,
  'foods': [
    {
      'fdcId': 2706538,
      'description': 'Biryani with chicken',
      'dataType': 'Survey (FNDDS)',
      'foodMeasures': [
        {'disseminationText': 'Quantity not specified', 'gramWeight': 245, 'rank': 2},
        {'disseminationText': '1 cup', 'gramWeight': 196, 'rank': 1},
      ],
      'foodNutrients': [
        {'nutrientId': 1003, 'value': 7.15, 'unitName': 'G'},
        {'nutrientId': 1004, 'value': 2.38, 'unitName': 'G'},
        {'nutrientId': 1005, 'value': 13.55, 'unitName': 'G'},
        {'nutrientId': 1008, 'value': 104, 'unitName': 'KCAL'},
        {'nutrientId': 2000, 'value': 1.88, 'unitName': 'G'},
        {'nutrientId': 1079, 'value': 1.1, 'unitName': 'G'},
      ],
    },
    {
      'description': 'NO ENERGY LISTED',
      'foodNutrients': [
        {'nutrientId': 1003, 'value': 1, 'unitName': 'G'},
      ],
    },
  ],
};

void main() {
  tearDown(() => onlineFetch = (m, u, {headers = const {}, body}) async => throw const SocketException('off'));

  test('reads USDA results per 100 g with a typical portion', () {
    final foods = foodsFromUsdaSearch(usdaSample);
    expect(foods.length, 1);
    final f = foods.single;
    expect(f.name, 'Biryani with chicken');
    expect(f.kcal, 104);
    expect(f.serving, '100 g');
    expect(f.proteinG, closeTo(7.15, 0.06));
    expect(f.carbsG, closeTo(13.6, 0.06));
    expect(f.fibreG, closeTo(1.1, 0.01));
    expect(f.altName, '1 cup = 196 g');
    expect(f.source, FoodSource.usdaOnline);
  });

  test('USDA search sends only the words, uses the demo key without your own, and reports limits', () async {
    late Uri sent;
    onlineFetch = (m, u, {headers = const {}, body}) async {
      sent = u;
      return (200, jsonEncode(usdaSample));
    };
    final (r, foods) = await searchUsdaOnline('chicken biryani');
    expect(r, OnlineResult.found);
    expect(foods.single.kcal, 104);
    expect(sent.queryParameters['api_key'], usdaDemoKey);
    expect(sent.queryParameters['query'], 'chicken biryani');

    await searchUsdaOnline('rice', key: ' mykey ');
    expect(sent.queryParameters['api_key'], 'mykey');

    onlineFetch = (m, u, {headers = const {}, body}) async => (429, '');
    expect((await searchUsdaOnline('rice')).$1, OnlineResult.limit);
    onlineFetch = (m, u, {headers = const {}, body}) async => throw const SocketException('no net');
    expect((await searchUsdaOnline('rice')).$1, OnlineResult.offline);
  });

  test('picks the newest stable Gemini flash model the key can use', () {
    Map<String, dynamic> m(String n, [List<String> methods = const ['generateContent']]) => {
      'name': n,
      'supportedGenerationMethods': methods,
    };
    expect(
      pickGeminiModel({
        'models': [
          m('models/gemini-2.0-flash'),
          m('models/gemini-2.5-flash'),
          m('models/gemini-2.5-flash-lite'),
          m('models/gemini-2.5-flash-image'),
          m('models/gemini-2.5-flash-preview-09-2025'),
          m('models/gemini-2.5-pro'),
          m('models/text-embedding-004', ['embedContent']),
        ],
      }),
      'models/gemini-2.5-flash',
    );
    expect(pickGeminiModel({'models': []}), isNull);
  });

  test('reads Gemini food estimates, even inside a code fence', () {
    Map<String, dynamic> wrap(String text) => {
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': text},
            ],
          },
        },
      ],
    };
    const json =
        '{"foods":[{"name":"Rice","portion_g":180,"kcal":234,"protein_g":4.3,"carbs_g":51,"fat_g":0.5,"fibre_g":0.7,"sugar_g":0.1},'
        '{"name":"Dal","portion_g":150,"kcal":170,"protein_g":9,"carbs_g":25,"fat_g":3,"fibre_g":6,"sugar_g":1}]}';
    final foods = foodsFromGemini(wrap(json));
    expect(foods.map((f) => f.name), ['Rice', 'Dal']);
    expect(foods.first.kcal, 234);
    expect(foods.first.servingG, 180);
    expect(foods.first.source, FoodSource.gemini);
    expect(foodsFromGemini(wrap('```json\n$json\n```')).length, 2);
    expect(foodsFromGemini(wrap('not json')), isEmpty);
    expect(foodsFromGemini({}), isEmpty);
  });

  test('Gemini photo check: key in a header, not the address; bad key and limits reported', () async {
    final photo = img.Image(width: 64, height: 64);
    final png = Uint8List.fromList(img.encodePng(photo));
    final calls = <(String, Uri, Map<String, String>)>[];
    onlineFetch = (m, u, {headers = const {}, body}) async {
      calls.add((m, u, headers));
      if (m == 'GET') {
        return (
          200,
          jsonEncode({
            'models': [
              {
                'name': 'models/gemini-2.5-flash',
                'supportedGenerationMethods': ['generateContent'],
              },
            ],
          }),
        );
      }
      expect(jsonDecode(body!)['contents'][0]['parts'][1]['inline_data']['mime_type'], 'image/jpeg');
      return (
        200,
        jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': '{"foods":[{"name":"Apple","portion_g":180,"kcal":94}]}'},
                ],
              },
            },
          ],
        }),
      );
    };
    final (r, foods) = await askGeminiAboutPhoto(png, key: 'k123');
    expect(r, OnlineResult.found);
    expect(foods.single.name, 'Apple');
    expect(calls.last.$2.path, '/v1beta/models/gemini-2.5-flash:generateContent');
    for (final c in calls) {
      expect(c.$3['x-goog-api-key'], 'k123');
      expect(c.$2.toString(), isNot(contains('k123')));
    }

    expect((await askGeminiAboutPhoto(png, key: '')).$1, OnlineResult.badKey);
    onlineFetch = (m, u, {headers = const {}, body}) async => (429, '{}');
    expect((await askGeminiAboutPhoto(png, key: 'k')).$1, OnlineResult.limit);
  });

  group('settings', () {
    setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

    Future<ProviderContainer> pump(WidgetTester tester, int age, {String region = 'US'}) async {
      final storage = (await tester.runAsync(Storage.memory))!;
      final p = Profile(
        safetyAnswers: healthCheckAllNo,
        id: 'a',
        name: 'Sam',
        age: age,
        sex: Sex.male,
        heightCm: 170,
        weightKg: 60,
        goal: Goal.generalFitness,
      );
      await tester.runAsync(() => storage.write('profiles', [p.toJson()]));
      await tester.runAsync(() => storage.write('activeProfile', 'a'));
      final c = ProviderContainer(
        overrides: [storageProvider.overrideWithValue(storage), regionCodeProvider.overrideWithValue(region)],
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(
            home: Scaffold(body: SingleChildScrollView(child: OnlineFoodSection())),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return c;
    }

    testWidgets('online checks are off by default; photo checks are adults only', (tester) async {
      final c = await pump(tester, 15);
      expect(c.read(settingsProvider).onlineFoodSearch, isFalse);
      expect(c.read(settingsProvider).onlinePhoto, isFalse);
      expect(find.textContaining('adults (18+) only'), findsOneWidget);
    });

    testWidgets('turning on Gemini asks for a key, and stays off without one', (tester) async {
      final c = await pump(tester, 40);
      await tester.tap(find.text('Ask Gemini about food photos'));
      await tester.pumpAndSettle();
      expect(find.textContaining('human reviewers may read'), findsWidgets);
      await tester.tap(find.text('I understand'));
      await tester.pumpAndSettle();
      expect(find.text('Gemini key'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(c.read(settingsProvider).onlinePhoto, isFalse);

      await tester.tap(find.text('Ask Gemini about food photos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('I understand'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'abcd1234');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(c.read(settingsProvider).onlinePhoto, isTrue);
      expect(c.read(settingsProvider).geminiKey, 'abcd1234');
      expect(find.textContaining('...1234'), findsOneWidget);
    });

    testWidgets('in the UK a free key cannot turn on photo checks', (tester) async {
      final c = await pump(tester, 40, region: 'GB');
      expect(find.textContaining('Not available with a free key'), findsOneWidget);
      await tester.tap(find.text('Ask Gemini about food photos'));
      await tester.pumpAndSettle();
      expect(find.text('I understand'), findsNothing);
      expect(c.read(settingsProvider).onlinePhoto, isFalse);
    });
  });

  group('Gemini privacy rules', () {
    test('free key is blocked in Europe and the UK, allowed elsewhere or with a paid key', () {
      expect(geminiRegionAllowed('US', paidKey: false), isTrue);
      expect(geminiRegionAllowed('IN', paidKey: false), isTrue);
      expect(geminiRegionAllowed(null, paidKey: false), isTrue);
      expect(geminiRegionAllowed('GB', paidKey: false), isFalse);
      expect(geminiRegionAllowed('de', paidKey: false), isFalse);
      expect(geminiRegionAllowed('CH', paidKey: false), isFalse);
      expect(geminiRegionAllowed('GB', paidKey: true), isTrue);
    });

    test('photo sent online has no hidden EXIF data, and unreadable photos are never sent', () {
      final pic = img.Image(width: 1600, height: 1200);
      pic.exif.gpsIfd['GPSLatitude'] = img.IfdValueRational(51, 1);
      pic.exif.imageIfd['Model'] = img.IfdValueAscii('Pixel');
      final withExif = img.encodeJpg(pic);
      expect(img.decodeJpgExif(withExif)?.isEmpty ?? true, isFalse);
      final small = shrinkPhotoForUpload(withExif)!;
      final exif = img.decodeJpgExif(small);
      expect(exif == null || exif.gpsIfd.isEmpty && exif.imageIfd.isEmpty, isTrue);
      expect(img.decodeJpg(small)!.width, 1024);
      expect(shrinkPhotoForUpload(Uint8List.fromList([1, 2, 3])), isNull);
    });
  });
}
