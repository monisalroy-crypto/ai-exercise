import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

import '../../domain/exercise_library.dart';
import '../../domain/models.dart';

part 'exercise_demo_side.dart';
part 'exercise_demo_front.dart';

/// Free, built-in animated demos: a see-through, glowing body with its skeleton
/// and joints drawn on top, drawn by the app from keyframes, so there are no
/// video files, licences or downloads.
/// Side view, facing right. Coordinates run 0..1, y downwards, floor at 0.9.
typedef DemoPose = Map<String, Offset>;

/// Exercises that share another exercise's movement.
const _aliases = {
  'jog_drills': 'high_knees',
  'pressure_relief': 'seated_forward_reach',
  'pelvic_floor_slow': 'pursed_lip_breathing',
  'pelvic_floor_quick': 'pursed_lip_breathing',
  'seated_tummy_brace': 'pursed_lip_breathing',
  'dual_stand_count': 'single_leg_stand',
  'dual_march_names': 'march',
  'dual_heel_toe_months': 'march',
  'bed_glute_squeeze': 'quad_set',
  'heel_thump': 'calf_raise',
  'stomp_march': 'march',
  'small_jumps': 'jumping_jacks',
  'wall_back_press': 'scap_squeeze',
  'wrist_extension_hold': 'scap_squeeze',
  'shoulder_turnout_hold': 'scap_squeeze',
  'calf_raise_hold': 'calf_raise',
  'side_lying_hip_hold': 'standing_hip_abduction',
  'goblet_squat': 'squat',
  'step_up': 'march',
  'heel_toe_walk': 'march',
  'farmer_carry': 'march',
  'core_brace': 'pelvic_tilt',
  'heel_drop': 'calf_raise',
  'wall_slide': 'wall_finger_walk',
  'db_hammer_curl': 'db_curl',
  'reverse_lunge': 'lunge',
  'split_squat': 'lunge',
  'sumo_squat': 'squat',
  'jump_rope': 'calf_raise',
  'rope_alt_step': 'march',
  'rope_step_over': 'march',
  'prone_swimmers': 'superman',
  'single_leg_bridge': 'bridge_march',
  'seated_db_chest_press': 'seated_punches',
  'seated_db_row': 'seated_row_squeeze',
  'seated_db_press': 'seated_arm_press',
  'db_push_press': 'db_shoulder_press',
  'db_curl_press': 'db_curl',
  'db_sit_to_stand': 'sit_to_stand',
  'band_deadlift': 'db_rdl',
  'band_squat': 'squat',
  'band_assisted_pull_up': 'pull_up',
  'bar_supported_knee_lift': 'hanging_knee_raise',
  'bar_single_knee_lift': 'hanging_knee_raise',
  'step_tap': 'march',
  'low_step_up': 'march',
  'step_mountain_climber': 'mountain_climber',
  'decline_plank': 'plank',
  'hanging_side_knee_raise': 'hanging_knee_raise',
  'db_fly': 'db_floor_press',
  'db_squeeze_press': 'db_floor_press',
  'band_chest_press': 'seated_punches',
  'band_pushup': 'pushup',
  'db_front_raise': 'shoulder_raise',
  'band_curl': 'db_curl',
  'band_triceps_extension': 'db_overhead_triceps',
  'db_suitcase_carry': 'march',
  'db_dead_bug': 'dead_bug',
  'band_dead_bug': 'dead_bug',
  'db_hip_bridge': 'glute_bridge',
  'db_split_squat': 'lunge',
  'db_calf_raise': 'calf_raise',
  'db_sumo_squat': 'squat',
  'band_glute_bridge': 'glute_bridge',
  'band_kickback': 'glute_kickback',
  'chin_up': 'pull_up',
  'negative_pull_up': 'pull_up',
  'incline_pushup': 'knee_pushup',
  'decline_pushup': 'pushup',
  'bulgarian_split_squat': 'lunge',
  'elevated_bridge': 'glute_bridge',
  'rope_high_knee': 'high_knees',
  'standing_hip_flexion': 'single_leg_stand',
  'bridge_march': 'glute_bridge',
  'bent_knee_calf_raise': 'calf_raise',
  'band_knee_extension': 'mini_squat',
  'wall_plus': 'wall_pushup',
};

/// Props drawn behind the figure, such as a wall or chair.
const _props = {
  'wheelchair_push': 'chair',
  'pursed_lip_breathing': 'chair',
  'seated_band_external_rotation': 'chair',
  'seated_db_curl': 'chair',
  'seated_overhead_triceps': 'chair',
  'seated_lateral_raise': 'chair',
  'seated_front_raise': 'chair',
  'seated_band_pull_apart': 'chair',
  'seated_band_leg_press': 'chair',
  'seated_leg_raise': 'chair',
  'seated_knee_tuck': 'chair',
  'seated_lean_back': 'chair',
  'seated_elbow_to_knee': 'chair',
  'seated_bottle_twist': 'chair',
  'seated_jacks': 'chair',
  'seated_uppercuts': 'chair',
  'seated_fast_feet': 'chair',
  'seated_arm_circles': 'chair',
  'seated_chest_opener': 'chair',
  'seated_neck_side_stretch': 'chair',
  'seated_forward_reach': 'chair',
  'seated_cat_cow': 'chair',
  'upper_back_stretch': 'chair',
  'wrist_extensor_stretch': 'chair',
  'seated_hip_flexor_stretch': 'chair',
  'wall_lean_stretch': 'wall',
  'wall_pushup': 'wall',
  'wall_sit': 'wallLeft',
  'calf_stretch': 'wall',
  'wall_finger_walk': 'wall',
  'pull_up': 'bar',
  'scap_pull_up': 'bar',
  'hanging_knee_raise': 'bar',
  'hanging_leg_raise': 'bar',
  'dead_hang': 'bar',
  'wall_slide': 'wall',
  'sciatic_glide': 'chair',
  'hamstring_stretch': 'chair',
  'chin_tuck': 'chair',
  'ankle_pumps': 'chair',
  'seated_hamstring_curl': 'chair',
  'wall_plus': 'wall',
  'sit_to_stand': 'chair',
  'seated_march': 'chair',
  'seated_knee_extension': 'chair',
  'seated_heel_toe_raise': 'chair',
  'seated_arm_press': 'chair',
  'seated_row_squeeze': 'chair',
  'seated_punches': 'chair',
};

/// The prop drawn behind an exercise's demo ('chair', 'wall', ...), if any.
String? demoPropFor(String exerciseId) => _props[_aliases[exerciseId] ?? exerciseId];

bool hasDemo(String exerciseId) =>
    _demos.containsKey(_aliases[exerciseId] ?? exerciseId) ||
    _frontDemos.containsKey(exerciseId) ||
    _frontDemos.containsKey(_aliases[exerciseId] ?? exerciseId);

/// Moves done with one arm or leg at a time: the other limb stays where it
/// was in the first frame (on the floor, on the chair, by the side).
const _oneSided = {
  'open_book',
  'seated_band_leg_press',
  'seated_leg_raise',
  'seated_elbow_to_knee',
  'seated_knee_extension',
  'heel_slide',
  'prone_quad_stretch',
  'glute_kickback',
  'sciatic_glide',
  'quad_set',
  'standing_quad_stretch',
  'leg_swings',
  'thread_the_needle',
  'seated_hip_flexor_stretch',
};

const _limbPairs = [('el2', 'el'), ('wr2', 'wr'), ('kn2', 'kn'), ('an2', 'an')];

/// Joints every resolved frame has, so the figure always has two arms and two legs.
const demoJoints = ['head', 'sh', 'el', 'wr', 'hip', 'kn', 'an', 'el2', 'wr2', 'kn2', 'an2'];

/// Frames with the far arm and leg filled in. For two-sided moves the far
/// limb moves with the near one (hidden behind it in side view); for
/// one-sided moves it stays in its starting place.
List<DemoPose> demoFramesFor(String exerciseId) {
  final id = _aliases[exerciseId] ?? exerciseId;
  final raw = _demos[id] ?? const <DemoPose>[];
  if (raw.isEmpty) return const [];
  final rest = raw.first;
  final oneSided = _oneSided.contains(id);
  return [
    for (final f in raw)
      {
        ...f,
        for (final (far, near) in _limbPairs)
          if (!f.containsKey(far)) far: (oneSided ? (rest[far] ?? rest[near]) : f[near])!,
      },
  ];
}

/// How a band is drawn for each band exercise.
enum BandStyle { anchorFront, anchorHigh, standOn, knees, hands, foot, footToHand }

const _bandStyles = {
  'band_curl': BandStyle.standOn,
  'band_triceps_extension': BandStyle.standOn,
  'band_squat': BandStyle.standOn,
  'band_deadlift': BandStyle.standOn,
  'band_side_step': BandStyle.knees,
  'band_glute_bridge': BandStyle.knees,
  'band_clamshell': BandStyle.knees,
  'band_chest_press': BandStyle.hands,
  'band_chest_fly': BandStyle.hands,
  'band_pull_apart': BandStyle.hands,
  'band_pushup': BandStyle.hands,
  'band_face_pull': BandStyle.anchorHigh,
  'band_triceps_pushdown': BandStyle.anchorHigh,
  'band_woodchop': BandStyle.anchorHigh,
  'band_eversion': BandStyle.foot,
  'seated_hamstring_curl': BandStyle.foot,
  'band_knee_extension': BandStyle.foot,
  'band_kickback': BandStyle.footToHand,
  'seated_band_leg_press': BandStyle.footToHand,
  'seated_band_pull_apart': BandStyle.hands,
  'seated_band_external_rotation': BandStyle.hands,
};

/// What equipment the demo draws for an exercise, or null for none.
String? demoEquipmentFor(String exerciseId) {
  final e = exercisesById[exerciseId];
  if (e == null) return null;
  return switch (e.equipment) {
    Equipment.dumbbells || Equipment.waterBottles => 'dumbbell',
    Equipment.kettlebell => 'kettlebell',
    Equipment.resistanceBand => 'band',
    Equipment.pullUpBar => 'bar',
    Equipment.stairs => 'step',
    Equipment.jumpRope => 'rope',
    Equipment.chair => 'chair',
    Equipment.none || Equipment.mat => null,
  };
}

BandStyle bandStyleFor(String exerciseId) => _bandStyles[exerciseId] ?? BandStyle.anchorFront;

bool _upright(List<DemoPose> frames) => frames.every((f) => f['head']!.dy < f['hip']!.dy - 0.12);

/// Front-view frames, or empty when the move can only be shown from the side
/// (lying down, on hands and knees).
List<DemoPose> frontFramesFor(String exerciseId) {
  final own = _frontDemos[exerciseId] ?? _frontDemos[_aliases[exerciseId] ?? exerciseId];
  if (own != null) return own;
  final side = demoFramesFor(exerciseId);
  if (side.isEmpty || !_upright(side)) return const [];
  return [for (final f in side) _frontFromSide(f)];
}

bool hasFrontView(String exerciseId) => frontFramesFor(exerciseId).isNotEmpty;

class ExerciseDemo extends StatefulWidget {
  const ExerciseDemo({super.key, required this.exerciseId, this.height = 220, this.initialFront = false});
  final String exerciseId;
  final double height;

  /// Start on the front view when there is one.
  final bool initialFront;

  @override
  State<ExerciseDemo> createState() => _ExerciseDemoState();
}

class _ExerciseDemoState extends State<ExerciseDemo> with SingleTickerProviderStateMixin {
  late final String _id = _aliases[widget.exerciseId] ?? widget.exerciseId;
  late final List<DemoPose> _sideFrames = demoFramesFor(widget.exerciseId);
  late final List<DemoPose> _frontFrames = frontFramesFor(widget.exerciseId);
  late final String? _equipment = demoEquipmentFor(widget.exerciseId);
  late final BandStyle _band = bandStyleFor(widget.exerciseId);
  late bool _front = _sideFrames.isEmpty || (widget.initialFront && _frontFrames.isNotEmpty);
  List<DemoPose> get _frames => _front ? _frontFrames : _sideFrames;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 1300 * (_sideFrames.isEmpty ? _frontFrames : _sideFrames).length.clamp(1, 99)),
  );
  bool _playing = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.of(context).disableAnimations;
    if (_frames.length > 1 && !reduce && _playing) {
      _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  DemoPose _poseAt(double t) {
    final frames = _frames;
    final n = frames.length;
    if (n == 1) return frames.first;
    // Go through frames and back to the start, easing at each frame.
    final pos = t * n;
    final i = pos.floor() % n;
    final local = Curves.easeInOut.transform(pos - pos.floor());
    final a = frames[i];
    final b = frames[(i + 1) % n];
    return {
      for (final k in {...a.keys, ...b.keys}) k: Offset.lerp(a[k] ?? b[k], b[k] ?? a[k], local)!,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_frames.isEmpty) return const SizedBox.shrink();
    const colors = _DemoColors(
      bodyFill: DemoPalette.fillTop,
      farFill: DemoPalette.fillBottom,
      outline: DemoPalette.edge,
      floor: DemoPalette.floor,
      kit: DemoPalette.kit,
      band: DemoPalette.band,
    );
    final prop = _props[_id] ?? (_equipment == 'chair' ? 'chair' : (_equipment == 'bar' ? 'bar' : null));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label:
              'Animated demonstration, ${_front ? 'front' : 'side'} view. Tap to pause or play. '
              'The steps are written below.',
          image: true,
          child: GestureDetector(
            onTap: () => setState(() {
              _playing = !_playing;
              _playing ? _c.repeat() : _c.stop();
            }),
            child: Container(
              height: widget.height,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const RadialGradient(
                  radius: 0.9,
                  colors: [DemoPalette.backgroundCentre, DemoPalette.backgroundEdge],
                ),
              ),
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => CustomPaint(
                  size: Size.infinite,
                  painter: _front
                      ? _FrontPainter(_poseAt(_c.value), prop: prop, equipment: _equipment, band: _band, colors: colors)
                      : _FigurePainter(
                          _poseAt(_c.value),
                          prop: prop,
                          equipment: _equipment,
                          band: _band,
                          colors: colors,
                        ),
                ),
              ),
            ),
          ),
        ),
        if (_frontFrames.isNotEmpty && _sideFrames.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Side')),
                ButtonSegment(value: true, label: Text('Front')),
              ],
              selected: {_front},
              onSelectionChanged: (v) => setState(() => _front = v.first),
            ),
          ),
      ],
    );
  }
}

class _DemoColors {
  const _DemoColors({
    required this.bodyFill,
    required this.farFill,
    required this.outline,
    required this.floor,
    required this.kit,
    required this.band,
  });
  final Color bodyFill;
  final Color farFill;
  final Color outline;
  final Color floor;
  final Color kit;
  final Color band;
}

Paint _cap(Color c, double width) => Paint()
  ..color = c
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..style = PaintingStyle.stroke;

/// Shared drawing of floor, props and equipment for both views.
abstract class _DemoPainterBase extends CustomPainter {
  _DemoPainterBase(this.pose, {this.prop, this.equipment, required this.band, required this.colors});
  final DemoPose pose;
  final String? prop;
  final String? equipment;
  final BandStyle band;
  final _DemoColors colors;

  late double side;
  late double dx;
  Offset p(Offset o) => Offset(dx + o.dx * side, o.dy * side);

  /// Raises the figure when it stands on a step.
  double get lift => equipment == 'step' ? 0.05 : 0;
  Offset? at(String k) => pose[k] == null ? null : p(pose[k]!.translate(0, -lift));

  void setUp(Size size) {
    side = size.height;
    dx = (size.width - side) / 2;
  }

  /// Faint grid behind the figure, like a motion-capture screen.
  void drawGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = DemoPalette.grid
      ..strokeWidth = 1;
    final step = side / 12;
    for (var x = dx % step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  /// A limb from [a] to [b]: [r1] and [r2] are the half-widths at each end and
  /// [bulge] widens the middle, like a muscle.
  Path limb(Offset a, Offset b, double r1, double r2, [double bulge = 0]) {
    final d = b - a;
    final len = d.distance;
    if (len < 0.5) return Path()..addOval(Rect.fromCircle(center: a, radius: math.max(r1, r2)));
    final n = Offset(-d.dy / len, d.dx / len);
    final ang = math.atan2(d.dy, d.dx);
    final rm = (r1 + r2) / 2 + bulge;
    final mid = (a + b) / 2;
    Offset ctl(double sgn) {
      final p0 = a + n * (sgn * r1);
      final p2 = b + n * (sgn * r2);
      final pm = mid + n * (sgn * rm);
      return pm * 2 - (p0 + p2) / 2;
    }

    final c1 = ctl(1);
    final c2 = ctl(-1);
    final end1 = b + n * r2;
    final end2 = a - n * r1;
    return Path()
      ..moveTo((a + n * r1).dx, (a + n * r1).dy)
      ..quadraticBezierTo(c1.dx, c1.dy, end1.dx, end1.dy)
      ..arcTo(Rect.fromCircle(center: b, radius: r2), ang + math.pi / 2, -math.pi, false)
      ..quadraticBezierTo(c2.dx, c2.dy, end2.dx, end2.dy)
      ..arcTo(Rect.fromCircle(center: a, radius: r1), ang - math.pi / 2, -math.pi, false)
      ..close();
  }

  /// A smooth closed shape through [pts].
  Path smoothClosed(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    final n = pts.length;
    for (var i = 0; i < n; i++) {
      final p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n];
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path..close();
  }

  /// Draws [parts] as one see-through, glowing body: a soft blue fill (overlaps
  /// don't show as darker seams), faint inner lines where parts overlap, and a
  /// bright glowing outline.
  void drawGlassBody(Canvas canvas, Size size, List<Path> parts, {bool far = false}) {
    if (parts.isEmpty) return;
    final bounds = Offset.zero & size;
    canvas.saveLayer(bounds, Paint()..color = Color.fromRGBO(0, 0, 0, far ? 0.2 : 0.42));
    final fill = Paint()
      ..shader = ui.Gradient.linear(Offset(dx, 0), Offset(dx + side * 0.3, side), const [
        DemoPalette.fillTop,
        DemoPalette.fillBottom,
      ]);
    for (final part in parts) {
      canvas.drawPath(part, fill);
    }
    final inner = Paint()
      ..color = DemoPalette.innerLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = side * 0.004
      ..blendMode = BlendMode.srcATop;
    for (final part in parts) {
      canvas.drawPath(part, inner);
    }
    canvas.restore();
    for (final glow in [true, false]) {
      canvas.saveLayer(
        bounds,
        Paint()
          ..imageFilter = glow ? ui.ImageFilter.blur(sigmaX: side * 0.02, sigmaY: side * 0.02) : null
          ..color = Color.fromRGBO(0, 0, 0, far ? 0.45 : 1),
      );
      final edge = Paint()
        ..color = glow ? DemoPalette.glow : DemoPalette.edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = side * (glow ? 0.02 : 0.011);
      for (final part in parts) {
        canvas.drawPath(part, edge);
      }
      // Keep only the outer half of each line, so the outline traces the
      // whole body and not every part inside it.
      final cut = Paint()..blendMode = BlendMode.dstOut;
      for (final part in parts) {
        canvas.drawPath(part, cut);
      }
      canvas.restore();
    }
  }

  /// The skeleton: bones as lines and joints as dots.
  void drawSkeleton(Canvas canvas, List<(String, String)> bones, List<String> joints) {
    final bone = _cap(DemoPalette.bone.withValues(alpha: 0.92), side * 0.009);
    for (final (a, b) in bones) {
      if (at(a) != null && at(b) != null) canvas.drawLine(at(a)!, at(b)!, bone);
    }
    for (final j in joints) {
      final c = at(j);
      if (c == null) continue;
      canvas.drawCircle(c, side * 0.017, Paint()..color = DemoPalette.jointRing);
      canvas.drawCircle(c, side * 0.011, Paint()..color = DemoPalette.joint);
    }
  }

  void drawFloorAndProps(Canvas canvas, Size size, {required bool front}) {
    drawGrid(canvas, size);
    final w = side * 0.035;
    final floorPaint = Paint()
      ..color = colors.floor
      ..strokeWidth = 3;
    canvas.drawLine(Offset(0, 0.9 * side + w / 2), Offset(size.width, 0.9 * side + w / 2), floorPaint);
    final heavy = Paint()
      ..color = colors.floor
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    if (prop == 'bar') {
      canvas.drawLine(p(const Offset(0.25, 0.05)), p(const Offset(0.80, 0.05)), heavy);
    } else if (!front && prop == 'wall') {
      canvas.drawLine(p(const Offset(0.83, 0.05)), p(const Offset(0.83, 0.9)), heavy);
    } else if (!front && prop == 'wallLeft') {
      canvas.drawLine(p(const Offset(0.32, 0.05)), p(const Offset(0.32, 0.9)), heavy);
    } else if (prop == 'chair') {
      final chair = Paint()
        ..color = colors.floor
        ..strokeWidth = 5
        ..style = PaintingStyle.stroke;
      if (front) {
        canvas.drawRect(Rect.fromPoints(p(const Offset(0.36, 0.40)), p(const Offset(0.64, 0.69))), chair);
        canvas.drawLine(p(const Offset(0.37, 0.69)), p(const Offset(0.37, 0.9)), chair);
        canvas.drawLine(p(const Offset(0.63, 0.69)), p(const Offset(0.63, 0.9)), chair);
      } else {
        canvas.drawLine(p(const Offset(0.33, 0.69)), p(const Offset(0.55, 0.69)), chair);
        canvas.drawLine(p(const Offset(0.35, 0.69)), p(const Offset(0.35, 0.9)), chair);
        canvas.drawLine(p(const Offset(0.53, 0.69)), p(const Offset(0.53, 0.9)), chair);
        canvas.drawLine(p(const Offset(0.35, 0.69)), p(const Offset(0.33, 0.40)), chair);
      }
    }
    if (equipment == 'step') {
      final r = RRect.fromRectAndRadius(
        Rect.fromPoints(p(const Offset(0.18, 0.85)), p(Offset(0.82, 0.9 + w / side / 2))),
        Radius.circular(side * 0.01),
      );
      canvas.drawRRect(r, Paint()..color = colors.floor);
    }
  }

  void drawDumbbell(Canvas canvas, Offset c, {bool faint = false}) {
    final color = faint ? colors.kit.withValues(alpha: 0.45) : colors.kit;
    final half = side * 0.045;
    canvas.drawLine(c.translate(-half, 0), c.translate(half, 0), _cap(color, side * 0.018));
    for (final sx in [-half, half]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c.translate(sx, 0), width: side * 0.03, height: side * 0.075),
          Radius.circular(side * 0.01),
        ),
        Paint()..color = color,
      );
    }
  }

  void drawKettlebell(Canvas canvas, Offset hand) {
    final body = hand.translate(0, side * 0.055);
    canvas.drawCircle(body, side * 0.042, Paint()..color = colors.kit);
    canvas.drawArc(
      Rect.fromCenter(center: hand.translate(0, side * 0.02), width: side * 0.05, height: side * 0.05),
      3.14,
      3.14,
      false,
      _cap(colors.kit, side * 0.012),
    );
  }

  /// Hands that hold weights or band ends: near first.
  List<Offset> hands();
  List<Offset> feet();
  List<Offset> knees();

  void drawKit(Canvas canvas) {
    final hs = hands();
    switch (equipment) {
      case 'dumbbell':
        for (final (i, h) in hs.indexed) {
          drawDumbbell(canvas, h, faint: i > 0 && this is _FigurePainter);
        }
      case 'kettlebell':
        if (hs.isNotEmpty) drawKettlebell(canvas, hs.first);
      case 'band':
        final paint = _cap(colors.band, side * 0.014);
        final f = feet();
        switch (band) {
          case BandStyle.standOn:
            for (final (i, h) in hs.indexed) {
              if (f.isNotEmpty) canvas.drawLine(f[i.clamp(0, f.length - 1)], h, paint);
            }
          case BandStyle.knees:
            final k = knees();
            if (k.length > 1) {
              canvas.drawLine(k[0], k[1], paint);
            } else if (k.isNotEmpty) {
              canvas.drawOval(Rect.fromCenter(center: k.first, width: side * 0.09, height: side * 0.05), paint);
            }
          case BandStyle.hands:
            if (hs.length > 1) canvas.drawLine(hs[0], hs[1], paint);
            if (hs.length == 1) canvas.drawLine(hs[0], at('sh')!, paint);
          case BandStyle.foot:
            if (f.isNotEmpty) canvas.drawLine(f.first, Offset(f.first.dx + side * 0.25, f.first.dy), paint);
          case BandStyle.footToHand:
            if (f.isNotEmpty && hs.isNotEmpty) canvas.drawLine(f.first, hs.first, paint);
          case BandStyle.anchorHigh || BandStyle.anchorFront when this is _FrontPainter:
            // The band runs toward or away from the viewer: show the handles.
            for (final h in hs) {
              canvas.drawCircle(h, side * 0.022, paint);
            }
          case BandStyle.anchorHigh:
            for (final h in hs) {
              canvas.drawLine(h, p(const Offset(0.92, 0.08)), paint);
            }
          case BandStyle.anchorFront:
            for (final h in hs) {
              canvas.drawLine(h, Offset(dx + 0.97 * side, h.dy), paint);
            }
        }
      case 'rope':
        if (hs.isEmpty) return;
        final a = hs.first;
        final b = hs.length > 1 ? hs[1] : hs.first;
        final floorY = p(const Offset(0, 0.93)).dy;
        final midX = (a.dx + b.dx) / 2;
        // A loop from one hand, down under the feet and back up to the other.
        final spread = this is _FrontPainter ? side * 0.12 : side * 0.22;
        final path = Path()
          ..moveTo(a.dx, a.dy)
          ..cubicTo(a.dx - spread, a.dy + side * 0.2, midX - spread, floorY, midX, floorY)
          ..cubicTo(midX + spread, floorY, b.dx + spread, b.dy + side * 0.2, b.dx, b.dy);
        canvas.drawPath(path, _cap(colors.kit, side * 0.01));
    }
  }
}

class _FigurePainter extends _DemoPainterBase {
  _FigurePainter(super.pose, {super.prop, super.equipment, required super.band, required super.colors});

  @override
  List<Offset> hands() => [
    ?at('wr'),
    if (at('wr2') != null && (pose['wr2']! - pose['wr']!).distance > 0.02) at('wr2')!,
  ];
  @override
  List<Offset> feet() => [?at('an')];
  @override
  List<Offset> knees() => [?at('kn')];

  /// Side view torso: chest at the front, seat at the back, narrower waist.
  Path _torso(Offset sh, Offset hip) {
    final d = hip - sh;
    final len = d.distance;
    if (len < 0.5) return limb(sh, hip, side * 0.06, side * 0.055);
    final u = d / len;
    final n = Offset(u.dy, -u.dx); // points to the front of the body
    Offset at(double t, double w) => sh + u * (len * t) + n * (w * side);
    const outline = [
      (-0.12, 0.03), (-0.05, 0.058), (0.15, 0.068), (0.35, 0.06), (0.6, 0.05), (0.85, 0.056), (1.02, 0.05), // front
      (1.12, 0.0), (1.05, -0.05), (0.92, -0.066), (0.7, -0.05), (0.45, -0.044), (0.15, -0.05), (-0.05, -0.045), // back
      (-0.12, -0.02),
    ];
    return smoothClosed([for (final (t, w) in outline) at(t, w)]);
  }

  @override
  void paint(Canvas canvas, Size size) {
    setUp(size);
    drawFloorAndProps(canvas, size, front: false);

    // See-through body built from shaped parts (tapered limbs with a muscle
    // bulge, a torso with chest and seat), then the skeleton on top.
    Offset? toe(String ankle) {
      final a = pose[ankle];
      if (a == null) return null;
      // Toes stay on the floor unless the whole foot is lifted.
      return p(Offset(a.dx + 0.075, a.dy > 0.84 ? 0.9 : a.dy + 0.01).translate(0, -lift));
    }

    double r(double v) => v * side;
    // The far arm and leg sit a little up and back, so both can be seen.
    final farShift = Offset(-0.018 * side, -0.012 * side);
    Offset? far(String k) => at(k) == null ? null : at(k)! + farShift;

    final sh = at('sh'), hip = at('hip'), head = at('head');
    final farParts = <Path>[
      if (hip != null && far('kn2') != null) limb(hip, far('kn2')!, r(0.058), r(0.04), r(0.008)),
      if (far('kn2') != null && far('an2') != null) limb(far('kn2')!, far('an2')!, r(0.038), r(0.024), r(0.01)),
      if (far('an2') != null && toe('an2') != null) limb(far('an2')!, toe('an2')! + farShift, r(0.022), r(0.014)),
      if (sh != null && far('el2') != null) limb(sh, far('el2')!, r(0.034), r(0.026), r(0.006)),
      if (far('el2') != null && far('wr2') != null) limb(far('el2')!, far('wr2')!, r(0.026), r(0.018), r(0.004)),
    ];
    final bodyParts = <Path>[
      if (sh != null && hip != null) _torso(sh, hip),
      if (sh != null && head != null) limb(sh, Offset.lerp(sh, head, 0.55)!, r(0.026), r(0.022)),
      if (sh != null && head != null) Path()..addOval(Rect.fromCenter(center: head, width: r(0.1), height: r(0.116))),
      if (hip != null && at('kn') != null) limb(hip, at('kn')!, r(0.06), r(0.042), r(0.009)),
      if (at('kn') != null && at('an') != null) limb(at('kn')!, at('an')!, r(0.04), r(0.025), r(0.011)),
      if (at('an') != null && toe('an') != null) limb(at('an')!, toe('an')!, r(0.024), r(0.015)),
    ];
    final el = at('el'), wr = at('wr');
    final armParts = <Path>[
      if (sh != null && el != null) limb(sh, el, r(0.036), r(0.027), r(0.007)),
      if (el != null && wr != null) limb(el, wr, r(0.027), r(0.019), r(0.005)),
      if (el != null && wr != null && (wr - el).distance > 0)
        limb(wr, wr + (wr - el) / (wr - el).distance * r(0.035), r(0.02), r(0.016)),
    ];

    drawGlassBody(canvas, size, farParts, far: true);
    drawGlassBody(canvas, size, bodyParts);
    drawGlassBody(canvas, size, armParts);

    // Far side skeleton, faint and shifted like the far limbs.
    canvas.save();
    canvas.translate(farShift.dx, farShift.dy);
    final farBone = _cap(DemoPalette.bone.withValues(alpha: 0.4), side * 0.007);
    for (final (x, y) in [('hip', 'kn2'), ('kn2', 'an2'), ('sh', 'el2'), ('el2', 'wr2')]) {
      if (at(x) != null && at(y) != null) {
        canvas.drawLine(at(x)! - (x == 'hip' || x == 'sh' ? farShift : Offset.zero), at(y)!, farBone);
      }
    }
    for (final j in ['el2', 'wr2', 'kn2', 'an2']) {
      if (at(j) != null) {
        canvas.drawCircle(at(j)!, side * 0.009, Paint()..color = DemoPalette.joint.withValues(alpha: 0.5));
      }
    }
    canvas.restore();
    drawSkeleton(
      canvas,
      const [('head', 'sh'), ('sh', 'hip'), ('hip', 'kn'), ('kn', 'an'), ('sh', 'el'), ('el', 'wr')],
      const ['sh', 'el', 'wr', 'hip', 'kn', 'an'],
    );
    drawKit(canvas);
  }

  @override
  bool shouldRepaint(_FigurePainter old) => old.pose != pose || old.colors.bodyFill != colors.bodyFill;
}

/// Front view: both sides of the body drawn the same.
class _FrontPainter extends _DemoPainterBase {
  _FrontPainter(super.pose, {super.prop, super.equipment, required super.band, required super.colors});

  @override
  List<Offset> hands() => [?at('wrR'), ?at('wrL')];
  @override
  List<Offset> feet() => [?at('anR'), ?at('anL')];
  @override
  List<Offset> knees() => [?at('knR'), ?at('knL')];

  @override
  void paint(Canvas canvas, Size size) {
    setUp(size);
    drawFloorAndProps(canvas, size, front: true);
    double r(double v) => v * side;
    Path? part(String a, String b, double r1, double r2, [double bulge = 0]) =>
        at(a) != null && at(b) != null ? limb(at(a)!, at(b)!, r(r1), r(r2), r(bulge)) : null;

    final head = at('head');
    final shR = at('shR'), shL = at('shL'), hipR = at('hipR'), hipL = at('hipL');
    final neckBase = shR != null && shL != null ? Offset.lerp(shR, shL, 0.5) : null;
    Path? torso;
    if (shR != null && shL != null && hipR != null && hipL != null) {
      final cx = (shR.dx + shL.dx + hipR.dx + hipL.dx) / 4;
      Offset out(Offset o, double by) => o.translate((o.dx >= cx ? 1 : -1) * by * side, 0);
      final waistR = Offset.lerp(shR, hipR, 0.62)!, waistL = Offset.lerp(shL, hipL, 0.62)!;
      torso = smoothClosed([
        out(shR, 0.03).translate(0, -0.01 * side),
        out(Offset.lerp(shR, hipR, 0.25)!, 0.02),
        out(waistR, 0.002),
        out(hipR, 0.03),
        out(hipR, 0.012).translate(0, 0.035 * side),
        Offset.lerp(hipR, hipL, 0.5)!.translate(0, 0.045 * side),
        out(hipL, 0.012).translate(0, 0.035 * side),
        out(hipL, 0.03),
        out(waistL, 0.002),
        out(Offset.lerp(shL, hipL, 0.25)!, 0.02),
        out(shL, 0.03).translate(0, -0.01 * side),
        neckBase!.translate(0, -0.012 * side),
      ]);
    }
    Path? foot(String k, double dir) {
      final a = at(k);
      return a == null ? null : limb(a, a.translate(dir * side * 0.035, side * 0.008), r(0.022), r(0.016));
    }

    final bodyParts = <Path>[
      ?torso,
      if (head != null && neckBase != null) limb(neckBase, Offset.lerp(neckBase, head, 0.55)!, r(0.026), r(0.022)),
      if (head != null) Path()..addOval(Rect.fromCenter(center: head, width: r(0.1), height: r(0.116))),
      ?part('hipR', 'knR', 0.055, 0.04, 0.008),
      ?part('knR', 'anR', 0.038, 0.024, 0.01),
      ?part('hipL', 'knL', 0.055, 0.04, 0.008),
      ?part('knL', 'anL', 0.038, 0.024, 0.01),
      ?foot('anR', -1),
      ?foot('anL', 1),
    ];
    final armParts = <Path>[
      ?part('shR', 'elR', 0.034, 0.026, 0.006),
      ?part('elR', 'wrR', 0.026, 0.018, 0.004),
      ?part('shL', 'elL', 0.034, 0.026, 0.006),
      ?part('elL', 'wrL', 0.026, 0.018, 0.004),
      for (final w in ['wrR', 'wrL'])
        if (at(w) != null) Path()..addOval(Rect.fromCircle(center: at(w)!, radius: r(0.02))),
    ];
    drawGlassBody(canvas, size, bodyParts);
    drawGlassBody(canvas, size, armParts);
    if (head != null && neckBase != null && hipR != null && hipL != null) {
      final hipMid = Offset.lerp(hipR, hipL, 0.5)!;
      final bone = _cap(DemoPalette.bone.withValues(alpha: 0.92), side * 0.009);
      canvas.drawLine(head, neckBase, bone);
      canvas.drawLine(neckBase, hipMid, bone);
    }
    drawSkeleton(
      canvas,
      const [
        ('shR', 'shL'), ('hipR', 'hipL'), ('shR', 'elR'), ('elR', 'wrR'), ('shL', 'elL'), ('elL', 'wrL'), //
        ('hipR', 'knR'), ('knR', 'anR'), ('hipL', 'knL'), ('knL', 'anL'),
      ],
      const ['shR', 'shL', 'elR', 'elL', 'wrR', 'wrL', 'hipR', 'hipL', 'knR', 'knL', 'anR', 'anL'],
    );
    drawKit(canvas);
  }

  @override
  bool shouldRepaint(_FrontPainter old) => old.pose != pose || old.colors.bodyFill != colors.bodyFill;
}
