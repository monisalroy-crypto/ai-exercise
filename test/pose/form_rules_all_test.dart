import 'package:ai_exercise/domain/exercise_library.dart';
import 'package:ai_exercise/pose/form_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// Front-on skeleton: both sides visible.
Skeleton front({
  Point lSh = const Point(150, 100),
  Point rSh = const Point(250, 100),
  Point lWr = const Point(150, 250),
  Point rWr = const Point(250, 250),
  Point lHip = const Point(160, 250),
  Point rHip = const Point(240, 250),
  Point lKn = const Point(160, 350),
  Point rKn = const Point(240, 350),
  Point lAn = const Point(160, 450),
  Point rAn = const Point(240, 450),
}) => {
  Joint.leftShoulder: lSh,
  Joint.rightShoulder: rSh,
  Joint.leftElbow: Point((lSh.x + lWr.x) / 2, (lSh.y + lWr.y) / 2),
  Joint.rightElbow: Point((rSh.x + rWr.x) / 2, (rSh.y + rWr.y) / 2),
  Joint.leftWrist: lWr,
  Joint.rightWrist: rWr,
  Joint.leftHip: lHip,
  Joint.rightHip: rHip,
  Joint.leftKnee: lKn,
  Joint.rightKnee: rKn,
  Joint.leftAnkle: lAn,
  Joint.rightAnkle: rAn,
};

/// Side-on skeleton: left side clear, right side faint.
Skeleton side(Map<Joint, Point> left) {
  const mirror = {
    Joint.leftShoulder: Joint.rightShoulder,
    Joint.leftElbow: Joint.rightElbow,
    Joint.leftWrist: Joint.rightWrist,
    Joint.leftHip: Joint.rightHip,
    Joint.leftKnee: Joint.rightKnee,
    Joint.leftAnkle: Joint.rightAnkle,
  };
  return {
    ...left,
    for (final e in left.entries)
      if (mirror[e.key] != null) mirror[e.key]!: Point(e.value.x, e.value.y, 0.4),
  };
}

FormFeedback feed(FormRule r, List<Skeleton> cycle, {int times = 1}) {
  late FormFeedback fb;
  for (var n = 0; n < times; n++) {
    for (final f in cycle) {
      for (var i = 0; i < 8; i++) {
        fb = r.update(f);
      }
    }
  }
  return fb;
}

void main() {
  test('every form-check exercise has a working rule', () {
    final checked = exerciseLibrary.where((e) => e.formCheck != null).toList();
    expect(checked.length, greaterThanOrEqualTo(110));
    for (final e in checked) {
      expect(ruleFor(e.formCheck!), isNotNull, reason: '${e.id} -> ${e.formCheck}');
      expect(ruleFor(e.formCheck!)!.id, e.formCheck, reason: e.id);
    }
  });

  test('curl counts reps and flags a swinging elbow', () {
    const sh = Point(100, 100);
    final down = side({
      Joint.leftShoulder: sh,
      Joint.leftElbow: const Point(100, 200),
      Joint.leftWrist: const Point(100, 300),
    });
    final up = side({
      Joint.leftShoulder: sh,
      Joint.leftElbow: const Point(100, 200),
      Joint.leftWrist: const Point(140, 130),
    });
    final r = ruleFor('curl')!;
    feed(r, [down, up, down], times: 3);
    expect(r.reps, 3);
    expect(r.score, 100);

    final swung = side({
      Joint.leftShoulder: sh,
      Joint.leftElbow: const Point(180, 170),
      Joint.leftWrist: const Point(200, 100),
    });
    expect(feed(r, [swung]).cue, 'Keep your elbow by your side');
  });

  test('pull-up counts from straight arms to chin up', () {
    final hang = side({
      Joint.leftShoulder: const Point(100, 200),
      Joint.leftElbow: const Point(100, 130),
      Joint.leftWrist: const Point(100, 60),
    });
    final top = side({
      Joint.leftShoulder: const Point(100, 80),
      Joint.leftElbow: const Point(150, 110),
      Joint.leftWrist: const Point(100, 60),
    });
    final r = ruleFor('pull_up')!;
    feed(r, [hang, top, hang], times: 2);
    expect(r.reps, 2);
  });

  test('side raise counts to shoulder height and warns when too high', () {
    final down = front();
    final up = front(lWr: const Point(0, 105), rWr: const Point(400, 105));
    final r = ruleFor('lateral_raise')!;
    feed(r, [down, up, down], times: 2);
    expect(r.reps, 2);
    expect(r.score, 100);
    final over = front(lWr: const Point(110, -50), rWr: const Point(290, -50));
    expect(feed(r, [over]).cue, 'Stop at shoulder height');
  });

  test('leg swing counts a lifted leg', () {
    final stand = front(lSh: const Point(160, 100));
    final lifted = front(lSh: const Point(160, 100), rAn: const Point(340, 423));
    final r = ruleFor('leg_swing')!;
    feed(r, [stand, lifted, stand], times: 3);
    expect(r.reps, 3);
  });

  test('leg and knee spreads count opening and closing', () {
    final closed = front(); // feet hip-width apart still counts as closed
    final open = front(lAn: const Point(100, 430), rAn: const Point(300, 430));
    final legs = ruleFor('leg_spread')!;
    feed(legs, [closed, open, closed], times: 2);
    expect(legs.reps, 2);

    final kClosed = front(lKn: const Point(195, 350), rKn: const Point(205, 350));
    final kOpen = front(lKn: const Point(130, 330), rKn: const Point(270, 330));
    final knees = ruleFor('knee_spread')!;
    feed(knees, [kClosed, kOpen, kClosed], times: 2);
    expect(knees.reps, 2);
  });

  test('pull-apart counts hands moving apart and back', () {
    final together = front(lWr: const Point(160, 120), rWr: const Point(240, 120));
    final wide = front(lWr: const Point(75, 120), rWr: const Point(325, 120));
    final r = ruleFor('pull_apart')!;
    feed(r, [together, wide, together], times: 2);
    expect(r.reps, 2);
  });

  test('side bend counts a lean and warns when too far', () {
    final r = ruleFor('side_bend')!;
    final tall = front();
    final lean = front(lSh: const Point(205, 105), rSh: const Point(300, 125));
    feed(r, [tall, lean, tall], times: 2);
    expect(r.reps, 2);
    final far = front(lSh: const Point(330, 180), rSh: const Point(380, 260));
    expect(feed(r, [far]).cue, 'Not so far, a gentle lean is enough');
  });

  test('small knee bend counts and warns on a deep bend', () {
    Skeleton leg(Point hip) =>
        side({Joint.leftHip: hip, Joint.leftKnee: const Point(100, 300), Joint.leftAnkle: const Point(100, 400)});
    final r = ruleFor('small_knee_bend')!;
    feed(r, [leg(const Point(100, 200)), leg(const Point(40, 220)), leg(const Point(100, 200))], times: 2);
    expect(r.reps, 2);
    expect(feed(r, [leg(const Point(10, 290))]).cue, 'Only bend a little for this one');
  });

  test('hold rules check position', () {
    final hang = ruleFor('hang')! as HoldRule;
    expect(
      hang
          .update(
            side({
              Joint.leftShoulder: const Point(100, 200),
              Joint.leftElbow: const Point(100, 130),
              Joint.leftWrist: const Point(100, 60),
              Joint.leftHip: const Point(100, 350),
            }),
          )
          .cue,
      isNull,
    );
    expect(
      hang
          .update(
            side({
              Joint.leftShoulder: const Point(100, 100),
              Joint.leftElbow: const Point(100, 200),
              Joint.leftWrist: const Point(100, 300),
              Joint.leftHip: const Point(100, 250),
            }),
          )
          .cue,
      'Hold the bar overhead',
    );

    final quad = ruleFor('quad_stretch')! as HoldRule;
    Skeleton q(Point ankle) =>
        side({Joint.leftHip: const Point(100, 200), Joint.leftKnee: const Point(100, 300), Joint.leftAnkle: ankle});
    expect(quad.update(q(const Point(110, 210))).cue, isNull);
    expect(quad.update(q(const Point(100, 400))).cue, 'Bring your heel closer to your bottom');

    final bridge = ruleFor('bridge_hold')! as HoldRule;
    Skeleton b(Point hip) =>
        side({Joint.leftShoulder: const Point(0, 300), Joint.leftHip: hip, Joint.leftKnee: const Point(250, 220)});
    expect(bridge.update(b(const Point(150, 250))).cue, isNull);
    expect(bridge.update(b(const Point(150, 320))).cue, 'Keep your hips up');

    final tall = ruleFor('tall_hold')! as HoldRule;
    expect(
      tall.update(side({Joint.leftShoulder: const Point(100, 100), Joint.leftHip: const Point(100, 250)})).cue,
      isNull,
    );
    expect(
      tall.update(side({Joint.leftShoulder: const Point(160, 110), Joint.leftHip: const Point(100, 250)})).cue,
      'Stand tall, don\'t lean',
    );

    final lying = ruleFor('lying_leg_stretch')! as HoldRule;
    Skeleton l(Point knee, Point ankle) => side({
      Joint.leftShoulder: const Point(0, 300),
      Joint.leftHip: const Point(150, 300),
      Joint.leftKnee: knee,
      Joint.leftAnkle: ankle,
    });
    expect(lying.update(l(const Point(200, 200), const Point(250, 100))).cue, isNull);
    expect(lying.update(l(const Point(250, 300), const Point(350, 300))).cue, 'Raise your leg a little higher');
  });
}
