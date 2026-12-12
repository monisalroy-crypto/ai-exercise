import 'package:ai_exercise/core/storage.dart';
import 'package:ai_exercise/core/update_check.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads build numbers from release tags', () {
    expect(buildFromTag('build-71'), 71);
    expect(buildFromTag('v1'), isNull);
  });

  test('finds a newer release, or says this is the latest', () async {
    updateFetch = (m, u, {headers = const {}, body}) async => (200, '{"tag_name":"build-75"}');
    expect(await newerBuildThan('70'), 75);
    expect(await newerBuildThan('75'), 0);
    expect(await newerBuildThan('dev'), 75);
    updateFetch = (m, u, {headers = const {}, body}) async => (500, '');
    expect(await newerBuildThan('70'), isNull);
  });

  test('a backup from a newer app version is refused without changing anything', () async {
    final s = await Storage.memory();
    await s.write('keep', 1);
    expect(() => s.importAll({dataVersionKey: dataVersion + 1, 'x': 2}), throwsA(isA<StorageProblem>()));
    expect(s.read<int>('keep'), 1);
  });
}
