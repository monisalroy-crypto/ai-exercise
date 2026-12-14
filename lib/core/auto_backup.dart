import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'backup.dart';
import 'storage.dart';

/// Weekly automatic backup: the same encrypted file as "Make a backup", saved by itself into a folder the person
/// picked once, when the app is opened and the last one is 7 or more days old. The last [autoBackupKeep] are kept.
/// The password is kept in the phone's secure key store (Android Keystore), never in the app's data.
const autoBackupEveryDays = 7;
const autoBackupKeep = 4;
const autoBackupPrefix = 'ai-exercise-auto-';
const _folderKey = 'autoBackupFolder';
const _lastKey = 'lastAutoBackup';
const _problemKey = 'autoBackupProblem';
const _passwordKey = 'autoBackupPassword';

bool autoBackupDue(DateTime? last, DateTime now) => last == null || now.difference(last).inDays >= autoBackupEveryDays;

String autoBackupName(DateTime now) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '$autoBackupPrefix${now.year}-${two(now.month)}-${two(now.day)}-${two(now.hour)}${two(now.minute)}.aiebackup';
}

/// Older automatic backups to remove so only the newest [keep] stay. Files the person made by hand are never touched.
List<String> autoBackupsToDelete(List<String> names, {int keep = autoBackupKeep}) {
  final auto = [
    for (final n in names)
      if (n.startsWith(autoBackupPrefix) && n.endsWith('.aiebackup')) n,
  ]..sort(); // the date in the name sorts oldest first
  return auto.length <= keep ? const [] : auto.sublist(0, auto.length - keep);
}

/// The phone side: Android's folder picker and file writing (BackupFolderChannel.kt).
class BackupFolder {
  const BackupFolder();
  static const _ch = MethodChannel('ai_exercise/backup_folder');

  Future<String?> pick() => _ch.invokeMethod<String>('pick');
  Future<bool> has(String tree) async => await _ch.invokeMethod<bool>('has', {'tree': tree}) ?? false;
  Future<List<String>> list(String tree) async =>
      (await _ch.invokeListMethod<String>('list', {'tree': tree})) ?? const <String>[];
  Future<bool> write(String tree, String name, Uint8List bytes) async =>
      await _ch.invokeMethod<bool>('write', {'tree': tree, 'name': name, 'bytes': bytes}) ?? false;
  Future<bool> delete(String tree, String name) async =>
      await _ch.invokeMethod<bool>('delete', {'tree': tree, 'name': name}) ?? false;
  Future<void> forget(String tree) => _ch.invokeMethod<void>('forget', {'tree': tree});
}

/// Reads and writes the automatic backup settings, and runs it.
class AutoBackup {
  AutoBackup(this.storage, {this.folder = const BackupFolder(), FlutterSecureStorage? secure, Backup? backup})
    : _secure = secure ?? const FlutterSecureStorage(),
      _backup = backup ?? Backup();
  final Storage storage;
  final BackupFolder folder;
  final FlutterSecureStorage _secure;
  final Backup _backup;

  String? get folderUri => storage.read<String>(_folderKey);
  bool get on => folderUri != null;
  DateTime? get last => DateTime.tryParse(storage.read<String>(_lastKey) ?? '');

  /// A short reason the last automatic backup didn't work, or null.
  String? get problem => storage.read<String>(_problemKey);

  Future<void> turnOn(String tree, String password) async {
    await _secure.write(key: _passwordKey, value: password);
    await storage.write(_folderKey, tree);
    await storage.delete(_problemKey);
  }

  Future<void> turnOff() async {
    final tree = folderUri;
    if (tree != null) {
      try {
        await folder.forget(tree);
      } catch (_) {}
    }
    await _secure.delete(key: _passwordKey);
    await storage.delete(_folderKey);
    await storage.delete(_problemKey);
  }

  /// Makes a backup now if it's on and due (or [force]). Returns true when one was saved. Never throws.
  Future<bool> runIfDue({DateTime? now, bool force = false}) async {
    final t = now ?? DateTime.now();
    final tree = folderUri;
    if (tree == null || (!force && !autoBackupDue(last, t))) return false;
    try {
      final pw = await _secure.read(key: _passwordKey);
      if (pw == null || pw.isEmpty) {
        return await _fail('The backup password is missing. Turn automatic backup off and on.');
      }
      if (!await folder.has(tree)) return await _fail('The app can no longer reach the backup folder. Pick it again.');
      final bytes = await _backup.create(storage, pw);
      if (!await folder.write(tree, autoBackupName(t), bytes)) {
        return await _fail('Couldn\'t save into the backup folder.');
      }
      for (final old in autoBackupsToDelete(await folder.list(tree))) {
        await folder.delete(tree, old);
      }
      await storage.write(_lastKey, t.toIso8601String());
      await storage.write('lastBackup', t.toIso8601String());
      await storage.delete(_problemKey);
      return true;
    } catch (e) {
      return _fail('Automatic backup failed: $e');
    }
  }

  Future<bool> _fail(String why) async {
    await storage.write(_problemKey, why);
    return false;
  }
}
