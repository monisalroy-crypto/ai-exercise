import 'dart:math' as math;

import '../pose/form_rules.dart';

/// Camera games for children (and anyone who wants to play). All three run on the phone from the body points ML Kit
/// finds; nothing is recorded. ML Kit follows one person at a time, so players take turns.
///
/// Every function here works on points scaled to 0..1 of the upright picture, as the player sees it on screen
/// (already mirrored for the front camera).
enum KidsGame { bubbles, freeze, mirror }

extension KidsGameText on KidsGame {
  String get title => switch (this) {
    KidsGame.bubbles => 'Pop the bubbles',
    KidsGame.freeze => 'Freeze dance',
    KidsGame.mirror => 'Copy the shape',
  };

  String get how => switch (this) {
    KidsGame.bubbles =>
      'Bubbles float up. Stand back and reach them with your hands or feet, or tap them on the screen.',
    KidsGame.freeze => 'Dance when the phone says dance. When it says freeze, stand as still as a statue.',
    KidsGame.mirror => 'Make the same shape as the figure on the screen and hold it.',
  };
}

/// Scales a skeleton to 0..1 of the picture, mirrored when [mirror] is true.
Skeleton normalise(Skeleton s, double width, double height, {required bool mirror}) {
  if (width <= 0 || height <= 0) return const {};
  return {
    for (final e in s.entries)
      e.key: Point(mirror ? 1 - e.value.x / width : e.value.x / width, e.value.y / height, e.value.likelihood),
  };
}

double _dist(Point a, Point b) => math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));

// ---------- Pop the bubbles ----------

class Bubble {
  Bubble(this.x, this.y, this.radius);
  double x;
  double y;
  final double radius;
}

/// Bubbles rise from the bottom; hands and feet pop them. Bubbles near the top and sides keep children reaching,
/// stepping and squatting. [seed] makes it repeatable in tests.
class BubbleGame {
  BubbleGame({int? seed, this.maxBubbles = 4}) : _rand = math.Random(seed);
  final math.Random _rand;
  final int maxBubbles;
  final bubbles = <Bubble>[];
  int popped = 0;
  double _sinceSpawn = 0;

  static const poppers = [
    Joint.leftWrist,
    Joint.rightWrist,
    Joint.leftFootIndex,
    Joint.rightFootIndex,
    Joint.leftAnkle,
    Joint.rightAnkle,
  ];

  /// Moves the game on by [dt] seconds. Returns how many bubbles were popped this step.
  int step(Skeleton s, double dt) {
    _sinceSpawn += dt;
    if (bubbles.length < maxBubbles && _sinceSpawn >= 1.2) {
      _sinceSpawn = 0;
      bubbles.add(Bubble(0.12 + _rand.nextDouble() * 0.76, 1.08, 0.06 + _rand.nextDouble() * 0.03));
    }
    for (final b in bubbles) {
      b.y -= dt * 0.08; // slow: about 12 seconds from bottom to top
    }
    bubbles.removeWhere((b) => b.y < -0.1);
    final hands = [
      for (final j in poppers)
        if (s[j] case final p? when p.likelihood >= 0.5) p,
    ];
    var n = 0;
    bubbles.removeWhere((b) {
      final hit = hands.any((p) => _dist(p, Point(b.x, b.y)) <= b.radius + 0.04);
      if (hit) n++;
      return hit;
    });
    popped += n;
    return n;
  }

  /// A finger tap on the screen also pops a bubble, so the game works close up and for anyone who can't stand back.
  /// [x] and [y] are 0..1 of the picture. Returns true when a bubble was popped.
  bool tapAt(double x, double y) {
    final i = bubbles.indexWhere((b) => _dist(Point(x, y), Point(b.x, b.y)) <= b.radius + 0.03);
    if (i < 0) return false;
    bubbles.removeAt(i);
    popped++;
    return true;
  }
}

// ---------- Freeze dance ----------

enum FreezePhase { dance, freeze }

/// Dance for 5 to 9 seconds, then freeze for 4. Moving more than a little during a freeze counts as a wobble; holding
/// still scores a point. The phone says "dance" and "freeze"; play any music you like alongside.
class FreezeGame {
  FreezeGame({int? seed}) : _rand = math.Random(seed) {
    _left = _danceTime();
  }
  final math.Random _rand;
  FreezePhase phase = FreezePhase.dance;
  late double _left;
  int statues = 0;
  int wobbles = 0;
  Skeleton? _still;
  bool _wobbled = false;

  /// Seconds before the phase changes.
  double get secondsLeft => _left;

  /// True while the current freeze has already been spoiled.
  bool get wobbledThisTime => _wobbled;

  double _danceTime() => 5 + _rand.nextDouble() * 4;

  /// Moves on by [dt]. Returns the new phase when it changed, so the screen can speak it.
  FreezePhase? step(Skeleton s, double dt) {
    _left -= dt;
    if (phase == FreezePhase.freeze) {
      // Give a short moment to stop before checking.
      if (_left < 3.4 && s.isNotEmpty) {
        _still ??= s;
        if (!_wobbled && movement(_still!, s) > 0.12) _wobbled = true;
      }
    }
    if (_left > 0) return null;
    if (phase == FreezePhase.dance) {
      phase = FreezePhase.freeze;
      _left = 4;
      _still = null;
      _wobbled = false;
    } else {
      _wobbled ? wobbles++ : statues++;
      phase = FreezePhase.dance;
      _left = _danceTime();
    }
    return phase;
  }
}

/// How far the body moved between two frames, as a share of torso length. Uses the joints seen in both.
double movement(Skeleton a, Skeleton b) {
  final torso = _torso(a) ?? _torso(b);
  if (torso == null || torso < 1e-6) return 0;
  final joints = [
    for (final j in Joint.values)
      if ((a[j]?.likelihood ?? 0) >= 0.5 && (b[j]?.likelihood ?? 0) >= 0.5) j,
  ];
  if (joints.isEmpty) return 0;
  final total = joints.map((j) => _dist(a[j]!, b[j]!)).reduce((x, y) => x + y);
  return total / joints.length / torso;
}

double? _torso(Skeleton s) {
  final ls = s[Joint.leftShoulder], lh = s[Joint.leftHip];
  if (ls == null || lh == null) return null;
  return _dist(ls, lh);
}

// ---------- Copy the shape ----------

/// A shape to copy, described by where each arm points: degrees from straight down, measured away from the body
/// (0 = arm by your side, 90 = straight out to the side, 180 = straight up).
class Shape {
  const Shape(this.name, this.left, this.right);
  final String name;

  /// The player's own left and right arm (on screen, their left arm is on the right in a mirror).
  final double left;
  final double right;
}

const shapes = [
  Shape('Star: both arms up and out', 135, 135),
  Shape('Aeroplane: arms straight out', 90, 90),
  Shape('Rocket: both arms straight up', 175, 175),
  Shape('Wave: one arm up', 175, 10),
  Shape('Wave the other arm', 10, 175),
  Shape('Arms down by your sides', 10, 10),
  Shape('Letter L: one arm up, one out', 175, 90),
  Shape('Other L', 90, 175),
];

/// How far the player's arm points away from straight down, in degrees, or null when the arm can't be seen.
/// [shoulder] and [wrist] are in the normalised, mirrored space, so "away from the body" means toward the outside
/// for that arm.
double? armRaise(Skeleton s, {required bool left}) {
  final sh = s[left ? Joint.leftShoulder : Joint.rightShoulder];
  final wr = s[left ? Joint.leftWrist : Joint.rightWrist];
  if (sh == null || wr == null || sh.likelihood < 0.5 || wr.likelihood < 0.5) return null;
  final dx = (wr.x - sh.x).abs();
  final dy = wr.y - sh.y; // positive = below the shoulder
  return math.atan2(dx, dy) * 180 / math.pi;
}

/// True when both arms are within [tolerance] degrees of the shape.
bool matchesShape(Skeleton s, Shape shape, {double tolerance = 30}) {
  final l = armRaise(s, left: true), r = armRaise(s, left: false);
  if (l == null || r == null) return false;
  return (l - shape.left).abs() <= tolerance && (r - shape.right).abs() <= tolerance;
}

/// Hold each shape for one second to score it, then the next one appears.
class MirrorGame {
  MirrorGame({int? seed}) : _rand = math.Random(seed) {
    shape = shapes[_rand.nextInt(shapes.length)];
  }
  final math.Random _rand;
  late Shape shape;
  int matched = 0;
  double _held = 0;

  /// Share of the hold done, 0..1.
  double get progress => (_held / 1.0).clamp(0, 1);

  /// Returns true when a shape was just completed.
  bool step(Skeleton s, double dt) {
    if (matchesShape(s, shape)) {
      _held += dt;
    } else {
      _held = math.max(0, _held - dt * 2);
    }
    if (_held < 1.0) return false;
    matched++;
    _held = 0;
    var next = shape;
    while (identical(next, shape)) {
      next = shapes[_rand.nextInt(shapes.length)];
    }
    shape = next;
    return true;
  }
}
