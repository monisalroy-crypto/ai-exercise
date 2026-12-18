/// "Swap scrolling for moves": settings for the scroll-break nudge and the swap-moment reminders, plus a small
/// count of swaps done. All of it stays on this phone.
library;

/// A time of day when the person usually scrolls, with a move they can do right where they are.
class SwapMoment {
  const SwapMoment({required this.id, required this.label, required this.minutes, required this.microId});

  final String id;
  final String label;

  /// Minutes after midnight.
  final int minutes;

  /// The micro workout the reminder offers (see `micro_workouts.dart`).
  final String microId;

  SwapMoment copyWith({int? minutes}) =>
      SwapMoment(id: id, label: label, minutes: minutes ?? this.minutes, microId: microId);

  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'minutes': minutes, 'micro': microId};

  static SwapMoment? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], label = j['label'], minutes = j['minutes'], micro = j['micro'];
    if (id is! String || label is! String || minutes is! int || micro is! String) return null;
    return SwapMoment(id: id, label: label, minutes: minutes.clamp(0, 24 * 60 - 1), microId: micro);
  }
}

/// Moments people commonly reach for the phone. Each one suggests a move that needs no getting up.
const presetMoments = <SwapMoment>[
  SwapMoment(id: 'wake', label: 'Waking up, still in bed', minutes: 7 * 60, microId: 'bed'),
  SwapMoment(id: 'lunch', label: 'Lunch break', minutes: 12 * 60 + 30, microId: 'neck'),
  SwapMoment(id: 'after_work', label: 'Just home, on the sofa', minutes: 18 * 60, microId: 'seated'),
  SwapMoment(id: 'after_dinner', label: 'After dinner', minutes: 19 * 60 + 30, microId: 'seated'),
  SwapMoment(id: 'in_bed', label: 'In bed at night', minutes: 22 * 60 + 30, microId: 'bed'),
];

/// Notification ids for swap moments: 40, 41, ... one per preset (ids 1 to 8 are taken elsewhere).
int momentNotificationId(String momentId) => 40 + presetMoments.indexWhere((m) => m.id == momentId).clamp(0, 9);

/// All swap-moment notification ids, so turning moments off can cancel every one.
List<int> get allMomentNotificationIds => [for (var i = 0; i < presetMoments.length; i++) 40 + i];

class ScrollSwapPrefs {
  const ScrollSwapPrefs({
    this.nudgeOn = false,
    this.nudgeAfter = 20,
    this.maxPerDay = 3,
    this.quietFrom = 22 * 60 + 30,
    this.quietTo = 7 * 60,
    this.apps = const {},
    this.moments = const [],
    this.swaps = const {},
  });

  /// Scroll-break nudge on. Needs "Usage access" in phone Settings.
  final bool nudgeOn;

  /// Minutes of near-nonstop social or video apps before a nudge.
  final int nudgeAfter;

  /// At most this many nudges a day.
  final int maxPerDay;

  /// No nudges between these times (minutes after midnight). Equal values = no quiet time.
  final int quietFrom;
  final int quietTo;

  /// Apps (package names) that count as scrolling. Empty = the phone's social and video apps.
  final Set<String> apps;

  /// Swap moments that are on.
  final List<SwapMoment> moments;

  /// Swaps done, by day ("2026-12-18" -> 2). Only the last 60 days are kept.
  final Map<String, int> swaps;

  static const nudgeChoices = [10, 15, 20, 30, 45, 60];

  ScrollSwapPrefs copyWith({
    bool? nudgeOn,
    int? nudgeAfter,
    int? maxPerDay,
    int? quietFrom,
    int? quietTo,
    Set<String>? apps,
    List<SwapMoment>? moments,
    Map<String, int>? swaps,
  }) => ScrollSwapPrefs(
    nudgeOn: nudgeOn ?? this.nudgeOn,
    nudgeAfter: nudgeAfter ?? this.nudgeAfter,
    maxPerDay: maxPerDay ?? this.maxPerDay,
    quietFrom: quietFrom ?? this.quietFrom,
    quietTo: quietTo ?? this.quietTo,
    apps: apps ?? this.apps,
    moments: moments ?? this.moments,
    swaps: swaps ?? this.swaps,
  );

  Map<String, dynamic> toJson() => {
    'nudgeOn': nudgeOn,
    'nudgeAfter': nudgeAfter,
    'maxPerDay': maxPerDay,
    'quietFrom': quietFrom,
    'quietTo': quietTo,
    'apps': apps.toList(),
    'moments': [for (final m in moments) m.toJson()],
    'swaps': swaps,
  };

  factory ScrollSwapPrefs.fromJson(Map<dynamic, dynamic>? j) {
    if (j == null) return const ScrollSwapPrefs();
    int pick(Object? v, int fallback, int lo, int hi) => v is int ? v.clamp(lo, hi) : fallback;
    return ScrollSwapPrefs(
      nudgeOn: j['nudgeOn'] == true,
      nudgeAfter: pick(j['nudgeAfter'], 20, 5, 120),
      maxPerDay: pick(j['maxPerDay'], 3, 1, 10),
      quietFrom: pick(j['quietFrom'], 22 * 60 + 30, 0, 24 * 60 - 1),
      quietTo: pick(j['quietTo'], 7 * 60, 0, 24 * 60 - 1),
      apps: {
        for (final a in (j['apps'] as List? ?? const []))
          if (a is String) a,
      },
      moments: [for (final m in (j['moments'] as List? ?? const [])) ?SwapMoment.fromJson(m)],
      swaps: {
        for (final MapEntry(:key, :value) in ((j['swaps'] as Map?) ?? const {}).entries)
          if (key is String && value is int) key: value,
      },
    );
  }

  /// Adds one swap for [now]'s day and drops days older than 60.
  ScrollSwapPrefs addSwap(DateTime now) {
    final today = dayKey(now);
    final cutoff = dayKey(now.subtract(const Duration(days: 60)));
    return copyWith(
      swaps: {
        for (final e in swaps.entries)
          if (e.key.compareTo(cutoff) >= 0) e.key: e.value,
        today: (swaps[today] ?? 0) + 1,
      },
    );
  }

  /// Swaps done Monday to Sunday of [now]'s week.
  int swapsThisWeek(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: now.weekday - 1));
    var n = 0;
    for (var i = 0; i < 7; i++) {
      n += swaps[dayKey(monday.add(Duration(days: i)))] ?? 0;
    }
    return n;
  }

  /// Whether [minutes] after midnight falls in the quiet time (which may run past midnight).
  bool isQuiet(int minutes) {
    if (quietFrom == quietTo) return false;
    return quietFrom < quietTo ? minutes >= quietFrom && minutes < quietTo : minutes >= quietFrom || minutes < quietTo;
  }
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The words on a swap-moment reminder. Kind, short and never shaming.
({String title, String body}) momentText(SwapMoment m, String moveTitle) => (
  title: 'Swap a scroll for a move?',
  body: '${m.label}: try the $moveTitle before you pick up your phone. You don\'t need to get up.',
);

/// Package names that count as scrolling when the person hasn't picked their own list. The phone's own app
/// categories (social, video, news) are used as well; this list covers apps that don't set a category.
const knownScrollApps = <String>{
  'com.instagram.android',
  'com.zhiliaoapp.musically', // TikTok
  'com.ss.android.ugc.trill', // TikTok (some regions)
  'com.google.android.youtube',
  'com.facebook.katana',
  'com.facebook.lite',
  'com.twitter.android', // X
  'com.reddit.frontpage',
  'com.snapchat.android',
  'com.pinterest',
  'com.instagram.barcelona', // Threads
  'tv.twitch.android.app',
  'com.netflix.mediaclient',
  'com.linkedin.android',
  'com.tumblr',
  'org.joinmastodon.android',
  'xyz.blueskyweb.app',
};
