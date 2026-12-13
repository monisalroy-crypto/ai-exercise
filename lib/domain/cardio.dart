import 'dart:math' as math;

import 'models.dart';
import 'plan_builder.dart' show suitsPerson;

// Walking, running, cycling and indoor cardio plans, written for this app. Each plan has 3 sessions a week; each
// session is a list of timed parts (warm up, run, walk, cool down). Plans go through the same safety checks as
// exercises: running is high impact, so it follows the same rules as jumping (for example not in gentle mode,
// with some joint and bone conditions, or for 65+ in this app).

enum CardioKind { walk, run, cycle, indoor }

/// One timed part of a session.
class CardioPart {
  const CardioPart(this.label, this.seconds, {this.hard = false});
  final String label;
  final int seconds;

  /// The harder part of an interval (run, push the pace). Used for cues and colour-free labels.
  final bool hard;
}

class CardioSession {
  const CardioSession(this.title, this.parts);
  final String title;
  final List<CardioPart> parts;

  int get seconds => parts.fold(0, (a, p) => a + p.seconds);
  int get minutes => (seconds / 60).round();
}

class CardioPlan {
  const CardioPlan({
    required this.id,
    required this.name,
    required this.kind,
    required this.blurb,
    required this.weeks,
    this.level = 1,
    this.minAge = 6,
    this.traits = const {},
    this.seated = false,
    this.outdoor = false,
    this.before,
  });

  final String id;
  final String name;
  final CardioKind kind;
  final String blurb;

  /// weeks[w][s] = session s of week w+1.
  final List<List<CardioSession>> weeks;
  final int level;
  final int minAge;
  final Set<Trait> traits;
  final bool seated;

  /// Can be done outside, so distance tracking with GPS makes sense.
  final bool outdoor;

  /// What you should be able to do before starting, in plain words.
  final String? before;

  int get sessionCount => weeks.fold(0, (a, w) => a + w.length);

  /// Stand-in exercise so the plan goes through the usual safety checks.
  Exercise get asExercise => Exercise(
    id: 'cardio_$id',
    name: name,
    category: ExerciseCategory.cardio,
    steps: const [],
    seconds: 60,
    level: level,
    traits: traits,
    minAge: minAge,
    seated: seated,
  );
}

const _m = 60;

CardioPart _warm(String what, [int min = 5]) => CardioPart('Warm up: $what', min * _m);
CardioPart _cool(String what, [int min = 5]) => CardioPart('Cool down: $what', min * _m);

List<CardioPart> _repeat(int times, CardioPart a, CardioPart b) => [
  for (var i = 0; i < times; i++) ...[a, b],
];

CardioSession _runWalk(String title, int times, int runSec, int walkSec) => CardioSession(title, [
  _warm('brisk walk'),
  ..._repeat(times, CardioPart('Run gently', runSec, hard: true), CardioPart('Walk', walkSec)),
  _cool('easy walk'),
]);

CardioSession _run(String title, int min) => CardioSession(title, [
  _warm('brisk walk'),
  CardioPart('Run at an easy pace (you can still talk)', min * _m, hard: true),
  _cool('easy walk'),
]);

List<CardioSession> _three(CardioSession s) => [
  CardioSession('${s.title} (1 of 3)', s.parts),
  CardioSession('${s.title} (2 of 3)', s.parts),
  CardioSession('${s.title} (3 of 3)', s.parts),
];

CardioSession _walk(int min) => CardioSession('Brisk walk, $min minutes', [
  const CardioPart('Easy walk to warm up', 3 * _m),
  CardioPart('Brisk walk: a bit out of breath, but you can still talk', (min - 5) * _m, hard: true),
  const CardioPart('Easy walk to cool down', 2 * _m),
]);

CardioSession _walkIntervals(int times) => CardioSession('Faster walking: $times bursts', [
  const CardioPart('Easy walk to warm up', 4 * _m),
  ..._repeat(
    times,
    const CardioPart('Walk fast, swing your arms', 60, hard: true),
    const CardioPart('Walk at your normal pace', 2 * _m),
  ),
  const CardioPart('Easy walk to cool down', 3 * _m),
]);

CardioSession _ride(int min) => CardioSession('Steady ride, $min minutes', [
  _warm('easy pedalling'),
  CardioPart('Steady pedalling: a bit out of breath, but you can still talk', (min - 8) * _m, hard: true),
  _cool('easy pedalling', 3),
]);

CardioSession _rideIntervals(int times) => CardioSession('Ride with harder bursts: $times', [
  _warm('easy pedalling'),
  ..._repeat(times, const CardioPart('Pedal harder', 60, hard: true), const CardioPart('Easy pedalling', 2 * _m)),
  _cool('easy pedalling', 3),
]);

/// Indoor, no equipment, low impact: a circuit of moves for [min] minutes.
CardioSession _indoor(int min, {required bool seated}) {
  final moves = seated
      ? const [
          'Seated marching: lift your knees in turn',
          'Seated punches: punch forward, left and right',
          'Seated heel taps: tap your heels out to the side',
          'Arm circles while marching your feet',
        ]
      : const [
          'March on the spot, lift your knees',
          'Side steps: step to the side and back, swing your arms',
          'Shadow boxing: light punches, stay on your toes or flat feet',
          'Step-touch with arm reaches overhead',
          'Dance to a song you like',
        ];
  final parts = <CardioPart>[const CardioPart('Warm up: easy marching', 3 * _m)];
  var left = (min - 5) * _m;
  var i = 0;
  while (left > 0) {
    final s = math.min(90, left);
    parts.add(CardioPart(moves[i % moves.length], s, hard: true));
    left -= s;
    if (left > 0) {
      final r = math.min(30, left);
      parts.add(CardioPart('Slow down and breathe', r));
      left -= r;
    }
    i++;
  }
  parts.add(const CardioPart('Cool down: slow marching and gentle stretches', 2 * _m));
  return CardioSession('${seated ? 'Chair cardio' : 'Indoor cardio'}, $min minutes', parts);
}

CardioSession _machine(int min, {bool bursts = false}) =>
    CardioSession(bursts ? 'Machine with harder bursts, $min minutes' : 'Steady machine, $min minutes', [
      _warm('easy pace on any machine (treadmill walk, bike, cross-trainer or rower)'),
      if (bursts)
        ..._repeat(
          ((min - 8) / 3).floor(),
          const CardioPart('Harder: push the pace', 60, hard: true),
          const CardioPart('Easy pace', 2 * _m),
        )
      else
        CardioPart('Steady pace: a bit out of breath, but you can still talk', (min - 8) * _m, hard: true),
      _cool('easy pace', 3),
    ]);

final cardioPlans = <CardioPlan>[
  CardioPlan(
    id: 'walk_30',
    name: 'Walking: build up to 30 minutes',
    kind: CardioKind.walk,
    blurb: '8 weeks, 3 walks a week, from 10 to 30 minutes of brisk walking. Good for everyone.',
    outdoor: true,
    weeks: [
      for (final (i, min) in [10, 12, 15, 18, 20, 24, 27, 30].indexed)
        i.isOdd ? [_walk(min), _walkIntervals(3 + i ~/ 2), _walk(min)] : _three(_walk(min)),
    ],
  ),
  CardioPlan(
    id: 'run_5k',
    name: 'Start running: 5K in 9 weeks',
    kind: CardioKind.run,
    blurb: 'From walking to running about 30 minutes without stopping. Short runs with walks in between at first.',
    before: 'You can walk briskly for 30 minutes.',
    level: 2,
    minAge: 13,
    traits: {Trait.highImpact},
    outdoor: true,
    weeks: [
      _three(_runWalk('Run 1 minute, walk 90 seconds, 8 times', 8, 60, 90)),
      _three(_runWalk('Run 90 seconds, walk 2 minutes, 6 times', 6, 90, 120)),
      _three(_runWalk('Run 2 minutes, walk 90 seconds, 6 times', 6, 120, 90)),
      _three(_runWalk('Run 3 minutes, walk 90 seconds, 5 times', 5, 180, 90)),
      [
        _runWalk('Run 5 minutes, walk 2 minutes, 3 times', 3, 300, 120),
        _runWalk('Run 6 minutes, walk 2 minutes, 3 times', 3, 360, 120),
        _runWalk('Run 8 minutes, walk 2 minutes, 2 times', 2, 480, 120),
      ],
      [
        _runWalk('Run 8 minutes, walk 2 minutes, 2 times', 2, 480, 120),
        _runWalk('Run 10 minutes, walk 2 minutes, 2 times', 2, 600, 120),
        _run('Run 15 minutes', 15),
      ],
      [_run('Run 18 minutes', 18), _run('Run 20 minutes', 20), _run('Run 20 minutes', 20)],
      [_run('Run 22 minutes', 22), _run('Run 25 minutes', 25), _run('Run 25 minutes', 25)],
      [_run('Run 28 minutes', 28), _run('Run 30 minutes', 30), _run('Run 30 minutes: your 5K run', 30)],
    ],
  ),
  CardioPlan(
    id: 'run_10k',
    name: 'From 5K to 10K in 8 weeks',
    kind: CardioKind.run,
    blurb: 'Two easy runs and one longer run each week, adding a little at a time.',
    before: 'You can run for 30 minutes without stopping.',
    level: 3,
    minAge: 16,
    traits: {Trait.highImpact, Trait.highIntensity},
    outdoor: true,
    weeks: [
      for (final (easy, long) in [(30, 35), (30, 40), (32, 42), (28, 35), (35, 48), (35, 52), (35, 56), (30, 62)])
        [
          _run('Easy run, $easy minutes', easy),
          _run('Easy run, ${easy - 5} minutes', easy - 5),
          _run('Longer run, $long minutes, slow and steady', long),
        ],
    ],
  ),
  CardioPlan(
    id: 'cycle_6',
    name: 'Cycling: 6 weeks',
    kind: CardioKind.cycle,
    blurb: 'Outdoors or on an exercise bike. Steady rides plus one ride a week with short harder bursts.',
    level: 2,
    outdoor: true,
    weeks: [
      for (final (i, min) in [15, 20, 25, 30, 35, 40].indexed) [_ride(min), _rideIntervals(3 + i), _ride(min)],
    ],
  ),
  CardioPlan(
    id: 'indoor_6',
    name: 'Indoor cardio, no equipment: 6 weeks',
    kind: CardioKind.indoor,
    blurb: 'Marching, side steps, shadow boxing and dancing at home. No jumping, gentle on joints.',
    weeks: [
      for (final min in [10, 12, 15, 18, 20, 25]) _three(_indoor(min, seated: false)),
    ],
  ),
  CardioPlan(
    id: 'chair_cardio',
    name: 'Chair cardio: 6 weeks',
    kind: CardioKind.indoor,
    blurb: 'Get your heart going while sitting on a sturdy chair.',
    seated: true,
    weeks: [
      for (final min in [8, 10, 12, 14, 16, 20]) _three(_indoor(min, seated: true)),
    ],
  ),
  CardioPlan(
    id: 'machines_6',
    name: 'Gym cardio machines: 6 weeks',
    kind: CardioKind.indoor,
    blurb: 'Treadmill walking, bike, cross-trainer or rower. Steady sessions and one with harder bursts.',
    level: 2,
    minAge: 13,
    weeks: [
      for (final min in [15, 20, 22, 25, 28, 30]) [_machine(min), _machine(min, bursts: true), _machine(min)],
    ],
  ),
];

CardioPlan? cardioPlanById(String id) => cardioPlans.where((p) => p.id == id).firstOrNull;

/// Whether a plan suits the person, using the same checks as exercises. Pacing mode allows only walking and
/// chair or indoor cardio.
bool cardioPlanSuits(CardioPlan plan, Profile p, {bool pacing = false}) {
  if (pacing && plan.kind != CardioKind.walk && plan.id != 'chair_cardio' && plan.id != 'indoor_6') return false;
  return suitsPerson(p)(plan.asExercise);
}

/// Why a plan isn't offered, in plain words.
String cardioWhyNot(CardioPlan plan, Profile p) {
  if (p.age < plan.minAge) return 'For ages ${plan.minAge} and up.';
  if (p.seatedOnly && !plan.seated) return 'You have "seated only" on.';
  if (plan.traits.contains(Trait.highImpact)) {
    return 'Running is high impact, and your age, health answers or conditions say to avoid that for now. '
        'Walking is a great choice instead.';
  }
  return 'Doesn\'t suit your health answers or settings right now.';
}

/// Pacing mode: sessions are shortened to [maxMinutes] by trimming the main part, keeping warm-up and cool-down.
CardioSession capSession(CardioSession s, int maxMinutes) {
  if (s.minutes <= maxMinutes) return s;
  final out = <CardioPart>[];
  var left = maxMinutes * 60;
  for (final p in s.parts) {
    if (left <= 0) break;
    final t = math.min(p.seconds, left);
    out.add(CardioPart(p.label, t, hard: p.hard));
    left -= t;
  }
  return CardioSession('${s.title} (shortened for pacing)', out);
}

// ---------------------------------------------------------------------------------------------------------------
// Progress through a plan.

/// Which plan the person follows and which sessions are done ("week.session", both from 1).
class CardioProgress {
  const CardioProgress({required this.planId, this.done = const {}, this.started});
  final String planId;
  final Set<String> done;
  final DateTime? started;

  static String keyOf(int week, int session) => '$week.$session';

  /// Next session to do as (week, session), both from 1, or null when the plan is finished.
  (int, int)? next(CardioPlan plan) {
    for (var w = 0; w < plan.weeks.length; w++) {
      for (var s = 0; s < plan.weeks[w].length; s++) {
        if (!done.contains(keyOf(w + 1, s + 1))) return (w + 1, s + 1);
      }
    }
    return null;
  }

  CardioProgress markDone(int week, int session) =>
      CardioProgress(planId: planId, done: {...done, keyOf(week, session)}, started: started);

  /// Do this week again (after a hard week or a break).
  CardioProgress repeatWeek(int week) => CardioProgress(
    planId: planId,
    done: {
      for (final d in done)
        if (int.tryParse(d.split('.').first) case final w? when w < week) d,
    },
    started: started,
  );

  Map<String, dynamic> toJson() => {
    'planId': planId,
    'done': [...done],
    'started': started?.toIso8601String(),
  };

  static CardioProgress? fromJson(Object? j) {
    if (j is! Map || j['planId'] is! String || cardioPlanById(j['planId'] as String) == null) return null;
    return CardioProgress(
      planId: j['planId'] as String,
      done: {for (final d in (j['done'] as List?) ?? const []) '$d'},
      started: DateTime.tryParse('${j['started']}'),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Distance from GPS points, worked out on the phone.

/// Adds up distance from location fixes, ignoring inaccurate fixes and impossible jumps.
class DistanceTracker {
  DistanceTracker({this.maxSpeedMs = 12, this.maxAccuracyM = 30});

  /// Faster than this between two fixes is a GPS jump, not movement (12 m/s is about 43 km/h; bikes use more).
  final double maxSpeedMs;
  final double maxAccuracyM;
  double meters = 0;
  ({double lat, double lon, DateTime at})? _last;

  void add(double lat, double lon, {required double accuracyM, required DateTime at}) {
    if (accuracyM > maxAccuracyM) return;
    final last = _last;
    if (last == null) {
      _last = (lat: lat, lon: lon, at: at);
      return;
    }
    final d = haversineMeters(last.lat, last.lon, lat, lon);
    final secs = at.difference(last.at).inMilliseconds / 1000;
    if (secs <= 0) return;
    if (d / secs > maxSpeedMs) return; // jump: keep the old point
    if (d < 3) return; // standing still: GPS wobble
    meters += d;
    _last = (lat: lat, lon: lon, at: at);
  }

  /// Forget the last point (after a pause), so the gap isn't counted.
  void breakLine() => _last = null;
}

double haversineMeters(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// "5:42 per km" (or per mile), or null when too short to say.
String? paceText(double meters, Duration moving, {bool miles = false}) {
  if (meters < 100 || moving.inSeconds < 30) return null;
  final unit = miles ? 1609.344 : 1000.0;
  final secPer = moving.inSeconds / (meters / unit);
  if (secPer > 60 * 60) return null;
  final m = secPer ~/ 60;
  final s = (secPer % 60).round().toString().padLeft(2, '0');
  return '$m:$s per ${miles ? 'mile' : 'km'}';
}

String distanceText(double meters, {bool miles = false}) =>
    miles ? '${(meters / 1609.344).toStringAsFixed(2)} miles' : '${(meters / 1000).toStringAsFixed(2)} km';
