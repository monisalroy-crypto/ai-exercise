import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:ai_exercise/domain/muscles.dart';
import 'package:ai_exercise/domain/plan_builder.dart';
import 'package:ai_exercise/domain/safety_screen.dart';
import 'package:ai_exercise/features/library/library_screen.dart';
import 'package:ai_exercise/features/progress/muscle_map.dart';
import 'package:ai_exercise/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Profile person({int age = 40, Set<String> conditions = const {}, Set<Equipment> gear = const {Equipment.none}}) =>
    Profile(
      safetyAnswers: healthCheckAllNo,
      id: 'p',
      name: 'Sam',
      age: age,
      sex: Sex.male,
      heightCm: 178,
      weightKg: 80,
      goal: Goal.buildStrength,
      equipment: gear,
      conditionIds: conditions,
    );

void main() {
  test('filters by muscle, equipment, difficulty and type', () {
    final chest = filterLibrary(muscle: MuscleGroup.chest);
    expect(chest.map((e) => e.id), containsAll(['pushup', 'wall_pushup', 'db_floor_press']));
    expect(chest.every((e) => musclesFor[e.id]!.contains(MuscleGroup.chest)), isTrue);

    final bands = filterLibrary(gear: GearFilter.band);
    expect(bands.isNotEmpty, isTrue);
    expect(bands.every((e) => e.equipment == Equipment.resistanceBand), isTrue);

    final noGear = filterLibrary(gear: GearFilter.none);
    expect(noGear.any((e) => e.id == 'sit_to_stand'), isTrue); // a chair counts as no equipment
    expect(noGear.any((e) => e.equipment == Equipment.dumbbells), isFalse);

    expect(filterLibrary(level: 3).every((e) => e.level == 3), isTrue);
    expect(
      filterLibrary(category: ExerciseCategory.physio).every((e) => e.category == ExerciseCategory.physio),
      isTrue,
    );
  });

  test('chair filter finds seated moves in every area', () {
    final chair = filterLibrary(seatedOnly: true);
    expect(chair.every((e) => e.seated), isTrue);
    expect(chair.length, greaterThanOrEqualTo(55));
    for (final c in [ExerciseCategory.strength, ExerciseCategory.cardio, ExerciseCategory.mobility]) {
      expect(filterLibrary(seatedOnly: true, category: c).length, greaterThanOrEqualTo(5), reason: c.name);
    }
    for (final m in [MuscleGroup.chest, MuscleGroup.shoulders, MuscleGroup.arms, MuscleGroup.core, MuscleGroup.legs]) {
      expect(filterLibrary(seatedOnly: true, muscle: m).length, greaterThanOrEqualTo(2), reason: m.name);
    }
  });

  test('"suits me" uses the same safety checks as the plan', () {
    final child = suitsPerson(person(age: 9));
    expect(child(exercisesById['pushup']!), isFalse); // minimum age 12
    expect(child(exercisesById['wall_pushup']!), isTrue);

    final noGear = suitsPerson(person());
    expect(noGear(exercisesById['db_curl']!), isFalse);
    expect(suitsPerson(person(gear: {Equipment.dumbbells}))(exercisesById['db_curl']!), isTrue);

    // Every exercise the weekly plan picks also passes the library check.
    for (final p in [person(), person(age: 70), person(age: 10)]) {
      final ok = suitsPerson(p);
      final plan = PlanBuilder().build(p);
      for (final d in plan.days) {
        for (final x in d.all) {
          expect(ok(x.exercise), isTrue, reason: '${p.age} ${x.exercise.id}');
        }
      }
    }
  });

  testWidgets('tap a muscle on the body to filter the library', (tester) async {
    final storage = (await tester.runAsync(Storage.memory))!;
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storageProvider.overrideWithValue(storage)],
        child: const MaterialApp(home: LibraryScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tap a part of the body'), findsOneWidget);

    // Tap the chest on the front figure (drawn in a 100 x 200 box, scaled to the height).
    final front = tester.getRect(
      find.descendant(of: find.byType(MuscleBodyPicker), matching: find.byType(CustomPaint)).first,
    );
    final scale = front.height / 200;
    await tester.tapAt(Offset(front.center.dx - 7 * scale, front.top + 40 * scale));
    await tester.pumpAndSettle();
    expect(find.textContaining('Showing: Chest'), findsOneWidget);
    expect(find.text('Push-up'), findsOneWidget);
    expect(find.text('Bodyweight squat'), findsNothing);

    await tester.ensureVisible(find.textContaining('Dumbbells ('));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Dumbbells ('));
    await tester.pumpAndSettle();
    expect(find.text('Push-up'), findsNothing);
    expect(find.text('Floor chest press'), findsOneWidget);

    // A dead end explains itself and offers a way out.
    await tester.ensureVisible(find.textContaining('Skipping rope ('));
    await tester.tap(find.textContaining('Skipping rope ('));
    await tester.pumpAndSettle();
    expect(find.text('No exercises match all of these choices together.'), findsOneWidget);
    await tester.tap(find.textContaining('Any equipment (').last);
    await tester.pumpAndSettle();
    expect(find.text('Push-up'), findsOneWidget);
  });

  test('every muscle has exercises with default filters, for adults, children and seated plans', () {
    final people = [
      person(),
      person(age: 9),
      person(age: 75),
      Profile(
        safetyAnswers: healthCheckAllNo,
        id: 's',
        name: 'Chair',
        age: 70,
        sex: Sex.female,
        heightCm: 160,
        weightKg: 60,
        goal: Goal.stayActiveSenior,
        seatedOnly: true,
      ),
    ];
    for (final p in people) {
      final ok = suitsPerson(p);
      for (final m in MuscleGroup.values) {
        expect(
          filterLibrary(muscle: m, suits: ok),
          isNotEmpty,
          reason: '${p.name} ${p.age} ${m.name}',
        );
      }
    }
    for (final m in MuscleGroup.values) {
      expect(filterLibrary(muscle: m).length, greaterThanOrEqualTo(5), reason: m.name);
    }
  });
}
