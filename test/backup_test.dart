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
    final b = Backup(iterations: 1000);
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
}
