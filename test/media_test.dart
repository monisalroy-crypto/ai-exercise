import 'package:ai_exercise/features/library/exercise_media.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('video ids come from mp4 files in assets/videos', () {
    expect(
      videoIdsFrom([
        'assets/videos/squat.mp4',
        'assets/videos/README.txt',
        'assets/food/x.tsv',
        'assets/videos/pushup.mp4',
      ]),
      {'squat', 'pushup'},
    );
  });

  testWidgets('falls back to the animation when there is no video', (tester) async {
    debugVideoIds = {};
    expect(hasMedia('squat'), isTrue);
    expect(hasVideo('squat'), isFalse);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ExerciseMedia(exerciseId: 'squat')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Show animation'), findsNothing);
    expect(find.text('Show video'), findsNothing);
  });
}
