import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/notifications.dart';
import '../core/scroll_swap_channel.dart';
import '../domain/micro_workouts.dart';
import '../domain/scroll_swap.dart';
import 'providers.dart';

/// "Swap scrolling for moves" settings. One set for the phone (the nudge watches the phone, not a profile).
class ScrollSwapNotifier extends Notifier<ScrollSwapPrefs> {
  static const key = 'scrollSwap';

  @override
  ScrollSwapPrefs build() => ScrollSwapPrefs.fromJson(ref.read(storageProvider).read<Map<dynamic, dynamic>>(key));

  /// Saves [p] and brings the phone's nudge check and swap-moment reminders in line with it.
  Future<void> set(ScrollSwapPrefs p) async {
    state = p;
    await ref.read(storageProvider).write(key, p.toJson());
    await sync();
  }

  /// Counts one swap (a quick move started from a nudge, a swap-moment reminder, the widget or the tile).
  Future<void> addSwap() async {
    state = state.addSwap(DateTime.now());
    await ref.read(storageProvider).write(key, state.toJson());
  }

  /// Re-applies the settings. Safe to call often, for example each time the app opens.
  Future<void> sync() async {
    final p = state;
    final allowed = !(ref.read(planProvider)?.blocked ?? false);
    await ScrollSwapChannel.instance.configure(p, allowed: allowed);
    final on = {for (final m in p.moments) momentNotificationId(m.id)};
    for (final id in allMomentNotificationIds) {
      if (!on.contains(id) || !allowed) await Reminders.instance.cancelId(id);
    }
    if (!allowed) return;
    for (final m in p.moments) {
      final w = microWorkoutById(m.microId) ?? microWorkouts.first;
      final text = momentText(m, w.title);
      await Reminders.instance.scheduleMoment(
        id: momentNotificationId(m.id),
        hour: m.minutes ~/ 60,
        minute: m.minutes % 60,
        title: text.title,
        body: text.body,
        route: '/micro/${w.id}?from=moment',
      );
    }
  }
}

final scrollSwapProvider = NotifierProvider<ScrollSwapNotifier, ScrollSwapPrefs>(ScrollSwapNotifier.new);
