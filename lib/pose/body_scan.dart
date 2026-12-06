import 'dart:math' as math;

import 'form_rules.dart';

/// Rough body proportions and posture from a front and a side photo.
/// Everything here is an estimate from body-point positions, not a
/// measurement, and it says nothing about body fat or health.
class BodyScanResult {
  const BodyScanResult({
    required this.date,
    this.shoulderHipRatio,
    this.shoulderTiltDeg,
    this.hipTiltDeg,
    this.headForward,
    this.frontPhoto,
    this.sidePhoto,
    this.waistCm,
    this.hipsCm,
    this.chestCm,
    this.armCm,
  });

  final DateTime date;
  final double? shoulderHipRatio;
  final double? shoulderTiltDeg;
  final double? hipTiltDeg;

  /// Horizontal ear-to-shoulder offset as a share of torso length (side photo).
  final double? headForward;

  /// Paths of photos kept privately on the phone, if the person chose to keep them.
  final String? frontPhoto;
  final String? sidePhoto;

  /// Optional tape-measure numbers: far more accurate than the photo estimate.
  final double? waistCm;
  final double? hipsCm;
  final double? chestCm;
  final double? armCm;

  Map<String, double?> get measurements => {
    'Waist': waistCm,
    'Hips': hipsCm,
    'Chest': chestCm,
    'Upper arm': armCm,
  };

  String? get frameLabel {
    final r = shoulderHipRatio;
    if (r == null) return null;
    if (r >= 1.45) return 'Shoulders broader than hips';
    if (r <= 1.15) return 'Hips about as wide as shoulders';
    return 'Balanced shoulders and hips';
  }

  /// Plain-language findings with exercise ids that can help.
  List<ScanFinding> get findings => [
    if (frameLabel != null)
      ScanFinding(
        'Frame: $frameLabel',
        'Every frame is a good frame. Your plan trains the whole body evenly.',
        const [],
      ),
    if ((shoulderTiltDeg ?? 0) > 4)
      const ScanFinding(
        'One shoulder sits a little higher',
        'Common and often from habits like carrying a bag on one side. These moves help balance it.',
        ['scap_squeeze', 'band_pull_apart', 'chest_stretch'],
      ),
    if ((hipTiltDeg ?? 0) > 4)
      const ScanFinding(
        'One hip sits a little higher',
        'Often from standing on one leg more. Side-body strength work helps.',
        ['side_leg_raise', 'clamshell', 'glute_bridge'],
      ),
    if ((headForward ?? 0) > 0.25)
      const ScanFinding(
        'Head sits forward of your shoulders',
        'Very common with phone and desk use. These moves help you stand taller.',
        ['chin_tuck', 'scap_squeeze', 'chest_stretch'],
      ),
    // Only call posture even when every measure was actually taken.
    if (shoulderTiltDeg != null &&
        hipTiltDeg != null &&
        headForward != null &&
        shoulderTiltDeg! <= 4 &&
        hipTiltDeg! <= 4 &&
        headForward! <= 0.25)
      const ScanFinding('Posture looks even', 'No posture changes needed in your plan.', []),
    if (shoulderTiltDeg == null || hipTiltDeg == null || headForward == null)
      const ScanFinding(
        'Not enough to judge some of your posture',
        'Part of your body wasn\'t clear in the photos. Try again in good light, about 2 to 3 metres away, '
            'with your whole body in view.',
        [],
      ),
  ];

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'shoulderHipRatio': shoulderHipRatio,
    'shoulderTiltDeg': shoulderTiltDeg,
    'hipTiltDeg': hipTiltDeg,
    'headForward': headForward,
    'frontPhoto': frontPhoto,
    'sidePhoto': sidePhoto,
    'waistCm': waistCm,
    'hipsCm': hipsCm,
    'chestCm': chestCm,
    'armCm': armCm,
  };

  factory BodyScanResult.fromJson(Map<dynamic, dynamic> j) => BodyScanResult(
    date: DateTime.parse(j['date'] as String),
    shoulderHipRatio: (j['shoulderHipRatio'] as num?)?.toDouble(),
    shoulderTiltDeg: (j['shoulderTiltDeg'] as num?)?.toDouble(),
    hipTiltDeg: (j['hipTiltDeg'] as num?)?.toDouble(),
    headForward: (j['headForward'] as num?)?.toDouble(),
    frontPhoto: j['frontPhoto'] as String?,
    sidePhoto: j['sidePhoto'] as String?,
    waistCm: (j['waistCm'] as num?)?.toDouble(),
    hipsCm: (j['hipsCm'] as num?)?.toDouble(),
    chestCm: (j['chestCm'] as num?)?.toDouble(),
    armCm: (j['armCm'] as num?)?.toDouble(),
  );
}

class ScanFinding {
  const ScanFinding(this.title, this.detail, this.exerciseIds);
  final String title;
  final String detail;
  final List<String> exerciseIds;
}

double _dist(Point a, Point b) => math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));

double _tiltDeg(Point a, Point b) {
  final dx = (b.x - a.x).abs();
  final dy = (b.y - a.y).abs();
  return math.atan2(dy, dx == 0 ? 1e-6 : dx) * 180 / math.pi;
}

bool _ok(Point? p) => p != null && p.likelihood >= 0.5;

/// Measurements from a front-facing photo. Returns null if key points are missing.
({double ratio, double shoulderTilt, double hipTilt})? analyseFront(Skeleton s) {
  final ls = s[Joint.leftShoulder], rs = s[Joint.rightShoulder];
  final lh = s[Joint.leftHip], rh = s[Joint.rightHip];
  if (!_ok(ls) || !_ok(rs) || !_ok(lh) || !_ok(rh)) return null;
  final hipW = _dist(lh!, rh!);
  if (hipW < 1) return null;
  return (
    ratio: _dist(ls!, rs!) / hipW,
    shoulderTilt: _tiltDeg(ls, rs),
    hipTilt: _tiltDeg(lh, rh),
  );
}

/// Forward-head estimate from a side photo. Returns null if points are missing.
double? analyseSide(Skeleton s) {
  final side = bestSide(s);
  final ear = side.shoulder == Joint.leftShoulder ? s[Joint.leftEar] : s[Joint.rightEar];
  final sh = s[side.shoulder], hip = s[side.hip];
  if (!_ok(ear) || !_ok(sh) || !_ok(hip)) return null;
  final torso = _dist(sh!, hip!);
  if (torso < 1) return null;
  return (ear!.x - sh.x).abs() / torso;
}

/// Before/after comparison between the first and the latest scan.
/// Posture numbers going down means standing more evenly.
List<String> compareScans(BodyScanResult first, BodyScanResult latest) {
  final out = <String>[];
  String trend(String what, double? a, double? b, {required double minChange, String unit = ''}) {
    final d = b! - a!;
    if (d.abs() < minChange) return '$what: about the same';
    final better = d < 0;
    return '$what: ${better ? 'improved' : 'changed'} (${a.toStringAsFixed(1)}$unit to ${b.toStringAsFixed(1)}$unit)';
  }

  if (first.headForward != null && latest.headForward != null) {
    out.add(trend('Head position', first.headForward! * 100, latest.headForward! * 100, minChange: 3, unit: '%'));
  }
  if (first.shoulderTiltDeg != null && latest.shoulderTiltDeg != null) {
    out.add(trend('Shoulder level', first.shoulderTiltDeg, latest.shoulderTiltDeg, minChange: 1, unit: '°'));
  }
  if (first.hipTiltDeg != null && latest.hipTiltDeg != null) {
    out.add(trend('Hip level', first.hipTiltDeg, latest.hipTiltDeg, minChange: 1, unit: '°'));
  }
  for (final k in first.measurements.keys) {
    final a = first.measurements[k], b = latest.measurements[k];
    if (a != null && b != null) {
      final d = b - a;
      out.add(d.abs() < 0.5
          ? '$k: about the same'
          : '$k: ${d > 0 ? '+' : ''}${d.toStringAsFixed(1)} cm (${a.toStringAsFixed(1)} to ${b.toStringAsFixed(1)})');
    }
  }
  return out;
}
