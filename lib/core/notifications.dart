import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// One gentle daily reminder, scheduled on the phone. Nothing leaves the
/// device. Every call fails quietly so a notification problem can never stop
/// the app from working.
class Reminders {
  Reminders._();
  static final instance = Reminders._();

  static const _id = 1;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Opens a screen when a notification that carries a route (such as a swap-moment reminder) is tapped.
  void Function(String route)? onOpenRoute;

  /// Starts listening for notification taps, and returns the route of the notification that opened the app, if any.
  Future<String?> listenForTaps(void Function(String route) open) async {
    onOpenRoute = open;
    if (!await _init()) return null;
    try {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final route = launch?.notificationResponse?.payload;
      if ((launch?.didNotificationLaunchApp ?? false) && route != null && route.startsWith('/')) return route;
    } catch (_) {}
    return null;
  }

  Future<bool> _init() async {
    if (_ready) return true;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        // Falls back to UTC; times would be off, so keep going but note it.
        debugPrint('Could not read the phone time zone');
      }
      await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
        onDidReceiveNotificationResponse: (r) {
          final route = r.payload;
          if (route != null && route.startsWith('/')) onOpenRoute?.call(route);
        },
      );
      _ready = true;
    } catch (e) {
      debugPrint('Reminders unavailable: $e');
    }
    return _ready;
  }

  /// Asks Android 13+ for permission to show notifications. Returns false if
  /// the person says no.
  Future<bool> requestPermission() async {
    if (!await _init()) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Whether Android currently lets this app show notifications. Null if it can't tell.
  Future<bool?> enabled() async {
    if (!await _init()) return null;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.areNotificationsEnabled();
    } catch (_) {
      return null;
    }
  }

  /// Replaces any existing reminder with one a day at [hour]:[minute].
  /// Uses an inexact alarm, so Android may shift it by a few minutes to save
  /// battery, and no special alarm permission is needed.
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    if (!await _init()) return;
    try {
      await _plugin.cancel(id: _id);
      final now = tz.TZDateTime.now(tz.local);
      var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
      await _plugin.zonedSchedule(
        id: _id,
        title: title,
        body: body,
        scheduledDate: at,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'daily_reminder',
            'Daily reminder',
            channelDescription: 'At most one gentle reminder a day',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint('Could not schedule reminder: $e');
    }
  }

  Future<void> cancel() async {
    if (!await _init()) return;
    try {
      await _plugin.cancel(id: _id);
    } catch (_) {}
  }

  /// Id of the "Are you OK?" alarm.
  static const aloneAlarmId = 7;

  /// Id of the workout progress notification shown on the lock screen.
  static const progressId = 8;

  /// A loud, high-priority alert for the "exercising alone" check.
  Future<void> alarm({required int id, required String title, required String body}) async {
    if (!await _init()) return;
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'alone_check',
            'Exercising alone check',
            channelDescription: 'Asks "Are you OK?" when a session you started alone runs much longer than planned',
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.alarm,
            playSound: true,
            enableVibration: true,
            ongoing: true,
            autoCancel: false,
          ),
        ),
      );
    } catch (e) {
      debugPrint('Could not show alarm: $e');
    }
  }

  /// A quiet notification that stays while a workout runs, with a progress bar and, during rest, a countdown.
  /// Shows on the lock screen so the phone doesn't need unlocking between sets.
  Future<void> workoutProgress({
    required String title,
    required String body,
    required int done,
    required int total,
    DateTime? countdownTo,
  }) async {
    if (!await _init()) return;
    try {
      await _plugin.show(
        id: progressId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'workout_progress',
            'Workout in progress',
            channelDescription: 'Shows your workout and rest timer on the lock screen while a session runs',
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            playSound: false,
            enableVibration: false,
            showProgress: total > 0,
            maxProgress: total,
            progress: done.clamp(0, total),
            visibility: NotificationVisibility.public,
            category: AndroidNotificationCategory.workout,
            usesChronometer: countdownTo != null,
            chronometerCountDown: countdownTo != null,
            when: countdownTo?.millisecondsSinceEpoch,
            showWhen: countdownTo != null,
          ),
        ),
      );
    } catch (e) {
      debugPrint('Could not show progress: $e');
    }
  }

  /// Id of the "rest is over" alert used while the app is in the background.
  static const restId = 9;

  /// Alerts at [at] that the rest is over, even if the app is in the background or the screen is off.
  /// Exact when Android allows exact alarms for the app, otherwise Android may deliver it a little late.
  Future<void> restOver({required DateTime at, required String next}) async {
    if (!await _init()) return;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final exact = await android?.canScheduleExactNotifications() ?? false;
      await _plugin.zonedSchedule(
        id: restId,
        title: 'Rest is over',
        body: 'Next: $next',
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'rest_over',
            'Rest timer',
            channelDescription: 'Tells you when your rest between sets is over while the app is in the background',
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.alarm,
            visibility: NotificationVisibility.public,
            playSound: true,
            enableVibration: true,
          ),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('Could not schedule rest alert: $e');
    }
  }

  Future<void> cancelId(int id) async {
    if (!await _init()) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  /// A daily "swap a scroll for a move" reminder at [hour]:[minute]. Tapping it opens [route].
  Future<void> scheduleMoment({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required String route,
  }) async {
    if (!await _init()) return;
    try {
      await _plugin.cancel(id: id);
      final now = tz.TZDateTime.now(tz.local);
      var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        payload: route,
        scheduledDate: at,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'swap_moments',
            'Swap moments',
            channelDescription: 'A move you can do where you are, at the times you usually pick up your phone',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            category: AndroidNotificationCategory.reminder,
            visibility: NotificationVisibility.public,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint('Could not schedule swap moment: $e');
    }
  }
}
