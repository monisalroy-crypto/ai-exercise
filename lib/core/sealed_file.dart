import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// Optional password protection for files that leave the phone (coach progress files).
/// AES-256-GCM with a key made from the password (PBKDF2-HMAC-SHA256). Without the password the
/// file can't be read, even if it ends up in a chat or cloud backup.
const sealedFormat = 'ai-exercise-sealed';

const _iterations = 120000;

Future<SecretKey> _key(String password, List<int> salt) => Pbkdf2(
  macAlgorithm: Hmac.sha256(),
  iterations: _iterations,
  bits: 256,
).deriveKeyFromPassword(password: password, nonce: salt);

/// Locks [text] with [password]. The result is JSON text that says it is sealed.
Future<String> sealText(String text, String password) async {
  final algo = AesGcm.with256bits();
  final salt = SecretKeyData.random(length: 16).bytes;
  final box = await algo.encrypt(utf8.encode(text), secretKey: await _key(password, salt));
  return jsonEncode({
    'format': sealedFormat,
    'v': 1,
    'salt': base64Encode(salt),
    'nonce': base64Encode(box.nonce),
    'data': base64Encode(box.cipherText),
    'mac': base64Encode(box.mac.bytes),
  });
}

/// True if [text] is a sealed file.
bool isSealed(String text) {
  try {
    final j = jsonDecode(text.trim());
    return j is Map && j['format'] == sealedFormat;
  } catch (_) {
    return false;
  }
}

/// Opens a sealed file. Null if the password is wrong or the file was changed.
Future<String?> openSealed(String text, String password) async {
  try {
    final j = jsonDecode(text.trim()) as Map;
    final box = SecretBox(
      base64Decode(j['data'] as String),
      nonce: base64Decode(j['nonce'] as String),
      mac: Mac(base64Decode(j['mac'] as String)),
    );
    final clear = await AesGcm.with256bits().decrypt(
      box,
      secretKey: await _key(password, base64Decode(j['salt'] as String)),
    );
    return utf8.decode(clear);
  } catch (_) {
    return null;
  }
}

/// Finds a sealed file inside a longer text, such as a pasted message with a line of words before it.
/// Null if there isn't one.
String? findSealed(String text) {
  final i = text.indexOf('{');
  final j = text.lastIndexOf('}');
  if (i < 0 || j <= i) return null;
  final part = text.substring(i, j + 1);
  return isSealed(part) ? part : null;
}
