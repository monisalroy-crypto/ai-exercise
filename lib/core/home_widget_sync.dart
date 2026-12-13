import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../domain/models.dart';

/// The three lines on the home-screen widget. A PIN-locked profile shows nothing personal.
({String title, String line, String week}) widgetLines({
  required Profile? profile,
  required WeeklyPlan? plan,
  required List<WorkoutLog> activity,
  required DateTime now,
}) {
  if (profile == null || plan == null) return (title: 'AI Exercise', line: 'Open the app to set up', week: '');
  if (profile.pin != null) return (title: 'AI Exercise', line: 'Open the app to see today', week: '');
  final today = DateTime(now.year, now.month, now.day);
  final monday = today.subtract(Duration(days: now.weekday - 1));
  final doneToday = activity.any((l) => !l.date.isBefore(today) && l.exerciseIds.isNotEmpty);
  final week = activity.where((l) => !l.date.isBefore(monday)).toList();
  final minutes = week.fold<int>(0, (a, l) => a + l.minutes);
  final day = plan.blocked ? null : plan.forWeekday(now.weekday);
  final line = day == null
      ? 'Open the app'
      : doneToday
      ? 'Done today. Well done!'
      : day.all.isEmpty
      ? 'Rest day: a walk or a stretch is a bonus'
      : '${day.title}: ${day.all.length} exercises';
  return (
    title: 'Hi ${profile.name}',
    line: line,
    week: 'This week: ${week.length} session${week.length == 1 ? '' : 's'}, $minutes active minutes',
  );
}

/// Updates the home-screen widget, if the person has added one. Fails quietly.
Future<void> syncHomeWidget(({String title, String line, String week}) w) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await HomeWidget.saveWidgetData<String>('title', w.title);
    await HomeWidget.saveWidgetData<String>('line', w.line);
    await HomeWidget.saveWidgetData<String>('week', w.week);
    await HomeWidget.updateWidget(qualifiedAndroidName: 'com.alroy.ai_exercise.TodayWidgetProvider');
  } catch (e) {
    debugPrint('Home widget update failed: $e');
  }
}
