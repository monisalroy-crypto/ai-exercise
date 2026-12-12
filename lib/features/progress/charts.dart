import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Simple bar chart: one bar per value, optional dashed target line. Labels under some bars.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    this.target,
    this.height = 140,
    required this.semantics,
  });
  final List<double> values;
  final List<String> labels;
  final double? target;
  final double height;

  /// Read out by screen readers instead of the drawing.
  final String semantics;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: semantics,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _BarPainter(
              values,
              labels,
              target,
              bar: scheme.primary,
              over: scheme.tertiary,
              line: scheme.outline,
              text: Theme.of(context).textTheme.labelSmall!.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(
    this.values,
    this.labels,
    this.target, {
    required this.bar,
    required this.over,
    required this.line,
    required this.text,
  });
  final List<double> values;
  final List<String> labels;
  final double? target;
  final Color bar, over, line;
  final TextStyle text;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const labelH = 16.0;
    final h = size.height - labelH;
    final top = [...values, target ?? 0].reduce(math.max);
    final maxV = top <= 0 ? 1.0 : top * 1.1;
    final slot = size.width / values.length;
    final w = math.max(2.0, slot * 0.6);
    final every = math.max(1, (values.length / 8).ceil());
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      final x = slot * i + (slot - w) / 2;
      if (v > 0) {
        final bh = h * v / maxV;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, h - bh, w, bh), const Radius.circular(3)),
          Paint()..color = target != null && v > target! * 1.1 ? over : bar,
        );
      }
      if (i % every == 0 || i == values.length - 1) {
        final tp = TextPainter(
          text: TextSpan(text: labels[i], style: text),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: slot * every);
        tp.paint(canvas, Offset((slot * i + slot / 2 - tp.width / 2).clamp(0, size.width - tp.width), h + 2));
      }
    }
    if (target != null && target! > 0) {
      final y = h - h * target! / maxV;
      final p = Paint()
        ..color = line
        ..strokeWidth = 1.5;
      for (var x = 0.0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), p);
      }
    }
    canvas.drawLine(Offset(0, h), Offset(size.width, h), Paint()..color = line.withValues(alpha: 0.5));
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => old.values != values || old.target != target;
}

/// Simple line chart over dates, with the first and last values labelled.
class LineChart extends StatelessWidget {
  const LineChart({super.key, required this.points, required this.format, this.height = 140, required this.semantics});
  final List<(DateTime, double)> points;
  final String Function(double) format;
  final double height;
  final String semantics;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: semantics,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _LinePainter(
              points,
              format,
              color: scheme.primary,
              grid: scheme.outline,
              text: Theme.of(context).textTheme.labelSmall!.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.points, this.format, {required this.color, required this.grid, required this.text});
  final List<(DateTime, double)> points;
  final String Function(double) format;
  final Color color, grid;
  final TextStyle text;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const pad = 18.0;
    final h = size.height - pad * 2;
    final t0 = points.first.$1.millisecondsSinceEpoch.toDouble();
    final t1 = points.last.$1.millisecondsSinceEpoch.toDouble();
    var lo = points.map((p) => p.$2).reduce(math.min), hi = points.map((p) => p.$2).reduce(math.max);
    if (hi - lo < 1e-9) {
      lo -= 1;
      hi += 1;
    }
    Offset at((DateTime, double) p) {
      final x = t1 == t0 ? size.width / 2 : 8 + (size.width - 16) * (p.$1.millisecondsSinceEpoch - t0) / (t1 - t0);
      return Offset(x, pad + h - h * (p.$2 - lo) / (hi - lo));
    }

    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final o = at(points[i]);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    for (final p in points) {
      canvas.drawCircle(at(p), 3.5, Paint()..color = color);
    }
    void label((DateTime, double) p, {required bool above}) {
      final o = at(p);
      final tp = TextPainter(
        text: TextSpan(text: format(p.$2), style: text),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((o.dx - tp.width / 2).clamp(0, size.width - tp.width), above ? o.dy - 16 : o.dy + 4));
    }

    label(points.first, above: points.first.$2 >= points.last.$2 || points.length == 1);
    if (points.length > 1) label(points.last, above: points.last.$2 > points.first.$2);
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.points != points;
}
