import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:coffre_ui/services/encryption_service.dart';

void main() {
  late EncryptionService encryptionService;

  setUp(() {
    encryptionService = EncryptionService();
  });

  test('Encryption and Decryption should return original data', () async {
    final originalData = Uint8List.fromList(
      'Données secrètes à protéger'.codeUnits,
    );
    final dek = await encryptionService.generateDEK();

    // Encrypt
    final encryptedResult = await encryptionService.encryptData(
      originalData,
      dek,
    );

    expect(encryptedResult['cipherText'], isNot(equals(originalData)));
    expect(encryptedResult['nonce'], isNotNull);
    expect(encryptedResult['mac'], isNotNull);

    // Decrypt
    final decryptedData = await encryptionService.decryptData(
      encryptedResult['cipherText'],
      dek,
      encryptedResult['nonce'],
      encryptedResult['mac'],
    );

    expect(decryptedData, equals(originalData));
  });

  test('Signature should be consistent for same data', () {
    final data = Uint8List.fromList('Hello World'.codeUnits);
    final sig1 = encryptionService.generateSignature(data);
    final sig2 = encryptionService.generateSignature(data);

    expect(sig1, equals(sig2));
    expect(sig1, isNotEmpty);
  });
}
