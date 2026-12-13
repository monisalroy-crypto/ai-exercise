import 'dart:io';

import 'package:ai_exercise/app.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/core/weather_service.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  testWidgets('weather tips appear on Today when switched on; spreadsheets and watch screens open', (tester) async {
    final sent = <Uri>[];
    WeatherService.fetcher = (method, uri, {headers = const {}, body}) async {
      sent.add(uri);
      if (uri.host.startsWith('air-quality')) return (200, '{"current":{"us_aqi":160}}');
      return (200, '{"current":{"temperature_2m":31},"daily":{"apparent_temperature_max":[35],"uv_index_max":[9]}}');
    };
    final storage = (await tester.runAsync(Storage.memory))!;
    final p = Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'a',
      name: 'Sam',
      age: 40,
      sex: Sex.male,
      heightCm: 175,
      weightKg: 75,
      goal: Goal.generalFitness,
    );
    await tester.runAsync(() async {
      await storage.write('profiles', [p.toJson()]);
      await storage.write('activeProfile', 'a');
      await storage.write('weatherPrefs:a', {'on': true, 'lat': 51.5, 'lon': -0.1, 'place': 'London, UK'});
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final c = ProviderContainer(overrides: [storageProvider.overrideWithValue(storage)]);
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const AiExerciseApp()));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Weather today, London, UK'), findsOneWidget);
    expect(find.textContaining('Hot today (feels like 35°C)'), findsOneWidget);
    expect(find.textContaining('Air quality is unhealthy today (index 160)'), findsOneWidget);
    expect(sent.every((u) => u.queryParameters['latitude'] == '51.5'), isTrue);

    c.read(routerProvider).push('/spreadsheets');
    await tester.pumpAndSettle();
    expect(find.text('Make spreadsheet files'), findsOneWidget);
    c.read(routerProvider).push('/watch-data');
    await tester.pumpAndSettle();
    expect(find.textContaining('Turn on "Use my watch data"'), findsOneWidget);
  });
}
