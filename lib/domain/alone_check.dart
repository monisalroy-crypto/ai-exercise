/// "I'm exercising alone" check: if a session runs well past its expected end and nobody taps "I'm OK",
/// the phone raises an alarm and can text a chosen person. Runs only while the app is running.
class AloneCheckPrefs {
  const AloneCheckPrefs({this.on = false, this.sms = false, this.graceMinutes = 15, this.answerSeconds = 60});

  final bool on;

  /// Send a text message to the emergency contact if the alarm isn't answered.
  final bool sms;

  /// Minutes after a session's expected end before asking "Are you OK?".
  final int graceMinutes;

  /// Seconds to answer before the text is sent.
  final int answerSeconds;

  AloneCheckPrefs copyWith({bool? on, bool? sms, int? graceMinutes}) => AloneCheckPrefs(
    on: on ?? this.on,
    sms: sms ?? this.sms,
    graceMinutes: graceMinutes ?? this.graceMinutes,
    answerSeconds: answerSeconds,
  );

  Map<String, dynamic> toJson() => {'on': on, 'sms': sms, 'grace': graceMinutes};

  factory AloneCheckPrefs.fromJson(Map<dynamic, dynamic>? j) => AloneCheckPrefs(
    on: j?['on'] == true,
    sms: j?['sms'] == true,
    graceMinutes: (j?['grace'] as num?)?.toInt().clamp(5, 60) ?? 15,
  );
}

/// When to ask "Are you OK?" for a session that started at [start] and should take [expected].
DateTime aloneDeadline(DateTime start, Duration expected, AloneCheckPrefs prefs) =>
    start.add(expected).add(Duration(minutes: prefs.graceMinutes));

/// The text sent to the contact. Plain and calm, with the time the session started.
String aloneMessage({required String name, required DateTime started, required String what}) {
  final h = started.hour.toString().padLeft(2, '0');
  final m = started.minute.toString().padLeft(2, '0');
  final who = name.trim().isEmpty ? 'The person who set this up' : name.trim();
  return '$who started $what alone at $h:$m and has not answered an "Are you OK?" check in the AI Exercise app. '
      'Please call or check on them. (Sent automatically.)';
}
