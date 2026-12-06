import '../../domain/models.dart';

String goalLabel(Goal g) => switch (g) {
  Goal.generalFitness => 'Get fitter overall',
  Goal.loseWeight => 'Lose weight',
  Goal.buildStrength => 'Build strength',
  Goal.mobilityAndPain => 'Ease pain and move better',
  Goal.stayActiveSenior => 'Stay active and steady on my feet',
};

String equipmentLabel(Equipment e) => switch (e) {
  Equipment.none => 'None',
  Equipment.dumbbells => 'Dumbbells',
  Equipment.kettlebell => 'Kettlebell',
  Equipment.waterBottles => 'Water bottles or a loaded backpack',
  Equipment.pullUpBar => 'Pull-up bar',
  Equipment.stairs => 'Stairs or a sturdy step',
  Equipment.jumpRope => 'Skipping rope',
  Equipment.resistanceBand => 'Resistance band',
  Equipment.chair => 'Chair',
  Equipment.mat => 'Mat',
};

String areaLabel(BodyArea a) => switch (a) {
  BodyArea.knee => 'Knee',
  BodyArea.hip => 'Hip',
  BodyArea.lowerBack => 'Lower back',
  BodyArea.shoulder => 'Shoulder',
  BodyArea.neck => 'Neck',
  BodyArea.ankle => 'Ankle',
  BodyArea.wrist => 'Wrist',
};

String categoryLabel(ExerciseCategory c) => switch (c) {
  ExerciseCategory.strength => 'Strength',
  ExerciseCategory.cardio => 'Cardio',
  ExerciseCategory.balance => 'Balance',
  ExerciseCategory.physio => 'Physio',
  ExerciseCategory.mobility => 'Stretch and mobility',
};

const weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
