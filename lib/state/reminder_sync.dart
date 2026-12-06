import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/notifications.dart';
import '../domain/reminders.dart';
import 'providers.dart';

/// Minutes after midnight the reminder will fire: the chosen time, or a
/// little before the person's usual exercise hour.
int reminderMinutesFor(WidgetRef ref) {
  final chosen = ref.read(settingsProvider).reminderMinutes;
  if (chosen != null) return chosen;
  final hour = usualHour(ref.read(workoutLogProvider));
  return (hour * 60 - 30).clamp(0, 24 * 60 - 1);
}

/// Re-schedules (or cancels) the one daily reminder so its wording matches
/// the person's latest activity. Safe to call often.
Future<void> syncReminder(WidgetRef ref) async {
  final settings = ref.read(settingsProvider);
  final profile = ref.read(activeProfileProvider);
  if (!settings.remindersOn || profile == null) {
    await Reminders.instance.cancel();
    return;
  }
  final m = reminderMinutesFor(ref);
  final text = reminderText(profile, ref.read(allActivityProvider), DateTime.now());
  await Reminders.instance.scheduleDaily(hour: m ~/ 60, minute: m % 60, title: text.title, body: text.body);
}
