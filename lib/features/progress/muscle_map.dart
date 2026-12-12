import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/muscles.dart';
import '../../state/providers.dart';

/// "Muscles worked this week": a simple front and back body figure, shaded by
/// how many sets each muscle group got since Monday.
class MuscleMapCard extends ConsumerWidget {
  const MuscleMapCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final sets = muscleSets(ref.watch(workoutLogProvider), monday, DateTime(now.year, now.month, now.day + 1));
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final missing = [
      for (final m in MuscleGroup.values)
        if (sets[m] == 0) muscleLabel(m),
    ];
    final anything = sets.values.any((v) => v > 0);
    final logs = ref.watch(workoutLogProvider);
    final recovering = recoveringMuscles(logs, now);
    final load = loadMessage(loadRatio(logs, now));
    final summary = [
      for (final m in MuscleGroup.values)
        if (sets[m]! > 0) '${muscleLabel(m)} ${sets[m]} ${sets[m] == 1 ? 'set' : 'sets'}',
    ].join(', ');

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text('Muscles worked this week', style: text.titleMedium),
            Semantics(
              label: anything ? 'Muscles worked this week: $summary' : 'No muscles worked yet this week',
              child: ExcludeSemantics(
                child: SizedBox(
                  height: 180,
                  child: Row(
                    children: [
                      Expanded(
                        child: _Figure(shade: _setsShade(sets, scheme), back: false, scheme: scheme, label: 'Front'),
                      ),
                      Expanded(
                        child: _Figure(shade: _setsShade(sets, scheme), back: true, scheme: scheme, label: 'Back'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (!anything)
              const Text('Nothing yet this week. Your first session will light this up.')
            else if (missing.isNotEmpty)
              Text('Not worked yet this week: ${missing.join(', ')}.')
            else
              const Text('Every muscle group got some work this week. Nicely balanced.'),
            if (recovering.isNotEmpty)
              Text(
                'Still recovering from the last 2 days: ${recovering.map(muscleLabel).join(', ')}. '
                'Fresh today: ${MuscleGroup.values.where((m) => !recovering.contains(m)).map(muscleLabel).join(', ')}.',
              ),
            if (load != null) Text(load, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            Text('Darker means more sets. Stretches count too.', style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}

Color Function(MuscleGroup) _setsShade(Map<MuscleGroup, int> sets, ColorScheme scheme) => (m) {
  final n = sets[m] ?? 0;
  if (n == 0) return scheme.surfaceContainerHigh;
  final t = (n / 8).clamp(0.3, 1.0);
  return Color.lerp(scheme.primaryContainer, scheme.primary, t)!;
};

class _Figure extends StatelessWidget {
  const _Figure({required this.shade, required this.back, required this.scheme, required this.label, this.onTap});
  final Color Function(MuscleGroup) shade;
  final bool back;
  final ColorScheme scheme;
  final String label;
  final void Function(MuscleGroup)? onTap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) => GestureDetector(
            onTapUp: onTap == null
                ? null
                : (d) {
                    final m = _BodyPainter.hit(d.localPosition, box.biggest, back);
                    if (m != null) onTap!(m);
                  },
            child: CustomPaint(
              size: Size.infinite,
              painter: _BodyPainter(shade: shade, back: back, scheme: scheme),
            ),
          ),
        ),
      ),
      Text(label, style: Theme.of(context).textTheme.labelMedium),
    ],
  );
}

/// Front and back body figures; tap a muscle area to pick it. The selected
/// group is highlighted. Buttons below the figures give the same choice
/// for screen readers and anyone who finds small areas hard to tap.
class MuscleBodyPicker extends StatelessWidget {
  const MuscleBodyPicker({super.key, required this.selected, required this.onTap, this.height = 220});
  final MuscleGroup? selected;
  final void Function(MuscleGroup) onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Color shade(MuscleGroup m) => m == selected ? scheme.primary : scheme.primaryContainer.withValues(alpha: 0.55);
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            Expanded(
              child: _Figure(shade: shade, back: false, scheme: scheme, label: 'Front', onTap: onTap),
            ),
            Expanded(
              child: _Figure(shade: shade, back: true, scheme: scheme, label: 'Back', onTap: onTap),
            ),
          ],
        ),
      ),
    );
  }
}

class _BodyPainter extends CustomPainter {
  _BodyPainter({required this.shade, required this.back, required this.scheme});
  final Color Function(MuscleGroup) shade;
  final bool back;
  final ColorScheme scheme;

  Color _shade(MuscleGroup m) => shade(m);

  static double _scale(Size size) => (size.height / 200).clamp(0.1, size.width / 100);

  /// Which muscle group, if any, is under [local] in a figure of [size].
  static MuscleGroup? hit(Offset local, Size size, bool back) {
    final scale = _scale(size);
    final o = Offset(
      (local.dx - (size.width - 100 * scale) / 2) / scale,
      (local.dy - (size.height - 200 * scale) / 2) / scale,
    );
    MuscleGroup? best;
    var bestDist = double.infinity;
    for (final (m, pts, mirrored) in back ? _back : _front) {
      for (final shape in [pts, if (mirrored) _mirror(pts)]) {
        if (_smooth(shape).contains(o)) return m;
        // Near misses count too, so small areas are easier to hit.
        final c = shape.reduce((a, b) => a + b) / shape.length.toDouble();
        final d = (c - o).distance;
        if (d < bestDist) (bestDist, best) = (d, m);
      }
    }
    return bestDist < 18 || _outline.contains(o) ? best : null;
  }

  /// Closed smooth curve through the points (Catmull-Rom spline).
  static Path _smooth(List<Offset> pts) {
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    final n = pts.length;
    for (var i = 0; i < n; i++) {
      final p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n];
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path..close();
  }

  static List<Offset> _mirror(List<Offset> pts) => [for (final o in pts) Offset(100 - o.dx, o.dy)];

  /// Left half of the body outline, top of the neck down to the foot, in a
  /// 100 x 200 box. Mirrored for the right half.
  static const _outlineLeft = [
    Offset(46, 25),
    Offset(44, 29),
    Offset(35, 30),
    Offset(27, 33),
    Offset(23, 41),
    Offset(21, 55),
    Offset(19, 68),
    Offset(17, 82),
    Offset(17, 90),
    Offset(21, 93),
    Offset(24, 86),
    Offset(27, 72),
    Offset(30, 58),
    Offset(33, 52),
    Offset(34, 66),
    Offset(33, 84),
    Offset(32, 100),
    Offset(33, 124),
    Offset(35, 140),
    Offset(35, 160),
    Offset(37, 181),
    Offset(34, 189),
    Offset(45, 189),
    Offset(46, 170),
    Offset(46, 142),
    Offset(48, 115),
    Offset(50, 104),
  ];

  static final _outline = _smooth([..._outlineLeft, ..._mirror(_outlineLeft).reversed]);

  // Muscle areas drawn inside the outline: (group, left-side points, mirrored?).
  static const _front = <(MuscleGroup, List<Offset>, bool)>[
    (
      MuscleGroup.shoulders,
      [Offset(37, 31), Offset(29, 32), Offset(25, 38), Offset(25, 45), Offset(30, 44), Offset(35, 37)],
      true,
    ),
    (
      MuscleGroup.chest,
      [Offset(49, 32), Offset(39, 32), Offset(35, 39), Offset(36, 46), Offset(43, 49), Offset(49, 47)],
      true,
    ),
    (
      MuscleGroup.arms,
      [Offset(25, 47), Offset(30, 46), Offset(30, 56), Offset(28, 64), Offset(23, 64), Offset(22, 55)],
      true,
    ),
    (
      MuscleGroup.arms,
      [Offset(22, 66), Offset(27, 66), Offset(26, 76), Offset(23, 86), Offset(19, 85), Offset(19, 75)],
      true,
    ),
    (
      MuscleGroup.core,
      [
        Offset(43, 51),
        Offset(57, 51),
        Offset(58, 64),
        Offset(57, 78),
        Offset(53, 86),
        Offset(47, 86),
        Offset(43, 78),
        Offset(42, 64),
      ],
      false,
    ),
    (
      MuscleGroup.glutes,
      [Offset(36, 82), Offset(41, 86), Offset(47, 94), Offset(46, 100), Offset(40, 97), Offset(35, 90)],
      true,
    ),
    (
      MuscleGroup.legs,
      [
        Offset(35, 95),
        Offset(41, 100),
        Offset(47, 105),
        Offset(46, 128),
        Offset(43, 137),
        Offset(38, 137),
        Offset(35, 124),
        Offset(34, 106),
      ],
      true,
    ),
    (
      MuscleGroup.legs,
      [Offset(37, 143), Offset(44, 143), Offset(45, 158), Offset(43, 179), Offset(39, 179), Offset(36, 158)],
      true,
    ),
  ];

  static const _back = <(MuscleGroup, List<Offset>, bool)>[
    (MuscleGroup.back, [Offset(50, 27), Offset(45, 29), Offset(37, 32), Offset(43, 37), Offset(50, 45)], true),
    (
      MuscleGroup.shoulders,
      [Offset(36, 31), Offset(29, 32), Offset(25, 38), Offset(25, 45), Offset(30, 44), Offset(35, 37)],
      true,
    ),
    (
      MuscleGroup.back,
      [Offset(37, 38), Offset(44, 39), Offset(49, 48), Offset(49, 66), Offset(44, 70), Offset(38, 60), Offset(35, 49)],
      true,
    ),
    (MuscleGroup.back, [Offset(45, 71), Offset(55, 71), Offset(56, 82), Offset(44, 82)], false),
    (
      MuscleGroup.arms,
      [Offset(25, 47), Offset(30, 46), Offset(30, 56), Offset(28, 64), Offset(23, 64), Offset(22, 55)],
      true,
    ),
    (
      MuscleGroup.arms,
      [Offset(22, 66), Offset(27, 66), Offset(26, 76), Offset(23, 86), Offset(19, 85), Offset(19, 75)],
      true,
    ),
    (MuscleGroup.glutes, [Offset(36, 85), Offset(49, 86), Offset(49, 101), Offset(42, 104), Offset(35, 98)], true),
    (
      MuscleGroup.legs,
      [Offset(35, 105), Offset(48, 107), Offset(47, 130), Offset(44, 137), Offset(38, 137), Offset(34, 123)],
      true,
    ),
    (
      MuscleGroup.legs,
      [Offset(36, 143), Offset(45, 143), Offset(46, 157), Offset(43, 179), Offset(39, 179), Offset(35, 158)],
      true,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Figure drawn in a 100 x 200 box, scaled to fit and centred.
    final scale = _scale(size);
    canvas.translate((size.width - 100 * scale) / 2, (size.height - 200 * scale) / 2);
    canvas.scale(scale);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 / scale * 1.2
      ..strokeJoin = StrokeJoin.round
      ..color = scheme.outline;
    final body = Paint()..color = scheme.surfaceContainerLow;

    // Head and body silhouette
    final head = Rect.fromCenter(center: const Offset(50, 13), width: 17, height: 21);
    canvas.drawOval(head, body);
    canvas.drawOval(head, line);
    canvas.drawPath(_outline, body);

    final gap = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = scheme.surfaceContainerLow;
    for (final (m, pts, mirrored) in back ? _back : _front) {
      for (final shape in [pts, if (mirrored) _mirror(pts)]) {
        final path = _smooth(shape);
        canvas.drawPath(path, Paint()..color = _shade(m));
        canvas.drawPath(path, gap);
      }
    }
    canvas.drawPath(_outline, line);
  }

  @override
  bool shouldRepaint(_BodyPainter old) => true;
}
