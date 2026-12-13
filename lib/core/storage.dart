import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:path_provider/path_provider.dart';

/// Encrypted on-device storage. The AES key lives in Android's secure keystore
/// (via flutter_secure_storage); the data itself is in an encrypted Hive box.
/// Nothing is sent off the phone.
class Storage {
  Storage._(this._box, this._key, {this.warning});

  final Box<dynamic> _box;
  final List<int> _key;
  final _gcm = AesGcm.with256bits();

  /// Set when storage had to fall back or reset.
  final String? warning;

  static const _keyName = 'ai_exercise_db_key';
  static const _boxName = 'ai_exercise';

  /// Opens the encrypted store. Never falls back to unencrypted storage and
  /// never deletes data on its own: problems throw a [StorageProblem] so the
  /// app can explain and let the person choose.
  static Future<Storage> open() async {
    await Hive.initFlutter();
    final List<int> key;
    try {
      key = await _loadOrCreateKey();
    } catch (e) {
      debugPrint('Secure key unavailable: $e');
      throw const StorageProblem(StorageProblemKind.keyUnavailable);
    }
    try {
      final box = await Hive.openBox<dynamic>(_boxName, encryptionCipher: HiveAesCipher(key));
      final v = box.get(dataVersionKey);
      if (v is int && v > dataVersion) {
        await box.close();
        throw const StorageProblem(StorageProblemKind.newerData);
      }
      if (v != dataVersion) await box.put(dataVersionKey, dataVersion);
      return Storage._(box, key);
    } on StorageProblem {
      rethrow;
    } catch (e) {
      debugPrint('Could not open data: $e');
      throw const StorageProblem(StorageProblemKind.unreadable);
    }
  }

  /// Only after the person agrees: moves the unreadable data file aside
  /// (it is kept, not deleted) and starts with an empty store.
  static Future<Storage> startFreshKeepingOldCopy() async {
    final key = await _loadOrCreateKey();
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$_boxName.hive');
    if (file.existsSync()) {
      await file.rename('${dir.path}/$_boxName.unreadable-${DateTime.now().millisecondsSinceEpoch}.bak');
    }
    final lock = File('${dir.path}/$_boxName.lock');
    if (lock.existsSync()) await lock.delete();
    final box = await Hive.openBox<dynamic>(_boxName, encryptionCipher: HiveAesCipher(key));
    return Storage._(box, key, warning: 'Started fresh. The old data file was kept on the phone.');
  }

  static Future<List<int>> _loadOrCreateKey() async {
    const secure = FlutterSecureStorage();
    String? encoded;
    // A read error is passed up rather than replacing the key, because a new
    // key would make the existing data unreadable.
    encoded = await secure.read(key: _keyName);
    if (encoded == null) {
      encoded = base64UrlEncode(Hive.generateSecureKey());
      await secure.write(key: _keyName, value: encoded);
    }
    return base64Url.decode(encoded);
  }

  /// In-memory storage for tests.
  static Future<Storage> memory() async {
    final box = await Hive.openBox<dynamic>('test_${DateTime.now().microsecondsSinceEpoch}', bytes: Uint8List(0));
    return Storage._(box, Hive.generateSecureKey());
  }

  /// Saves photo bytes encrypted with the same phone-held key as the data.
  /// Returns the stored path (ending in .enc).
  Future<String> savePhotoBytes(List<int> bytes, String pathWithoutExt) async {
    final box = await _gcm.encrypt(bytes, secretKey: SecretKey(_key));
    final path = '$pathWithoutExt.enc';
    await File(path).writeAsBytes(box.concatenation());
    return path;
  }

  /// Reads a kept photo: decrypts .enc files; older plain photos are read as is.
  Future<Uint8List?> loadPhoto(String path) async {
    final f = File(path);
    if (!f.existsSync()) return null;
    final raw = await f.readAsBytes();
    if (!path.endsWith('.enc')) return raw;
    try {
      final box = SecretBox.fromConcatenation(raw, nonceLength: 12, macLength: 16);
      return Uint8List.fromList(await _gcm.decrypt(box, secretKey: SecretKey(_key)));
    } catch (_) {
      return null;
    }
  }

  /// Encrypts photos that versions before photo encryption saved as plain files, and points the saved data at
  /// the encrypted copies. A plain file is deleted only after its encrypted copy is written and the data updated.
  /// Returns how many photos were moved. A photo that can't be moved is left as it was and tried next time.
  Future<int> encryptOldPhotos() async {
    final plain = RegExp(r'\.(jpe?g|png)$', caseSensitive: false);
    var count = 0;
    for (final key in _box.keys.toList()) {
      final value = _box.get(key);
      final found = <String>{};
      void collect(Object? v) {
        if (v is String && plain.hasMatch(v) && File(v).existsSync()) {
          found.add(v);
        } else if (v is Map) {
          v.values.forEach(collect);
        } else if (v is List) {
          v.forEach(collect);
        }
      }

      collect(value);
      if (found.isEmpty) continue;
      final moved = <String, String>{};
      for (final old in found) {
        try {
          moved[old] = await savePhotoBytes(await File(old).readAsBytes(), old.replaceAll(plain, ''));
        } catch (_) {}
      }
      if (moved.isEmpty) continue;
      Object? swap(Object? v) => switch (v) {
        String() => moved[v] ?? v,
        Map() => {for (final e in v.entries) e.key: swap(e.value)},
        List() => [for (final x in v) swap(x)],
        _ => v,
      };
      await _box.put(key, swap(value));
      await _box.flush();
      for (final old in moved.keys) {
        try {
          await File(old).delete();
        } catch (_) {}
      }
      count += moved.length;
    }
    return count;
  }

  /// Every saved value, for an encrypted backup.
  Map<String, dynamic> exportAll() => {for (final k in _box.keys) k.toString(): _box.get(k)};

  /// Replaces everything with a restored backup. Refuses (changing nothing) a backup made by a newer
  /// version of the app, whose data this version may not understand, or one with no data in it.
  ///
  /// The backup is written first and only then are left-over keys removed, so if the phone dies part-way the
  /// worst case is some extra old entries next to the restored ones: nothing is ever wiped before the new
  /// data is safely written.
  Future<void> importAll(Map<String, dynamic> data) async {
    final v = data[dataVersionKey];
    if (v is int && v > dataVersion) throw const StorageProblem(StorageProblemKind.newerData);
    if (data.isEmpty) throw const StorageProblem(StorageProblemKind.emptyBackup);
    await _box.putAll(data);
    await _box.flush();
    final stale = _box.keys.where((k) => !data.containsKey(k.toString())).toList();
    await _box.deleteAll(stale);
  }

  Iterable<String> get keys => _box.keys.map((k) => k.toString());

  T? read<T>(String key) => _box.get(key) as T?;
  Future<void> write(String key, Object? value) => _box.put(key, value);
  Future<void> delete(String key) => _box.delete(key);
  Future<void> clear() => _box.clear();
}

/// Version of the saved data's layout. Raise it whenever a change means older app versions could
/// misread the data; older versions then refuse to open it instead of damaging it.
const dataVersion = 1;
const dataVersionKey = '_dataVersion';

enum StorageProblemKind { keyUnavailable, unreadable, newerData, emptyBackup }

class StorageProblem implements Exception {
  const StorageProblem(this.kind);
  final StorageProblemKind kind;

  String get message => switch (kind) {
    StorageProblemKind.keyUnavailable =>
      'The phone\'s secure key store isn\'t responding, so your data can\'t be unlocked safely. '
          'Nothing has been changed. Restart the phone and try again.',
    StorageProblemKind.unreadable =>
      'Your saved data couldn\'t be opened. Nothing has been deleted. You can try again, or start fresh: '
          'the old data file is kept on the phone, not deleted.',
    StorageProblemKind.emptyBackup => 'This backup has no data in it. Nothing has been changed.',
    StorageProblemKind.newerData =>
      'This data was saved by a newer version of AI Exercise. Nothing has been changed. '
          'Install the latest version to open it.',
  };
}
