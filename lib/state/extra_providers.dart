import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/notifications.dart';
import '../core/sms.dart';
import '../core/weather_service.dart';
import '../domain/alone_check.dart';
import '../domain/weather.dart';
import 'providers.dart';

/// "I'm exercising alone" settings, per profile.
class AloneCheckPrefsNotifier extends Notifier<AloneCheckPrefs> {
  String get _key => 'aloneCheck:${ref.watch(activeProfileProvider)?.id}';

  @override
  AloneCheckPrefs build() => AloneCheckPrefs.fromJson(ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key));

  Future<void> set(AloneCheckPrefs p) async {
    state = p;
    await ref.read(storageProvider).write(_key, p.toJson());
  }
}

final aloneCheckPrefsProvider = NotifierProvider<AloneCheckPrefsNotifier, AloneCheckPrefs>(AloneCheckPrefsNotifier.new);

/// The running "exercising alone" check.
class AloneGuardState {
  const AloneGuardState({this.deadline, this.started, this.what = '', this.alarmSince, this.smsResult});

  /// When to ask "Are you OK?". Null when no check is running.
  final DateTime? deadline;
  final DateTime? started;
  final String what;

  /// Set while the alarm is showing.
  final DateTime? alarmSince;

  /// After the answer time: true if the text was handed to the phone, false if it could not be sent.
  final bool? smsResult;

  bool get running => deadline != null;
  bool get alarming => alarmSince != null;
}

class AloneGuard extends Notifier<AloneGuardState> {
  Timer? _timer;
  bool _sending = false;

  @override
  AloneGuardState build() {
    ref.onDispose(() => _timer?.cancel());
    return const AloneGuardState();
  }

  /// Starts a check for a session expected to take [expected], if the person turned the check on.
  void start({required Duration expected, required String what}) {
    final prefs = ref.read(aloneCheckPrefsProvider);
    if (!prefs.on) return;
    final now = DateTime.now();
    state = AloneGuardState(deadline: aloneDeadline(now, expected, prefs), started: now, what: what);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => tick(DateTime.now()));
  }

  /// A practice run: asks in [after] and never sends a text.
  void practice({Duration after = const Duration(seconds: 10)}) {
    final now = DateTime.now();
    state = AloneGuardState(deadline: now.add(after), started: now, what: 'practice');
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick(DateTime.now()));
  }

  /// For a screen's dispose(), where providers can't change during the same frame.
  void stopLater() {
    if (!state.running) return;
    Future.microtask(stop);
  }

  /// The session ended normally: nothing more to check.
  void stop() {
    _timer?.cancel();
    _timer = null;
    if (state.alarming) Reminders.instance.cancelId(Reminders.aloneAlarmId);
    state = const AloneGuardState();
  }

  /// "I'm OK": stops the alarm. The session is still open (its screen stops the check when it closes), so
  /// asks again after the grace time.
  void ok() {
    Reminders.instance.cancelId(Reminders.aloneAlarmId);
    if (state.what == 'practice') return stop();
    final prefs = ref.read(aloneCheckPrefsProvider);
    state = AloneGuardState(
      deadline: DateTime.now().add(Duration(minutes: prefs.graceMinutes)),
      started: state.started,
      what: state.what,
    );
  }

  /// Checks the clock. Public for tests.
  Future<void> tick(DateTime now) async {
    final s = state;
    if (!s.running) return;
    if (!s.alarming && !now.isBefore(s.deadline!)) {
      state = AloneGuardState(deadline: s.deadline, started: s.started, what: s.what, alarmSince: now);
      await Reminders.instance.alarm(
        id: Reminders.aloneAlarmId,
        title: 'Are you OK?',
        body: 'Open the app and tap "I\'m OK".',
      );
      return;
    }
    final prefs = ref.read(aloneCheckPrefsProvider);
    if (s.alarming && s.smsResult == null && !_sending && s.what != 'practice' && prefs.sms) {
      if (now.difference(s.alarmSince!) < Duration(seconds: prefs.answerSeconds)) return;
      _sending = true;
      final p = ref.read(activeProfileProvider);
      final info = ref.read(storageProvider).read<Map<dynamic, dynamic>>('emergencyInfo:${p?.id}') ?? const {};
      final phone = '${info['phone'] ?? ''}'.trim();
      final sent =
          phone.isNotEmpty &&
          await Sms.send(phone, aloneMessage(name: p?.name ?? '', started: s.started ?? now, what: s.what));
      _sending = false;
      if (state.alarming) {
        state = AloneGuardState(
          deadline: s.deadline,
          started: s.started,
          what: s.what,
          alarmSince: s.alarmSince,
          smsResult: sent,
        );
      }
    }
  }
}

final aloneGuardProvider = NotifierProvider<AloneGuard, AloneGuardState>(AloneGuard.new);

/// Weather and air settings, per profile.
class WeatherPrefsNotifier extends Notifier<WeatherPrefs> {
  String get _key => 'weatherPrefs:${ref.watch(activeProfileProvider)?.id}';

  @override
  WeatherPrefs build() => WeatherPrefs.fromJson(ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key));

  Future<void> set(WeatherPrefs p) async {
    state = p;
    await ref.read(storageProvider).write(_key, p.toJson());
    if (!p.on) await ref.read(storageProvider).delete('weather:${ref.read(activeProfileProvider)?.id}');
    ref.invalidate(weatherProvider);
  }
}

final weatherPrefsProvider = NotifierProvider<WeatherPrefsNotifier, WeatherPrefs>(WeatherPrefsNotifier.new);

/// Today's weather for the active person, kept for 3 hours.
class WeatherNotifier extends Notifier<WeatherToday?> {
  String get _key => 'weather:${ref.watch(activeProfileProvider)?.id}';

  @override
  WeatherToday? build() {
    final prefs = ref.watch(weatherPrefsProvider);
    if (!prefs.on) return null;
    final cached = WeatherToday.fromJson(ref.read(storageProvider).read<Map<dynamic, dynamic>>(_key));
    final now = DateTime.now();
    final fresh =
        cached != null && now.difference(cached.fetched) < const Duration(hours: 3) && cached.fetched.day == now.day;
    if (!fresh) Future.microtask(refresh);
    return fresh ? cached : null;
  }

  Future<void> refresh() async {
    final prefs = ref.read(weatherPrefsProvider);
    final p = ref.read(activeProfileProvider);
    if (!prefs.on || p == null || p.age < weatherMinAge) return;
    final w = await WeatherService.fetch(prefs);
    if (w == null || ref.read(activeProfileProvider)?.id != p.id) return;
    await ref.read(storageProvider).write(_key, w.toJson());
    state = w;
  }
}

final weatherProvider = NotifierProvider<WeatherNotifier, WeatherToday?>(WeatherNotifier.new);
