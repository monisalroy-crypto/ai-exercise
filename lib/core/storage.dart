import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

/// Encrypted on-device storage. The AES key lives in Android's secure keystore
/// (via flutter_secure_storage); the data itself is in an encrypted Hive box.
/// Nothing is sent off the phone.
class Storage {
  Storage._(this._box);

  final Box<dynamic> _box;

  static const _keyName = 'ai_exercise_db_key';

  static Future<Storage> open() async {
    await Hive.initFlutter();
    const secure = FlutterSecureStorage();
    var encoded = await secure.read(key: _keyName);
    if (encoded == null) {
      encoded = base64UrlEncode(Hive.generateSecureKey());
      await secure.write(key: _keyName, value: encoded);
    }
    final box = await Hive.openBox<dynamic>(
      'ai_exercise',
      encryptionCipher: HiveAesCipher(base64Url.decode(encoded)),
    );
    return Storage._(box);
  }

  /// In-memory storage for tests.
  static Future<Storage> memory() async {
    final box = await Hive.openBox<dynamic>('test_${DateTime.now().microsecondsSinceEpoch}',
        bytes: Uint8List(0));
    return Storage._(box);
  }

  T? read<T>(String key) => _box.get(key) as T?;
  Future<void> write(String key, Object? value) => _box.put(key, value);
  Future<void> delete(String key) => _box.delete(key);
  Future<void> clear() => _box.clear();
}
