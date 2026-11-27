import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:work_hours_tracker/features/backup/backup_encryption.dart';

void main() {
  test(
    'password-protected backup hides the payload and detects an incorrect password',
    () async {
      final clear = Uint8List.fromList(utf8.encode('example work data'));
      final bytes = await encryptBackup(clear, 'Example passphrase');
      expect(isEncryptedBackup(bytes), isTrue);
      expect(utf8.decode(bytes), isNot(contains('example work data')));
      expect(await decryptBackup(bytes, 'Example passphrase'), clear);
      await expectLater(
        decryptBackup(bytes, 'Wrong password'),
        throwsStateError,
      );
    },
  );
}
