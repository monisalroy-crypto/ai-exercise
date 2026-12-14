import 'dart:io';
import 'dart:typed_data';

import 'package:ai_exercise/core/auto_backup.dart';
import 'package:ai_exercise/core/backup.dart';
import 'package:ai_exercise/core/storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';

class FakeFolder extends BackupFolder {
  FakeFolder({this.reachable = true});
  final bool reachable;
  final files = <String, Uint8List>{};
  @override
  Future<bool> has(String tree) async => reachable;
  @override
  Future<List<String>> list(String tree) async => files.keys.toList();
  @override
  Future<bool> write(String tree, String name, Uint8List bytes) async {
    files[name] = bytes;
    return true;
  }

  @override
  Future<bool> delete(String tree, String name) async => files.remove(name) != null;
  @override
  Future<void> forget(String tree) async {}
}

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync().path));
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  test('due after 7 days', () {
    final now = DateTime(2026, 12, 14);
    expect(autoBackupDue(null, now), isTrue);
    expect(autoBackupDue(now.subtract(const Duration(days: 6)), now), isFalse);
    expect(autoBackupDue(now.subtract(const Duration(days: 7)), now), isTrue);
  });

  test('keeps the newest 4 automatic backups and never touches hand-made ones', () {
    final names = [
      for (var d = 1; d <= 6; d++) autoBackupName(DateTime(2026, 11, d)),
      'ai-exercise-backup-2026-11-02.aiebackup',
    ];
    final gone = autoBackupsToDelete(names);
    expect(gone, [autoBackupName(DateTime(2026, 11, 1)), autoBackupName(DateTime(2026, 11, 2))]);
  });

  test('runs once a week into the folder, readable with the password', () async {
    final storage = await Storage.memory();
    await storage.write('profiles', ['x']);
    final folder = FakeFolder();
    final auto = AutoBackup(storage, folder: folder, backup: Backup(iterations: 1000, minIterations: 1000));
    await auto.turnOn('content://tree', 'pass word 1');
    final t = DateTime(2026, 12, 1, 9);
    expect(await auto.runIfDue(now: t), isTrue);
    expect(await auto.runIfDue(now: t.add(const Duration(days: 3))), isFalse);
    for (var w = 1; w <= 5; w++) {
      expect(await auto.runIfDue(now: t.add(Duration(days: 7 * w))), isTrue);
    }
    expect(folder.files.length, autoBackupKeep);
    final data = await Backup(iterations: 1000, minIterations: 1000).open(
      folder.files.values.last,
      'pass word 1',
      photoDir: Directory.systemTemp.createTempSync().path,
      storage: storage,
    );
    expect(data['profiles'], ['x']);
    expect(auto.problem, isNull);
  });

  test('says so when the folder can no longer be reached', () async {
    final storage = await Storage.memory();
    final auto = AutoBackup(storage, folder: FakeFolder(reachable: false));
    await auto.turnOn('content://tree', 'pw');
    expect(await auto.runIfDue(), isFalse);
    expect(auto.problem, contains('Pick it again'));
    await auto.turnOff();
    expect(auto.on, isFalse);
    expect(auto.problem, isNull);
  });
}
