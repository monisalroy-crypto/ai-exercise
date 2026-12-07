import 'package:ai_exercise/domain/muscles.dart';
import 'package:ai_exercise/features/library/library_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every sensible muscle and equipment pairing has at least 3 exercises.
const grid = <GearFilter, List<MuscleGroup>>{
  GearFilter.none: MuscleGroup.values,
  GearFilter.dumbbells: MuscleGroup.values,
  GearFilter.band: MuscleGroup.values,
  GearFilter.kettlebell: MuscleGroup.values,
  GearFilter.pullUpBar: [MuscleGroup.back, MuscleGroup.arms, MuscleGroup.shoulders, MuscleGroup.core],
  GearFilter.step: [MuscleGroup.legs, MuscleGroup.glutes, MuscleGroup.chest, MuscleGroup.core],
  GearFilter.rope: [MuscleGroup.legs, MuscleGroup.shoulders, MuscleGroup.core],
};

void main() {
  test('at least 3 exercises for each muscle with each kind of equipment', () {
    for (final MapEntry(key: gear, value: muscles) in grid.entries) {
      for (final m in muscles) {
        final n = filterLibrary(muscle: m, gear: gear).length;
        expect(n, greaterThanOrEqualTo(3), reason: '${gear.name} x ${m.name}: $n');
      }
    }
  });

  test('easy, moderate and hard options in every pairing', () {
    for (final MapEntry(key: gear, value: muscles) in grid.entries) {
      for (final m in muscles) {
        for (final level in [1, 2, 3]) {
          expect(
            filterLibrary(muscle: m, gear: gear, level: level),
            isNotEmpty,
            reason: '${gear.name} x ${m.name} has no ${levelLabel(level)} move',
          );
        }
      }
    }
  });

  test('grid summary', () {
    for (final m in MuscleGroup.values) {
      // ignore: avoid_print
      print(
        [
          m.name,
          for (final g in GearFilter.values.skip(1)) '${g.name}=${filterLibrary(muscle: m, gear: g).length}',
        ].join(' '),
      );
    }
  });
}
