import 'package:ai_exercise/pose/body_scan.dart';
import 'package:ai_exercise/pose/form_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('front analysis: proportions and level shoulders', () {
    final r = analyseFront({
      Joint.leftShoulder: const Point(300, 200),
      Joint.rightShoulder: const Point(150, 200),
      Joint.leftHip: const Point(270, 400),
      Joint.rightHip: const Point(170, 400),
    })!;
    expect(r.ratio, closeTo(1.5, 0.01));
    expect(r.shoulderTilt, closeTo(0, 0.01));
    final scan = BodyScanResult(
      date: DateTime(2026),
      shoulderHipRatio: r.ratio,
      shoulderTiltDeg: 0,
      hipTiltDeg: 0,
      headForward: 0.1,
    );
    expect(scan.frameLabel, 'Shoulders broader than hips');
    expect(scan.findings.map((f) => f.title), contains('Posture looks even'));
  });

  test('side analysis flags forward head', () {
    final v = analyseSide({
      Joint.leftEar: const Point(260, 100),
      Joint.leftShoulder: const Point(200, 200),
      Joint.leftHip: const Point(200, 400),
      Joint.leftKnee: const Point(200, 550),
      Joint.leftAnkle: const Point(200, 700),
    })!;
    expect(v, closeTo(0.3, 0.01));
    final scan = BodyScanResult(date: DateTime(2026), headForward: v);
    expect(scan.findings.first.exerciseIds, contains('chin_tuck'));
  });

  test('missing points return null', () {
    expect(analyseFront({Joint.leftShoulder: const Point(0, 0)}), isNull);
  });

  test('comparison shows improvement and measurement change', () {
    final a = BodyScanResult(date: DateTime(2026, 1), headForward: 0.32, waistCm: 92);
    final b = BodyScanResult(date: DateTime(2026, 3), headForward: 0.20, waistCm: 88.5);
    final lines = compareScans(a, b);
    expect(lines.first, startsWith('Head position: improved'));
    expect(lines.last, 'Waist: -3.5 cm (92.0 to 88.5)');
  });

  test('json round trip', () {
    final a = BodyScanResult(date: DateTime(2026, 1), shoulderHipRatio: 1.3, frontPhoto: '/x.jpg', armCm: 30);
    final b = BodyScanResult.fromJson(a.toJson());
    expect(b.shoulderHipRatio, 1.3);
    expect(b.frontPhoto, '/x.jpg');
    expect(b.armCm, 30);
  });

  test('missing measurements are reported, not called even', () {
    final r = BodyScanResult(date: DateTime(2026, 12, 1), shoulderTiltDeg: 1);
    final titles = r.findings.map((f) => f.title).toList();
    expect(titles, isNot(contains('Posture looks even')));
    expect(titles.any((t) => t.startsWith('Not enough')), isTrue);
  });
}
