import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../tracking/backup.dart';

const _format = 'englishbd.workhourstracker.encrypted';
final _cipher = AesGcm.with256bits();
final _kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 600000, bits: 256);
final _aad = utf8.encode('englishbd.workhourstracker.encrypted/v1');

Future<SecretKey> _key(String password, List<int> salt) =>
    _kdf.deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);

bool isEncryptedBackup(Uint8List bytes) {
  if (bytes.length > backupLimit) return false;
  try {
    final decoded = jsonDecode(utf8.decode(bytes));
    return decoded is Map<String, dynamic> && decoded['format'] == _format;
  } on FormatException {
    return false;
  }
}

Future<Uint8List> encryptBackup(Uint8List backup, String password) async {
  if (password.isEmpty) throw StateError('Enter a backup password.');
  final random = Random.secure();
  final salt = List.generate(16, (_) => random.nextInt(256));
  final box = await _cipher.encrypt(
    backup,
    secretKey: await _key(password, salt),
    aad: _aad,
  );
  final bytes = Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'format': _format,
        'version': 1,
        'salt': base64Encode(salt),
        'box': base64Encode(box.concatenation()),
      }),
    ),
  );
  if (bytes.length > backupLimit) {
    throw StateError('The encrypted backup exceeds the 8 MB import limit.');
  }
  return bytes;
}

Future<Uint8List> decryptBackup(Uint8List backup, String password) async {
  try {
    if (backup.length > backupLimit || password.isEmpty) {
      throw const FormatException();
    }
    final data = jsonDecode(utf8.decode(backup)) as Map<String, dynamic>;
    if (data['format'] != _format || data['version'] != 1) {
      throw const FormatException();
    }
    final salt = base64Decode(data['salt'] as String);
    if (salt.length != 16) throw const FormatException();
    final box = SecretBox.fromConcatenation(
      base64Decode(data['box'] as String),
      nonceLength: 12,
      macLength: 16,
    );
    return Uint8List.fromList(
      await _cipher.decrypt(
        box,
        secretKey: await _key(password, salt),
        aad: _aad,
      ),
    );
  } catch (_) {
    throw StateError(
      'The backup password is incorrect or the file is damaged.',
    );
  }
}
