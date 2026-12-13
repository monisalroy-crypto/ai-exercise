import 'dart:math' as math;

import 'form_rules.dart';

/// One line of the "get set up" checklist shown before counting starts.
class SetupItem {
  const SetupItem(this.label, this.ok, this.fix);
  final String label;
  final bool ok;

  /// What to do when it isn't OK, in plain words.
  final String fix;
}

enum Facing { sideOn, facing, any }

/// Which way the person should stand, read from the rule's own setup hint.
Facing facingFor(FormRule rule) {
  final h = rule.setupHint.toLowerCase();
  if (h.contains('side-on') && !h.contains('or face')) return Facing.sideOn;
  if (h.contains('face the camera') && !h.contains('side-on')) return Facing.facing;
  return Facing.any;
}

/// Checks framing, distance, light and which way the person is turned. [width] and [height] are the upright image
/// size in the same units as the skeleton points.
/// With no [rule] (the camera is still guessing the move) it wants the whole body.
List<SetupItem> checkSetup(Skeleton s, FormRule? rule, {required double width, required double height}) {
  final j = bestSide(s);
  final needed = rule?.requiredJoints(j) ?? [j.shoulder, j.hip, j.knee, j.ankle];
  final seen = needed.where((x) => (s[x]?.likelihood ?? 0) >= 0.5).length;
  final inView = s.isNotEmpty && seen == needed.length;

  // Distance: how much of the picture the visible body fills, and whether it touches the edges.
  final pts = s.values.where((p) => p.likelihood >= 0.5).toList();
  var distanceOk = false;
  var distanceFix = 'Step into view';
  if (pts.isNotEmpty && width > 0 && height > 0) {
    final minX = pts.map((p) => p.x).reduce(math.min), maxX = pts.map((p) => p.x).reduce(math.max);
    final minY = pts.map((p) => p.y).reduce(math.min), maxY = pts.map((p) => p.y).reduce(math.max);
    final fill = math.max((maxY - minY) / height, (maxX - minX) / width);
    final edge = minX < width * 0.02 || maxX > width * 0.98 || minY < height * 0.02 || maxY > height * 0.98;
    if (edge || fill > 0.92) {
      distanceFix = 'Step back a little, or move the phone further away';
    } else if (fill < 0.35) {
      distanceFix = 'Come a little closer';
    } else {
      distanceOk = true;
    }
  }

  // Light: the camera is unsure of the joints it needs.
  final needLikelihood = needed.map((x) => s[x]?.likelihood ?? 0).toList();
  final avg = needLikelihood.isEmpty ? 0.0 : needLikelihood.reduce((a, b) => a + b) / needLikelihood.length;
  final lightOk = inView && avg >= 0.8;

  final items = <SetupItem>[
    SetupItem('Body in view', inView, 'Move so the camera can see ${_partsFor(needed)}'),
    SetupItem('Distance', distanceOk, distanceFix),
    SetupItem('Light', lightOk, 'Find brighter light, with the light in front of you, not behind'),
  ];

  final facing = rule == null ? Facing.any : facingFor(rule);
  if (facing != Facing.any) {
    final turned = _turn(s);
    final ok = turned == null ? facing == Facing.sideOn : (facing == Facing.sideOn ? turned < 0.45 : turned > 0.45);
    items.add(
      SetupItem(
        facing == Facing.sideOn ? 'Turned side-on' : 'Facing the camera',
        ok,
        facing == Facing.sideOn ? 'Turn sideways to the camera' : 'Turn to face the camera',
      ),
    );
  }
  return items;
}

bool setupReady(List<SetupItem> items) => items.every((i) => i.ok);

/// Shoulder width compared to torso length: small when side-on, large when facing. Null if we can't tell, which
/// usually means the far shoulder is hidden, i.e. side-on.
double? _turn(Skeleton s) {
  final ls = s[Joint.leftShoulder], rs = s[Joint.rightShoulder], lh = s[Joint.leftHip], rh = s[Joint.rightHip];
  if ([ls, rs, lh, rh].any((p) => p == null || p.likelihood < 0.5)) return null;
  final shoulderW = (ls!.x - rs!.x).abs();
  final midS = Point((ls.x + rs.x) / 2, (ls.y + rs.y) / 2);
  final midH = Point((lh!.x + rh!.x) / 2, (lh.y + rh.y) / 2);
  final torso = math.sqrt(math.pow(midS.x - midH.x, 2) + math.pow(midS.y - midH.y, 2));
  if (torso < 1e-6) return null;
  return shoulderW / torso;
}

String _partsFor(List<Joint> joints) {
  final names = <String>{
    for (final j in joints)
      switch (j) {
        Joint.leftAnkle || Joint.rightAnkle || Joint.leftHeel || Joint.rightHeel => 'your feet',
        Joint.leftFootIndex || Joint.rightFootIndex => 'your feet',
        Joint.leftKnee || Joint.rightKnee => 'your knees',
        Joint.leftHip || Joint.rightHip => 'your hips',
        Joint.leftWrist || Joint.rightWrist || Joint.leftElbow || Joint.rightElbow => 'your arms',
        _ => 'your shoulders',
      },
  };
  final list = names.toList();
  if (list.length == 1) return list.first;
  return '${list.sublist(0, list.length - 1).join(', ')} and ${list.last}';
}
