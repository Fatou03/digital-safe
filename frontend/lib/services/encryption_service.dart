import 'dart:typed_data';
import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:crypto/crypto.dart';

class EncryptionService {
  final _algorithm = AesGcm.with256bits();

  // Generate a random DEK (Data Encryption Key)
  Future<SecretKey> generateDEK() async {
    return await _algorithm.newSecretKey();
  }

  // Encrypt data with DEK
  Future<Map<String, dynamic>> encryptData(
    Uint8List data,
    SecretKey dek,
  ) async {
    return encryptBytesWithKey(data, dek);
  }

  Future<Map<String, dynamic>> encryptBytesWithKey(
    Uint8List data,
    SecretKey secretKey,
  ) async {
    final nonce = _algorithm.newNonce();
    final secretBox = await _algorithm.encrypt(
      data,
      secretKey: secretKey,
      nonce: nonce,
    );

    return {
      'cipherText': secretBox.cipherText,
      'nonce': secretBox.nonce,
      'mac': secretBox.mac.bytes,
    };
  }

  // Decrypt data with DEK
  Future<Uint8List> decryptData(
    Uint8List cipherText,
    SecretKey dek,
    Uint8List nonce,
    Uint8List mac,
  ) async {
    final secretBox = SecretBox(cipherText, nonce: nonce, mac: Mac(mac));

    final clearText = await _algorithm.decrypt(secretBox, secretKey: dek);

    return Uint8List.fromList(clearText);
  }

  // Helper to convert SecretKey to bytes for storage (wrapped with KEK)
  Future<List<int>> exportKey(SecretKey key) async {
    return (await key.extractBytes());
  }

  // Generate a signature for the file (integrity check)
  String generateSignature(Uint8List data) {
    return base64Encode(sha256.convert(data).bytes);
  }

  // Wrap DEK with Public Encryption Key (X25519)
  Future<Map<String, dynamic>> wrapDEK(
    SecretKey dek,
    Uint8List publicKeyBytes,
  ) async {
    final x25519 = X25519();
    final publicKey = SimplePublicKey(publicKeyBytes, type: KeyPairType.x25519);
    
    // In X25519, we derive a shared secret. For simple wrapping, we can use AES to encrypt the DEK
    // with a key derived from the recipient's public key and an ephemeral sender key.
    
    final senderKeyPair = await x25519.newKeyPair();
    final sharedSecret = await x25519.sharedSecretKey(
      keyPair: senderKeyPair,
      remotePublicKey: publicKey,
    );
    
    final dekBytes = await dek.extractBytes();
    final aes = AesGcm.with256bits();
    final nonce = aes.newNonce();
    final encryptedDEK = await aes.encrypt(
      dekBytes,
      secretKey: sharedSecret,
      nonce: nonce,
    );

    final senderPublicKey = await senderKeyPair.extractPublicKey();

    return {
      'encryptedDEK': encryptedDEK.cipherText,
      'nonce': nonce,
      'mac': encryptedDEK.mac.bytes,
      'senderPublicKey': senderPublicKey.bytes,
    };
  }

  // Unwrap DEK with Private Encryption Key (X25519)
  Future<SecretKey> unwrapDEK({
    required Uint8List encryptedDEK,
    required Uint8List nonce,
    required Uint8List mac,
    required Uint8List senderPublicKeyBytes,
    required KeyPair myKeyPair,
  }) async {
    final x25519 = X25519();
    final senderPublicKey = SimplePublicKey(senderPublicKeyBytes, type: KeyPairType.x25519);
    
    final sharedSecret = await x25519.sharedSecretKey(
      keyPair: myKeyPair,
      remotePublicKey: senderPublicKey,
    );
    
    final aes = AesGcm.with256bits();
    final secretBox = SecretBox(encryptedDEK, nonce: nonce, mac: Mac(mac));
    
    final dekBytes = await aes.decrypt(
      secretBox,
      secretKey: sharedSecret,
    );
    
    return SecretKey(dekBytes);
  }
}
