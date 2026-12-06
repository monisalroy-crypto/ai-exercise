import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// Profile PINs keep family members out of each other's profiles on a shared
/// phone. Only a salted hash is stored. The data itself is protected by the
/// phone's encryption key, not by the PIN.
Future<String> hashPin(String pin, {List<int>? salt}) async {
  final s = salt ?? SecretKeyData.random(length: 16).bytes;
  final key = await Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 20000,
    bits: 256,
  ).deriveKeyFromPassword(password: pin, nonce: s);
  return '${base64Encode(s)}:${base64Encode(await key.extractBytes())}';
}

Future<bool> checkPin(String pin, String stored) async {
  final parts = stored.split(':');
  if (parts.length != 2) return false;
  return await hashPin(pin, salt: base64Decode(parts[0])) == stored;
}
