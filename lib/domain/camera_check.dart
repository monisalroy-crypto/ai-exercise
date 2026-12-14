import '../pose/form_rules.dart' show RangeCalibration;

/// Checking the camera against a physiotherapist's own measurement (with a goniometer, their angle tool), for the
/// two moves where the camera's angle means the same thing as theirs:
/// - heel slides: the camera's deepest knee angle gives the knee bend (180 minus the inside angle);
/// - front arm raise: the camera's highest arm gives the shoulder lift.
/// Done on the same day, the difference shows how far off the camera is for this person. It is not a validation.
const cameraCheckMoves = <String, ({String measure, String move})>{
  'heel_slide': (measure: 'Knee bend', move: 'heel slides'),
  'shoulder_raise': (measure: 'Shoulder lift', move: 'front arm raises'),
};

/// The camera's reading for a range, in the physio's terms (degrees of bend or lift).
int cameraReading(RangeCalibration c) => (180 - c.low).round();

class CameraCheck {
  const CameraCheck({required this.ruleId, required this.date, required this.camera, required this.physio});
  final String ruleId;
  final DateTime date;
  final int camera;
  final int physio;

  /// Positive when the camera reads more than the physio.
  int get difference => camera - physio;

  Map<String, dynamic> toJson() => {'rule': ruleId, 'date': date.toIso8601String(), 'camera': camera, 'physio': physio};

  static CameraCheck? fromJson(Object? j) {
    if (j is! Map) return null;
    final rule = j['rule'], date = DateTime.tryParse('${j['date']}'), c = j['camera'], p = j['physio'];
    if (rule is! String || date == null || c is! num || p is! num) return null;
    return CameraCheck(ruleId: rule, date: date, camera: c.round(), physio: p.round());
  }
}

/// "For knee bend the camera reads about 6° less than your physio (2 checks)." or null with no checks.
String? cameraCheckSummary(List<CameraCheck> checks, String ruleId) {
  final mine = [
    for (final c in checks)
      if (c.ruleId == ruleId) c,
  ];
  if (mine.isEmpty) return null;
  final avg = mine.fold<int>(0, (s, c) => s + c.difference) / mine.length;
  final n = '${mine.length} ${mine.length == 1 ? 'check' : 'checks'}';
  final what = cameraCheckMoves[ruleId]?.measure.toLowerCase() ?? ruleId;
  if (avg.abs() < 3) return 'For $what the camera matched your physio within 3° ($n).';
  return 'For $what the camera reads about ${avg.abs().round()}° ${avg > 0 ? 'more' : 'less'} than your physio '
      '($n). Allow for that when you read its numbers.';
}
