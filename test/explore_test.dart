import 'package:ai_exercise/domain/explore.dart';
import 'package:ai_exercise/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

Profile _p(int age, {bool noNumbers = false}) => Profile(
  id: 'p',
  name: 'Sam',
  age: age,
  sex: Sex.female,
  heightCm: 160,
  weightKg: 60,
  goal: Goal.generalFitness,
  noNumbers: noNumbers,
);

void main() {
  test('every item has a unique id and a way to open it', () {
    final ids = exploreItems.map((i) => i.id).toSet();
    expect(ids.length, exploreItems.length);
    for (final i in exploreItems) {
      expect(i.action != ExploreAction.route || i.route != null, isTrue, reason: i.id);
    }
  });

  test('children do not see adult-only items', () {
    final kid = exploreFor(_p(9), noCamera: false, watchAllowed: false).map((i) => i.id);
    expect(kid, isNot(contains('coach')));
    expect(kid, isNot(contains('body')));
    expect(kid, isNot(contains('fasting')));
    expect(kid, contains('kids-games'));
    expect(kid, contains('help'));
  });

  test('no camera, no numbers and no watch hide those items', () {
    final ids = exploreFor(_p(40, noNumbers: true), noCamera: true, watchAllowed: false).map((i) => i.id);
    expect(ids, isNot(contains('camera')));
    expect(ids, isNot(contains('kids-games')));
    expect(ids, isNot(contains('body')));
    expect(ids, isNot(contains('watch')));
  });

  test('search finds by plain words, title matches first', () {
    final all = exploreFor(_p(40), noCamera: false, watchAllowed: true);
    expect(searchExplore(all, 'knee').first.id, 'physio');
    expect(searchExplore(all, 'doctor').map((i) => i.id), contains('reports'));
    expect(searchExplore(all, 'Walk').first.id, 'cardio');
    expect(searchExplore(all, 'zzzz'), isEmpty);
  });

  test('look follows age unless chosen', () {
    expect(_p(9).effectiveLook, AppLook.kids);
    expect(_p(40).effectiveLook, AppLook.standard);
    expect(_p(70).effectiveLook, AppLook.easyRead);
    expect(_p(70).copyWith(look: AppLook.standard).effectiveLook, AppLook.standard);
    final back = Profile.fromJson(_p(70).copyWith(look: AppLook.kids).toJson());
    expect(back.look, AppLook.kids);
  });
}
