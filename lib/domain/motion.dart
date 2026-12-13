import 'dart:math';

/// Counting reps and measuring sway from the phone's motion sensor, for people who don't use the camera.
/// Everything here is an estimate: it is shown as a count to check, never as a clinical measure.

/// How a move is counted with the phone in a front trouser pocket. The phone lies along the thigh, so the
/// direction of gravity tells the thigh's angle: upright when standing, flat when sitting or deep in a squat.
class PocketMove {
  const PocketMove({required this.down, required this.up, this.perLegLift = false, this.startSitting = false});

  /// Degrees the thigh must turn from the start position to count the bottom of a rep.
  final double down;

  /// Back within this many degrees of the start position completes the rep.
  final double up;

  /// Knee lifts: the pocket leg is counted, and both legs are assumed to do the same.
  final bool perLegLift;

  /// Starts sitting (seated knee lifts), so the start position is sitting, not standing.
  final bool startSitting;
}

/// Moves that can be counted from the pocket, by exercise id.
const pocketMoves = <String, PocketMove>{
  'sit_to_stand': PocketMove(down: 60, up: 25),
  'db_sit_to_stand': PocketMove(down: 60, up: 25),
  'squat': PocketMove(down: 45, up: 20),
  'goblet_squat': PocketMove(down: 45, up: 20),
  'sumo_squat': PocketMove(down: 40, up: 18),
  'db_sumo_squat': PocketMove(down: 40, up: 18),
  'band_squat': PocketMove(down: 40, up: 18),
  'mini_squat': PocketMove(down: 22, up: 10),
  'step_up': PocketMove(down: 35, up: 15),
  'low_step_up': PocketMove(down: 25, up: 10),
  'lunge': PocketMove(down: 40, up: 18),
  'reverse_lunge': PocketMove(down: 40, up: 18),
  'march': PocketMove(down: 30, up: 12, perLegLift: true),
  'high_knees': PocketMove(down: 45, up: 18, perLegLift: true),
  'stomp_march': PocketMove(down: 30, up: 12, perLegLift: true),
  'seated_march': PocketMove(down: 15, up: 6, perLegLift: true, startSitting: true),
};

/// Counts reps from accelerometer readings (m/s², gravity included). Feed every reading to [add]; it returns
/// true when a rep is completed. The first second of still readings sets the start position.
class PocketRepCounter {
  PocketRepCounter(this.move);
  final PocketMove move;

  final _start = <List<double>>[];
  List<double>? _ref;
  List<double>? _smooth;
  bool _atBottom = false;
  int _reps = 0;
  DateTime? _lastRep;

  /// Readings used to set the start position (about 1 second at the normal sensor rate).
  static const startReadings = 15;

  int get reps => move.perLegLift ? _reps * 2 : _reps;
  bool get ready => _ref != null;

  /// The thigh's current angle from the start position, in degrees (0 before the start is set).
  double get angle => _ref == null || _smooth == null ? 0 : angleBetween(_ref!, _smooth!);

  bool add(double x, double y, double z, DateTime t) {
    final s = _smooth;
    _smooth = s == null ? [x, y, z] : [s[0] * 0.7 + x * 0.3, s[1] * 0.7 + y * 0.3, s[2] * 0.7 + z * 0.3];
    if (_ref == null) {
      _start.add([x, y, z]);
      if (_start.length >= startReadings) {
        _ref = [for (var i = 0; i < 3; i++) _start.map((v) => v[i]).reduce((a, b) => a + b) / _start.length];
      }
      return false;
    }
    final a = angle;
    if (!_atBottom && a >= move.down) {
      _atBottom = true;
    } else if (_atBottom && a <= move.up) {
      _atBottom = false;
      // Ignore impossible double counts from a jolt.
      if (_lastRep != null && t.difference(_lastRep!) < const Duration(milliseconds: 400)) return false;
      _lastRep = t;
      _reps++;
      return true;
    }
    return false;
  }
}

/// Angle between two vectors, in degrees.
double angleBetween(List<double> a, List<double> b) {
  final dot = a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  final na = sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]);
  final nb = sqrt(b[0] * b[0] + b[1] * b[1] + b[2] * b[2]);
  if (na == 0 || nb == 0) return 0;
  return acos((dot / (na * nb)).clamp(-1.0, 1.0)) * 180 / pi;
}

/// Balance stances for the sway test, easiest first.
enum SwayStance {
  feetTogether('Feet together'),
  heelToToe('One foot in front of the other'),
  oneLeg('On one leg');

  const SwayStance(this.label);
  final String label;

  /// Measurement name, so results of different stances are never mixed.
  String get measurement => 'Balance sway: ${label.toLowerCase()}';
}

/// Sway from movement readings (gravity removed, m/s²) while the phone is held flat against the chest.
/// The score is the average size of side-to-side and front-to-back movement, times 100: lower is steadier.
/// A big jolt (a step, or putting a foot down) ends the test early.
class SwayMeter {
  final _sizes = <double>[];
  DateTime? _first;
  DateTime? stoppedAt;

  /// Movement that means a step or a foot down (m/s²).
  static const jolt = 4.0;

  bool get stopped => stoppedAt != null;

  /// Seconds held before a jolt, or null if none.
  double? get heldSeconds =>
      stoppedAt == null || _first == null ? null : stoppedAt!.difference(_first!).inMilliseconds / 1000;

  /// [x] is across the chest, [z] is front to back when the phone is upright against the chest.
  void add(double x, double y, double z, DateTime t) {
    if (stopped) return;
    _first ??= t;
    final size = sqrt(x * x + z * z);
    if (size >= jolt && t.difference(_first!) > const Duration(seconds: 1)) {
      stoppedAt = t;
      return;
    }
    _sizes.add(size);
  }

  /// Sway points: lower is steadier. Null with too few readings.
  int? get score {
    if (_sizes.length < 20) return null;
    final rms = sqrt(_sizes.map((s) => s * s).reduce((a, b) => a + b) / _sizes.length);
    return (rms * 100).round();
  }
}

/// Plain words comparing a new sway score with the last one for the same stance.
String swayChange(int now, int? before) {
  if (before == null) return 'First result for this stance. Do it again in a few weeks to see a change.';
  final diff = now - before;
  if (diff.abs() <= max(3, (before * 0.15).round())) return 'About the same as last time ($before).';
  return diff < 0
      ? 'Steadier than last time ($before).'
      : 'More sway than last time ($before). Tired or rushed? Try again another day.';
}
