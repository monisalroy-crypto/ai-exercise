import 'dart:io';
import 'dart:typed_data';

import 'package:ai_exercise/core/backup.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));

  test('backup round-trips data and photos, and rejects a wrong password', () async {
    final tmp = Directory.systemTemp.createTempSync();
    final storage = await Storage.memory();
    final photoPath = await storage.savePhotoBytes([1, 2, 3, 4], '${tmp.path}/front');
    expect(File(photoPath).readAsBytesSync(), isNot([1, 2, 3, 4]));
    expect(await storage.loadPhoto(photoPath), [1, 2, 3, 4]);
    await storage.write('profiles', [
      {'id': 'a', 'name': 'Sam'},
    ]);
    await storage.write('scans:a', [
      {'date': '2026-12-01', 'frontPhoto': photoPath},
    ]);
    final b = Backup(iterations: 1000, minIterations: 1000);
    final bytes = await b.create(storage, 'correct horse');
    expect(String.fromCharCodes(bytes), isNot(contains('Sam')));

    final restoreDir = '${tmp.path}/restored';
    final fresh = await Storage.memory(); // a new phone has a different key
    final data = await b.open(bytes, 'correct horse', photoDir: restoreDir, storage: fresh);
    expect((data['profiles'] as List).first['name'], 'Sam');
    final newPath = ((data['scans:a'] as List).first as Map)['frontPhoto'] as String;
    expect(newPath, startsWith(restoreDir));
    expect(await fresh.loadPhoto(newPath), [1, 2, 3, 4]);

    await expectLater(b.open(bytes, 'wrong', photoDir: restoreDir, storage: fresh), throwsA(isA<BackupError>()));
    await expectLater(
      b.open(Uint8List.fromList([1, 2]), 'x', photoDir: restoreDir, storage: fresh),
      throwsA(isA<BackupError>()),
    );
  });

  test('a backup asking for an odd password-check setting is refused', () async {
    final storage = await Storage.memory();
    await storage.write('k', 1);
    final bytes = await Backup(iterations: 1000, minIterations: 1000).create(storage, 'pw');
    // The app's normal minimum refuses this weak file.
    await expectLater(
      Backup().open(bytes, 'pw', photoDir: Directory.systemTemp.createTempSync().path, storage: storage),
      throwsA(isA<BackupError>()),
    );
  });

  test('restore writes the backup before removing old entries, and refuses an empty one', () async {
    final storage = await Storage.memory();
    await storage.write('old', 1);
    await storage.write('kept', 1);
    await storage.importAll({'kept': 2, 'new': 3});
    expect(storage.read<int>('kept'), 2);
    expect(storage.read<int>('new'), 3);
    expect(storage.read<int>('old'), isNull);
    await expectLater(storage.importAll({}), throwsA(isA<StorageProblem>()));
    expect(storage.read<int>('kept'), 2);
  });

  test('old plain photos are encrypted and the saved paths updated', () async {
    final tmp = Directory.systemTemp.createTempSync();
    final storage = await Storage.memory();
    final plain = File('${tmp.path}/front.jpg')..writeAsBytesSync([9, 8, 7]);
    await storage.write('scans:a', [
      {'date': '2026-12-01', 'frontPhoto': plain.path, 'note': 'x.jpg is just text'},
    ]);
    expect(await storage.encryptOldPhotos(), 1);
    final saved = ((storage.read<List<dynamic>>('scans:a')!).first as Map)['frontPhoto'] as String;
    expect(saved, endsWith('.enc'));
    expect(plain.existsSync(), isFalse);
    expect(await storage.loadPhoto(saved), [9, 8, 7]);
    expect(await storage.encryptOldPhotos(), 0);
  });
}
