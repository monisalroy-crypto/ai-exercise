import 'package:ai_exercise/core/health_service.dart';
import 'package:ai_exercise/core/home_widget_sync.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/domain/spreadsheet.dart';
import 'package:ai_exercise/domain/weather.dart';
import 'package:flutter_test/flutter_test.dart';

Profile person({int age = 40, String? pin}) => Profile(
  safetyAnswers: healthCheckAllNo,
  id: 'p',
  name: 'Sam',
  age: age,
  sex: Sex.male,
  heightCm: 175,
  weightKg: 75,
  goal: Goal.generalFitness,
  pin: pin,
);

void main() {
  group('weather', () {
    final hot = WeatherToday.fromOpenMeteo(
      fetched: DateTime(2026, 7, 1),
      place: 'Town',
      forecast: {
        'current': {'temperature_2m': 30.0},
        'daily': {
          'apparent_temperature_max': [34.2],
          'uv_index_max': [8.1],
        },
      },
      air: {
        'current': {'us_aqi': 120, 'grass_pollen': 80.0, 'birch_pollen': null},
      },
    );

    test('reads Open-Meteo answers', () {
      expect(hot.feelsMaxC, 34.2);
      expect(hot.uvMax, 8.1);
      expect(hot.usAqi, 120);
      expect(WeatherToday.fromJson(hot.toJson())!.usAqi, 120);
    });

    test('tips depend on who you are', () {
      final adult = weatherTips(hot, age: 40, conditionIds: {});
      expect(adult.first.text, startsWith('Hot today (feels like 34°C)'));
      expect(adult.any((t) => t.text.contains('sensitive people')), isTrue);
      expect(adult.any((t) => t.text.contains('pollen')), isFalse);
      final asthma = weatherTips(hot, age: 40, conditionIds: {'asthma'});
      expect(asthma.any((t) => t.text.contains('poor for people like you') && t.indoors), isTrue);
      expect(asthma.any((t) => t.text.contains('pollen')), isTrue);
      final mild = WeatherToday(fetched: DateTime(2026), feelsMaxC: 20, usAqi: 30, uvMax: 2);
      expect(weatherTips(mild, age: 70, conditionIds: {}), isEmpty);
      final smoke = WeatherToday(fetched: DateTime(2026), usAqi: 180);
      expect(weatherTips(smoke, age: 30, conditionIds: {}).single.serious, isTrue);
    });

    test('only a rounded location is sent', () {
      final u = forecastUri(51.50735, -0.12776);
      expect(u.queryParameters['latitude'], '51.5');
      expect(u.queryParameters['longitude'], '-0.1');
      expect(airUri(1.26, 2.24).queryParameters['latitude'], '1.3');
    });
  });

  test('watch data helpers', () {
    final t = DateTime(2026, 1, 1, 10);
    final samples = [for (var i = 0; i < 10; i++) (t.add(Duration(minutes: i * 5)), 100 + i * 5)];
    expect(heartRateDuring(samples, t, t.add(const Duration(minutes: 20))), (110, 120));
    expect(heartRateDuring(samples, t.add(const Duration(hours: 5)), t.add(const Duration(hours: 6))), isNull);
    expect(sleepScoreFor(7 * 60 + 30, 40), 2);
    expect(sleepScoreFor(6 * 60 + 10, 40), 1);
    expect(sleepScoreFor(5 * 60, 40), 0);
    expect(sleepScoreFor(8 * 60, 10), 1);
  });

  test('home widget lines; nothing personal with a PIN', () {
    final p = person();
    final plan = PlanBuilder().build(p);
    final now = DateTime(2026, 12, 16, 9); // a Wednesday
    final w = widgetLines(
      profile: p,
      plan: plan,
      activity: [
        WorkoutLog(id: '1', date: DateTime(2026, 12, 14, 8), exerciseIds: const ['squat'], minutes: 25),
      ],
      now: now,
    );
    expect(w.title, 'Hi Sam');
    expect(w.week, 'This week: 1 session, 25 active minutes');
    final locked = widgetLines(
      profile: person(pin: 'x'),
      plan: plan,
      activity: const [],
      now: now,
    );
    expect(locked.line, 'Open the app to see today');
    expect(locked.week, '');
  });

  group('spreadsheets', () {
    test('CSV export escapes and parse reads it back', () {
      final csv = toCsv([
        ['a', 'b'],
        ['x, y', 'say "hi"'],
      ]);
      expect(csv, 'a,b\r\n"x, y","say ""hi"""');
      expect(parseCsv(csv), [
        ['a', 'b'],
        ['x, y', 'say "hi"'],
      ]);
    });

    test('own export round trip', () {
      final log = WorkoutLog(
        id: '1',
        date: DateTime(2026, 3, 2, 18, 30),
        exerciseIds: const ['goblet_squat'],
        minutes: 30,
        setReps: const {
          'goblet_squat': [10, 8],
        },
        loadsKg: const {
          'goblet_squat': [12, 14],
        },
      );
      final csv = workoutSetsCsv([log]);
      expect(csv, contains('2026-03-02 18:30,Goblet squat,2,8,14'));
      final back = importWorkoutsCsv(csv, idFor: (n) => 'my_$n');
      expect(back.logs.single.exerciseIds, ['goblet_squat']);
      expect(back.logs.single.setReps['goblet_squat'], [10, 8]);
      expect(back.logs.single.loadsKg['goblet_squat'], [12, 14]);
      expect(back.unmatched, isEmpty);
    });

    test('Strong-style file with semicolons and pounds', () {
      const strong =
          'Date;Workout Name;Duration;Exercise Name;Set Order;Weight;Reps;Distance;Seconds;Notes;Workout Notes;RPE\n'
          '2025-05-01 07:00:00;Morning;45m;Goblet Squat;1;30;10;0;0;;;\n'
          '2025-05-01 07:00:00;Morning;45m;Goblet Squat;2;30;9;0;0;;;\n'
          '2025-05-01 07:00:00;Morning;45m;Cable Crossover;1;20;12;0;0;;;\n'
          ';;;;;;;;;;;\n';
      final r = importWorkoutsCsv(strong, lb: true, idFor: (n) => 'my_x');
      expect(r.logs, hasLength(1));
      final l = r.logs.single;
      expect(l.minutes, 45);
      expect(l.exerciseIds, ['goblet_squat', 'my_x']);
      expect(l.loadsKg['goblet_squat']!.first, closeTo(13.6, 0.01));
      expect(r.unmatched, {'Cable Crossover'});
      expect(r.sets, 3);
    });

    test('Hevy-style file with kg columns and named dates', () {
      const hevy =
          'title,start_time,end_time,description,exercise_title,superset_id,exercise_notes,set_index,set_type,'
          'weight_kg,reps,distance_km,duration_seconds,rpe\n'
          'Push,"2 Jan 2025, 18:05","2 Jan 2025, 19:00",,Push Up,,,0,normal,,15,,,\n'
          'Push,"2 Jan 2025, 18:05","2 Jan 2025, 19:00",,Push Up,,,1,normal,,12,,,\n';
      final r = importWorkoutsCsv(hevy, idFor: (n) => 'my_x');
      expect(r.logs.single.date, DateTime(2025, 1, 2, 18, 5));
      expect(r.logs.single.setReps['pushup'], [15, 12]);
      expect(r.logs.single.loadsKg, isEmpty);
    });

    test('files without the needed columns import nothing', () {
      final r = importWorkoutsCsv('name,value\nx,1\n', idFor: (n) => n);
      expect(r.logs, isEmpty);
      expect(r.skippedRows, 1);
    });
  });
}
