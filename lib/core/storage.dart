import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

/// Encrypted on-device storage. The AES key lives in Android's secure keystore
/// (via flutter_secure_storage); the data itself is in an encrypted Hive box.
/// Nothing is sent off the phone.
class Storage {
  Storage._(this._box, {this.warning});

  final Box<dynamic> _box;

  /// Set when storage had to fall back or reset.
  final String? warning;

  static const _keyName = 'ai_exercise_db_key';
  static const _boxName = 'ai_exercise';

  static Future<Storage> open() async {
    await Hive.initFlutter();

    List<int>? key;
    String? warning;
    try {
      key = await _loadOrCreateKey();
    } catch (e) {
      debugPrint('Secure key unavailable: $e');
      warning = 'Secure key storage is not available on this phone, so data is stored without extra encryption.';
    }

    try {
      final box = await Hive.openBox<dynamic>(
        _boxName,
        encryptionCipher: key == null ? null : HiveAesCipher(key),
      );
      return Storage._(box, warning: warning);
    } catch (e) {
      // The saved data can't be read with this key (for example after a
      // restore). Start fresh rather than crash.
      debugPrint('Could not open data, resetting: $e');
      await Hive.deleteBoxFromDisk(_boxName);
      final box = await Hive.openBox<dynamic>(
        _boxName,
        encryptionCipher: key == null ? null : HiveAesCipher(key),
      );
      return Storage._(box, warning: 'Saved data could not be read, so the app started fresh.');
    }
  }

  static Future<List<int>> _loadOrCreateKey() async {
    const secure = FlutterSecureStorage();
    String? encoded;
    try {
      encoded = await secure.read(key: _keyName);
    } catch (_) {
      // A broken entry: clear it and make a new key.
      await secure.delete(key: _keyName);
    }
    if (encoded == null) {
      encoded = base64UrlEncode(Hive.generateSecureKey());
      await secure.write(key: _keyName, value: encoded);
    }
    return base64Url.decode(encoded);
  }

  /// In-memory storage for tests.
  static Future<Storage> memory() async {
    final box = await Hive.openBox<dynamic>(
      'test_${DateTime.now().microsecondsSinceEpoch}',
      bytes: Uint8List(0),
    );
    return Storage._(box);
  }

  T? read<T>(String key) => _box.get(key) as T?;
  Future<void> write(String key, Object? value) => _box.put(key, value);
  Future<void> delete(String key) => _box.delete(key);
  Future<void> clear() => _box.clear();
}
