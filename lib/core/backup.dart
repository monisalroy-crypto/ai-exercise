import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'storage.dart';

/// Encrypted backup file: everything the app stores, plus kept body-scan
/// photos, locked with a password the person chooses. The file can be kept
/// anywhere (Drive, Downloads, a computer) because it can't be read without
/// the password. Nothing is uploaded by the app itself.
class Backup {
  Backup({this.iterations = 210000, this.minIterations = 100000});

  /// PBKDF2-HMAC-SHA256 rounds (OWASP's 2023 suggestion is 600,000 for
  /// SHA-256; this is lower so older phones finish in a few seconds).
  final int iterations;

  /// Range of password-check settings a backup file may ask for. Backups made by the app use 210,000.
  final int minIterations;
  static const maxIterations = 2000000;

  static const _format = 'ai-exercise-backup';
  final _cipher = AesGcm.with256bits();

  Future<SecretKey> _key(String password, List<int> salt) => Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: iterations,
    bits: 256,
  ).deriveKeyFromPassword(password: password, nonce: salt);

  /// Builds the encrypted backup bytes.
  Future<Uint8List> create(Storage storage, String password) async {
    final data = storage.exportAll();
    final paths = <String>{};
    void collect(Object? v) {
      if (v is String && _isPhoto(v) && File(v).existsSync()) {
        paths.add(v);
      } else if (v is Map) {
        v.values.forEach(collect);
      } else if (v is List) {
        v.forEach(collect);
      }
    }

    data.values.forEach(collect);
    // Photos go into the backup decrypted, because the phone key won't exist
    // on a new phone; the whole backup is encrypted with the password instead.
    final photos = <String, String>{};
    for (final p in paths) {
      final bytes = await storage.loadPhoto(p);
      if (bytes != null) photos[p] = base64Encode(bytes);
    }
    final plain = utf8.encode(jsonEncode({'data': data, 'photos': photos}));
    final salt = SecretKeyData.random(length: 16).bytes;
    final box = await _cipher.encrypt(plain, secretKey: await _key(password, salt));
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': _format,
          'version': 1,
          'created': DateTime.now().toIso8601String(),
          'iterations': iterations,
          'salt': base64Encode(salt),
          'nonce': base64Encode(box.nonce),
          'mac': base64Encode(box.mac.bytes),
          'data': base64Encode(box.cipherText),
        }),
      ),
    );
  }

  /// Decrypts a backup. Throws [BackupError] for a wrong password or a file
  /// that isn't a backup. Photos are written into [photoDir] and paths updated.
  static bool _isPhoto(String v) =>
      v.endsWith('.enc') || v.endsWith('.jpg') || v.endsWith('.jpeg') || v.endsWith('.png');

  Future<Map<String, dynamic>> open(
    Uint8List bytes,
    String password, {
    required String photoDir,
    required Storage storage,
  }) async {
    final Map<String, dynamic> outer;
    try {
      outer = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } catch (_) {
      throw const BackupError('This file isn\'t an AI Exercise backup.');
    }
    if (outer['format'] != _format) throw const BackupError('This file isn\'t an AI Exercise backup.');
    // The file says how slow its password check is. A damaged or tampered file could ask for a weak setting or
    // one so slow the app freezes, so only sensible values are accepted.
    final iterations = outer['iterations'];
    if (iterations is! int || iterations < minIterations || iterations > maxIterations) {
      throw const BackupError('This backup file is damaged.');
    }
    final List<int> plain;
    try {
      final key = await Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      ).deriveKeyFromPassword(password: password, nonce: base64Decode(outer['salt'] as String));
      plain = await _cipher.decrypt(
        SecretBox(
          base64Decode(outer['data'] as String),
          nonce: base64Decode(outer['nonce'] as String),
          mac: Mac(base64Decode(outer['mac'] as String)),
        ),
        secretKey: key,
      );
    } on SecretBoxAuthenticationError {
      throw const BackupError('Wrong password, or the file is damaged.');
    }
    final inner = jsonDecode(utf8.decode(plain)) as Map<String, dynamic>;
    var text = jsonEncode(inner['data']);
    final photos = (inner['photos'] as Map<String, dynamic>? ?? const {});
    Directory(photoDir).createSync(recursive: true);
    var i = 0;
    for (final MapEntry(key: oldPath, value: b64) in photos.entries) {
      final base = oldPath.split('/').last.replaceAll(RegExp(r'\.(enc|jpe?g|png)$'), '');
      final newPath = await storage.savePhotoBytes(base64Decode(b64 as String), '$photoDir/${i++}_$base');
      text = text.replaceAll(jsonEncode(oldPath), jsonEncode(newPath));
    }
    return jsonDecode(text) as Map<String, dynamic>;
  }
}

class BackupError implements Exception {
  const BackupError(this.message);
  final String message;
  @override
  String toString() => message;
}
