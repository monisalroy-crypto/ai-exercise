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
                        child: _Figure(sets: sets, back: false, scheme: scheme, label: 'Front'),
                      ),
                      Expanded(
                        child: _Figure(sets: sets, back: true, scheme: scheme, label: 'Back'),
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
            Text('Darker means more sets. Stretches count too.', style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.sets, required this.back, required this.scheme, required this.label});
  final Map<MuscleGroup, int> sets;
  final bool back;
  final ColorScheme scheme;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: CustomPaint(
          size: Size.infinite,
          painter: _BodyPainter(sets: sets, back: back, scheme: scheme),
        ),
      ),
      Text(label, style: Theme.of(context).textTheme.labelMedium),
    ],
  );
}

class _BodyPainter extends CustomPainter {
  _BodyPainter({required this.sets, required this.back, required this.scheme});
  final Map<MuscleGroup, int> sets;
  final bool back;
  final ColorScheme scheme;

  Color _shade(MuscleGroup m) {
    final n = sets[m] ?? 0;
    if (n == 0) return scheme.surfaceContainerHighest;
    final t = (n / 8).clamp(0.3, 1.0);
    return Color.lerp(scheme.primaryContainer, scheme.primary, t)!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Figure drawn in a 100 x 200 box, scaled to fit and centred.
    final scale = (size.height / 200).clamp(0.1, size.width / 100);
    canvas.translate((size.width - 100 * scale) / 2, (size.height - 200 * scale) / 2);
    canvas.scale(scale);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = scheme.outline;
    void part(RRect r, MuscleGroup? m) {
      canvas.drawRRect(r, Paint()..color = m == null ? scheme.surfaceContainerHigh : _shade(m));
      canvas.drawRRect(r, outline);
    }

    RRect box(double l, double t, double w, double h, [double r = 6]) =>
        RRect.fromLTRBR(l, t, l + w, t + h, Radius.circular(r));

    // Head
    canvas.drawCircle(const Offset(50, 14), 11, Paint()..color = scheme.surfaceContainerHigh);
    canvas.drawCircle(const Offset(50, 14), 11, outline);
    // Shoulders
    part(box(22, 28, 16, 14), MuscleGroup.shoulders);
    part(box(62, 28, 16, 14), MuscleGroup.shoulders);
    // Torso
    if (back) {
      part(box(36, 28, 28, 42), MuscleGroup.back);
      part(box(36, 72, 28, 22), MuscleGroup.glutes);
    } else {
      part(box(36, 28, 28, 24), MuscleGroup.chest);
      part(box(38, 54, 24, 28), MuscleGroup.core);
      part(box(36, 84, 28, 10), MuscleGroup.glutes);
    }
    // Arms
    part(box(18, 44, 12, 46), MuscleGroup.arms);
    part(box(70, 44, 12, 46), MuscleGroup.arms);
    // Legs
    part(box(36, 96, 13, 92), MuscleGroup.legs);
    part(box(51, 96, 13, 92), MuscleGroup.legs);
  }

  @override
  bool shouldRepaint(_BodyPainter old) => old.sets != sets || old.back != back || old.scheme != scheme;
}
