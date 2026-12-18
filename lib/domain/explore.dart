import 'models.dart';

/// The Explore tab: every feature of the app in plain groups, so nothing is only reachable from deep inside
/// another screen. The search box matches [ExploreItem.title], [ExploreItem.subtitle] and [ExploreItem.words].
enum ExploreGroup {
  workouts('Workouts'),
  health('Body and health'),
  progress('Progress and sharing'),
  family('Family and coach'),
  safety('Safety'),
  kids('Kids'),
  handy('Handy');

  const ExploreGroup(this.title);
  final String title;
}

/// What an item does when tapped: open a screen ([route]) or one of the in-place sheets.
enum ExploreAction { route, stretchSheet, quickMovesSheet, cameraSheet, moveWorkout, whereITrain, getHelp }

class ExploreItem {
  const ExploreItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.group,
    this.route,
    this.action = ExploreAction.route,
    this.words = '',
    this.minAge = 0,
    this.maxAge = 200,
    this.camera = false,
    this.numbers = false,
    this.watch = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final ExploreGroup group;
  final String? route;
  final ExploreAction action;

  /// Extra search words people might type ("knee", "doctor", "pdf").
  final String words;
  final int minAge;
  final int maxAge;

  /// Needs the camera; hidden when the person has said no camera.
  final bool camera;

  /// Shows body numbers; hidden when the person has asked for no numbers.
  final bool numbers;

  /// Needs Health Connect (watch data), which is adults-only and one profile per phone.
  final bool watch;
}

const exploreItems = <ExploreItem>[
  // Workouts
  ExploreItem(
    id: 'library',
    title: 'Exercise library',
    subtitle: 'Every exercise with a moving demo',
    group: ExploreGroup.workouts,
    route: '/library',
    words: 'exercises moves demo how to muscle equipment find',
  ),
  ExploreItem(
    id: 'programs',
    title: 'Ready-made programs',
    subtitle: 'Follow a plan for a few weeks',
    group: ExploreGroup.workouts,
    route: '/programs',
    words: 'program plan routine weeks split',
  ),
  ExploreItem(
    id: 'cardio',
    title: 'Walk, run and ride',
    subtitle: 'Walking, couch to 5K, 10K and cycling plans',
    group: ExploreGroup.workouts,
    route: '/cardio',
    words: 'cardio walk run running jog bike cycle cycling 5k 10k steps',
  ),
  ExploreItem(
    id: 'stretch',
    title: 'Stretch and loosen up',
    subtitle: 'Short guided stretch routines',
    group: ExploreGroup.workouts,
    action: ExploreAction.stretchSheet,
    words: 'stretch stretching mobility flexibility loosen stiff yoga',
  ),
  ExploreItem(
    id: 'quick',
    title: 'Quick 1 and 2 minute moves',
    subtitle: 'Busy day? Even a minute counts',
    group: ExploreGroup.workouts,
    action: ExploreAction.quickMovesSheet,
    words: 'snack quick short minute busy stairs desk micro sofa neck bed',
  ),
  ExploreItem(
    id: 'scroll_swap',
    title: 'Swap scrolling for moves',
    subtitle: 'A nudge after long scrolling, and reminders at your phone times',
    group: ExploreGroup.workouts,
    route: '/scroll-swap',
    words: 'phone screen time social media scroll habit nudge widget tiktok instagram youtube',
  ),
  ExploreItem(
    id: 'camera',
    title: 'Check my form with the camera',
    subtitle: 'Counts reps and gives tips',
    group: ExploreGroup.workouts,
    action: ExploreAction.cameraSheet,
    words: 'camera form technique reps count posture',
    camera: true,
  ),
  ExploreItem(
    id: 'skills',
    title: 'Skill paths',
    subtitle: 'Master a move, then unlock the next one',
    group: ExploreGroup.workouts,
    route: '/skills',
    words: 'skill progression push-up pull-up handstand unlock level',
  ),
  ExploreItem(
    id: 'my-exercises',
    title: 'My exercises',
    subtitle: 'Add moves the app doesn\'t have',
    group: ExploreGroup.workouts,
    route: '/my-exercises',
    words: 'custom own add machine gym',
  ),
  ExploreItem(
    id: 'move-workout',
    title: 'Move a workout',
    subtitle: 'Swap days this week',
    group: ExploreGroup.workouts,
    action: ExploreAction.moveWorkout,
    words: 'reschedule swap day busy change plan',
  ),
  ExploreItem(
    id: 'where',
    title: 'Where I train',
    subtitle: 'Home, gym, park or hotel room',
    group: ExploreGroup.workouts,
    action: ExploreAction.whereITrain,
    words: 'equipment gym home travel hotel park location',
  ),
  ExploreItem(
    id: 'breathe',
    title: 'Breathe and wind down',
    subtitle: 'Slow breathing for hard days and bedtime',
    group: ExploreGroup.workouts,
    route: '/breathe',
    words: 'breathe breathing relax calm stress sleep bedtime anxiety',
  ),
  // Body and health
  ExploreItem(
    id: 'physio',
    title: 'Physio for aches',
    subtitle: 'Gentle routines for knee, hip, back, shoulder, neck and more',
    group: ExploreGroup.health,
    route: '/physio',
    words: 'physio physiotherapy rehab knee hip back shoulder neck ankle wrist pain ache injury',
  ),
  ExploreItem(
    id: 'symptoms',
    title: 'Symptom notes',
    subtitle: 'Periods, menopause or anything else. Private',
    group: ExploreGroup.health,
    route: '/symptoms',
    words: 'symptom period menopause cycle notes diary',
    minAge: 12,
  ),
  ExploreItem(
    id: 'lessons',
    title: 'Understand your pain',
    subtitle: 'Short reads on pain and flare-ups',
    group: ExploreGroup.health,
    route: '/lessons',
    words: 'lesson read learn pain flare-up why',
    minAge: 13,
  ),
  ExploreItem(
    id: 'body',
    title: 'Body progress',
    subtitle: 'Scans, before and after, measurements',
    group: ExploreGroup.health,
    route: '/body-progress',
    words: 'body scan photo before after measure tape waist',
    minAge: 18,
    numbers: true,
  ),
  ExploreItem(
    id: 'fitness-check',
    title: 'Fitness and balance check',
    subtitle: 'Six simple tests every 3 months',
    group: ExploreGroup.health,
    route: '/fitness-check',
    words: 'test fitness balance sway senior strength check',
    minAge: 18,
  ),
  ExploreItem(
    id: 'fasting',
    title: 'Fasting mode',
    subtitle: 'Ramadan, Lent or other fasts',
    group: ExploreGroup.health,
    route: '/fasting',
    words: 'fast fasting ramadan lent religious',
    minAge: 13,
  ),
  ExploreItem(
    id: 'meal-plan',
    title: 'Meal ideas',
    subtitle: 'Meals from many cuisines',
    group: ExploreGroup.health,
    route: '/meal-plan',
    words: 'food meal plan recipe cuisine diet eat',
  ),
  ExploreItem(
    id: 'tools',
    title: 'Calculators',
    subtitle: 'Heart rate zones, water, one-rep max and more',
    group: ExploreGroup.health,
    route: '/tools',
    words: 'calculator bmi heart rate zones water calories protein one rep max plate body fat supplements',
  ),
  ExploreItem(
    id: 'watch',
    title: 'From your watch',
    subtitle: 'Sleep, weight, water and heart rate',
    group: ExploreGroup.health,
    route: '/watch-data',
    words: 'watch pixel health connect sleep heart steps',
    watch: true,
  ),
  // Progress and sharing
  ExploreItem(
    id: 'history',
    title: 'History and personal bests',
    subtitle: 'Every exercise you\'ve done',
    group: ExploreGroup.progress,
    route: '/history',
    words: 'history log past best record pb',
  ),
  ExploreItem(
    id: 'trends',
    title: 'Trends and charts',
    subtitle: 'Food, workouts, weight and lifts over time',
    group: ExploreGroup.progress,
    route: '/trends',
    words: 'chart graph trend weight progress',
  ),
  ExploreItem(
    id: 'timeline',
    title: 'Your timeline',
    subtitle: 'Firsts, bests, scans and wins, month by month',
    group: ExploreGroup.progress,
    route: '/timeline',
    words: 'timeline wins milestones month',
  ),
  ExploreItem(
    id: 'week-story',
    title: 'Your week in plain words',
    subtitle: 'A short recap of your week',
    group: ExploreGroup.progress,
    route: '/week-story',
    words: 'week summary recap story',
  ),
  ExploreItem(
    id: 'reports',
    title: 'Reports for your doctor',
    subtitle: 'Weekly and monthly reports, and a PDF',
    group: ExploreGroup.progress,
    route: '/reports',
    words: 'report pdf doctor physio share print monthly weekly',
  ),
  ExploreItem(
    id: 'spreadsheets',
    title: 'Spreadsheets',
    subtitle: 'Save records as files, or bring workouts in',
    group: ExploreGroup.progress,
    route: '/spreadsheets',
    words: 'spreadsheet export import csv excel file',
    minAge: 13,
  ),
  // Family and coach
  ExploreItem(
    id: 'family',
    title: 'Family team challenge',
    subtitle: 'Work together toward a shared goal',
    group: ExploreGroup.family,
    route: '/family',
    words: 'family team challenge together cheer',
  ),
  ExploreItem(
    id: 'my-coach',
    title: 'My coach or physio',
    subtitle: 'Load a plan from your coach and send progress back',
    group: ExploreGroup.family,
    route: '/my-coach',
    words: 'coach physio trainer plan qr share',
  ),
  ExploreItem(
    id: 'coach',
    title: 'Coach mode',
    subtitle: 'Make plans for clients or a relative you help',
    group: ExploreGroup.family,
    route: '/coach',
    words: 'coach mode client caregiver parent relative make plan',
    minAge: 18,
  ),
  // Safety
  ExploreItem(
    id: 'help',
    title: 'Stop and get help',
    subtitle: 'What to do if something feels wrong',
    group: ExploreGroup.safety,
    action: ExploreAction.getHelp,
    words: 'help emergency stop chest pain dizzy faint call 999 911 112',
  ),
  ExploreItem(
    id: 'alone',
    title: 'Exercising alone',
    subtitle: 'The phone checks on you and can text someone',
    group: ExploreGroup.safety,
    route: '/alone-check',
    words: 'alone safety alarm fall check text contact',
  ),
  ExploreItem(
    id: 'weather',
    title: 'Weather and air tips',
    subtitle: 'Heat, cold and air quality advice',
    group: ExploreGroup.safety,
    route: '/weather',
    words: 'weather heat hot cold air quality pollution outdoors',
  ),
  // Kids
  ExploreItem(
    id: 'kids-games',
    title: 'Camera games',
    subtitle: 'Pop bubbles, freeze dance, copy the shape',
    group: ExploreGroup.kids,
    route: '/kids-games',
    words: 'kids games play bubbles dance children fun',
    camera: true,
  ),
  // Handy
  ExploreItem(
    id: 'settings',
    title: 'Settings',
    subtitle: 'Look, text size, reminders, backup',
    group: ExploreGroup.handy,
    route: '/settings',
    words: 'settings options look theme dark text size reminder backup pin privacy',
  ),
  ExploreItem(
    id: 'tour',
    title: 'How the app works',
    subtitle: 'A 30-second tour',
    group: ExploreGroup.handy,
    route: '/welcome',
    words: 'tour help guide start new how',
  ),
];

/// The items this person can use, in group order.
List<ExploreItem> exploreFor(Profile? p, {required bool noCamera, required bool watchAllowed}) {
  final age = p?.age ?? 18;
  return [
    for (final i in exploreItems)
      if (age >= i.minAge &&
          age <= i.maxAge &&
          !(i.camera && noCamera) &&
          !(i.numbers && (p?.noNumbers ?? false)) &&
          !(i.watch && !watchAllowed))
        i,
  ];
}

/// Items matching every word typed, best matches (title hits) first.
List<ExploreItem> searchExplore(List<ExploreItem> items, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return items;
  bool has(String text, String w) => text.toLowerCase().contains(w);
  final hits = [
    for (final i in items)
      if (words.every((w) => has('${i.title} ${i.subtitle} ${i.words} ${i.group.title}', w))) i,
  ];
  hits.sort((a, b) {
    final at = words.where((w) => has(a.title, w)).length;
    final bt = words.where((w) => has(b.title, w)).length;
    return bt.compareTo(at);
  });
  return hits;
}
