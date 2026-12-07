import 'package:ai_exercise/features/settings/feedback.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('feedback text has the message, screen and phone details only', () {
    final t = feedbackText(kind: FeedbackKind.problem, message: '  Timer froze  ', screen: 'Workout', osVersion: '16');
    expect(t, contains('Something broke'));
    expect(t, contains('Timer froze'));
    expect(t, contains('Screen: Workout'));
    expect(t, contains('App build: dev'));
    expect(t, contains('Android 16'));
    final bare = feedbackText(kind: FeedbackKind.idea, message: 'More stretches', includeDetails: false);
    expect(bare, isNot(contains('App build')));
    expect(bare, isNot(contains('Screen:')));
  });
}
