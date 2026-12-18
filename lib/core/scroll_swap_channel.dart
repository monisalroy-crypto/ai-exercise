import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/scroll_swap.dart';

/// One app the person used in the last week, for the "Which apps count" list.
typedef RecentApp = ({String package, String label, int minutesPerDay, bool scroll});

/// Talks to the phone side of the scroll-break nudge (ScrollNudge.kt). Every call fails quietly, so a problem here
/// can never stop the app working. Off Android (tests) nothing happens.
class ScrollSwapChannel {
  ScrollSwapChannel._();
  static final instance = ScrollSwapChannel._();

  static const _channel = MethodChannel('ai_exercise/scroll_swap');

  bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Whether "Usage access" is on for this app in phone Settings.
  Future<bool> hasUsageAccess() async {
    if (!_android) return false;
    try {
      return await _channel.invokeMethod<bool>('hasUsageAccess') ?? false;
    } catch (e) {
      debugPrint('Usage access check failed: $e');
      return false;
    }
  }

  /// Opens the phone's "Usage access" page so the person can turn it on.
  Future<void> openUsageAccess() async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<bool>('openUsageAccess');
    } catch (e) {
      debugPrint('Could not open usage access: $e');
    }
  }

  /// Starts or stops the 15-minute check with the person's settings. [allowed] is false when workouts are on hold
  /// (for example waiting for a doctor's OK), so no nudge suggests exercise.
  Future<void> configure(ScrollSwapPrefs p, {required bool allowed}) async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<bool>('configure', {
        'on': p.nudgeOn && allowed,
        'after': p.nudgeAfter,
        'maxPerDay': p.maxPerDay,
        'quietFrom': p.quietFrom,
        'quietTo': p.quietTo,
        'apps': p.apps.toList(),
      });
    } catch (e) {
      debugPrint('Could not set up the scroll-break nudge: $e');
    }
  }

  /// Apps used most in the last 7 days. Empty without usage access.
  Future<List<RecentApp>> recentApps() async {
    if (!_android) return const [];
    try {
      final raw = await _channel.invokeListMethod<Map<dynamic, dynamic>>('recentApps') ?? const [];
      return [
        for (final m in raw)
          (
            package: '${m['package']}',
            label: '${m['label']}',
            minutesPerDay: (m['minutesPerDay'] as num?)?.toInt() ?? 0,
            scroll: m['scroll'] == true,
          ),
      ];
    } catch (e) {
      debugPrint('Could not list apps: $e');
      return const [];
    }
  }
}
