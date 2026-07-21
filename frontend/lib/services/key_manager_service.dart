import 'dart:math';
import 'dart:typed_data';
import 'dart:convert';
import 'package:cryptography/cryptography.dart' as crypto_lib;
import 'api_service.dart';

class KeyManagerService {
  final ApiService _apiService = ApiService();

  crypto_lib.KeyPair? _encryptionKeyPair;
  crypto_lib.KeyPair? _signingKeyPair;
  crypto_lib.SecretKey? _masterKey;

  crypto_lib.KeyPair? get encryptionKeyPair => _encryptionKeyPair;
  crypto_lib.KeyPair? get signingKeyPair => _signingKeyPair;
  crypto_lib.SecretKey? get masterKey => _masterKey;

  Future<void> initializeKeys(String password) async {
    try {
      // 1. Get user profile and encrypted keys from backend
      final userData = await _apiService.getMe();

      // 2. Verifier si les cles sont finalisees
      final keysFinalized = userData['keysFinalized'] as bool? ?? false;
      if (!keysFinalized) {
        throw Exception(
          'Votre compte n\'est pas encore finalise. '
          'Veuillez d\'abord configurer vos cles de chiffrement en cliquant sur '
          '"Generer mes cles de securite" lors de la premiere connexion.',
        );
      }

      final salt = base64Decode(userData['saltUserBase64']);
      final iterations = userData['iterations'] as int? ?? 100000;
      final encryptedKEKPassword = base64Decode(
        userData['encryptedKEKPasswordBase64'],
      );
      final encryptedPrivateKey = base64Decode(
        userData['encryptedPrivateKeyBase64'],
      );
      final encryptedPrivateEncryptionKey = base64Decode(
        userData['encryptedPrivateEncryptionKeyBase64'],
      );

      // 2. Derive KEK from password
      final pbkdf2 = crypto_lib.Pbkdf2(
        macAlgorithm: crypto_lib.Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      );
      final kek = await pbkdf2.deriveKeyFromPassword(
        password: password.trim(),
        nonce: salt,
      );

      final aes = crypto_lib.AesGcm.with256bits();

      // 3. Decrypt Master Key
      Uint8List masterKeyBytes;
      try {
        // Structure: [nonce(12) | cipherText(...) | mac(16)]
        final nonceKek = encryptedKEKPassword.sublist(0, 12);
        final cipherTextKek = encryptedKEKPassword.sublist(
          12,
          encryptedKEKPassword.length - 16,
        );
        final macKek = encryptedKEKPassword.sublist(
          encryptedKEKPassword.length - 16,
        );

        masterKeyBytes = Uint8List.fromList(
          await aes.decrypt(
            crypto_lib.SecretBox(
              cipherTextKek,
              nonce: nonceKek,
              mac: crypto_lib.Mac(macKek),
            ),
            secretKey: kek,
          ),
        );
      } catch (e) {
        if (e.toString().contains('MAC')) {
          throw Exception(
            'Mot de passe maitre incorrect. '
            'Utilisez votre cle de secours pour definir un nouveau mot de passe maitre si vous ne vous en souvenez plus.',
          );
        }
        rethrow;
      }
      _masterKey = crypto_lib.SecretKey(masterKeyBytes);

      // 4. Decrypt Signing Private Key
      final nonceSign = encryptedPrivateKey.sublist(0, 12);
      final cipherTextSign = encryptedPrivateKey.sublist(
        12,
        encryptedPrivateKey.length - 16,
      );
      final macSign = encryptedPrivateKey.sublist(
        encryptedPrivateKey.length - 16,
      );

      final signingPrivateKeyBytes = await aes.decrypt(
        crypto_lib.SecretBox(
          cipherTextSign,
          nonce: nonceSign,
          mac: crypto_lib.Mac(macSign),
        ),
        secretKey: _masterKey!,
      );

      final ed25519 = crypto_lib.Ed25519();
      _signingKeyPair = await ed25519.newKeyPairFromSeed(
        signingPrivateKeyBytes,
      );

      // 5. Decrypt Encryption Private Key
      final nonceEnc = encryptedPrivateEncryptionKey.sublist(0, 12);
      final cipherTextEnc = encryptedPrivateEncryptionKey.sublist(
        12,
        encryptedPrivateEncryptionKey.length - 16,
      );
      final macEnc = encryptedPrivateEncryptionKey.sublist(
        encryptedPrivateEncryptionKey.length - 16,
      );

      final encryptionPrivateKeyBytes = await aes.decrypt(
        crypto_lib.SecretBox(
          cipherTextEnc,
          nonce: nonceEnc,
          mac: crypto_lib.Mac(macEnc),
        ),
        secretKey: _masterKey!,
      );

      final x25519 = crypto_lib.X25519();
      _encryptionKeyPair = await x25519.newKeyPairFromSeed(
        encryptionPrivateKeyBytes,
      );

      // Store in memory for the session
    } catch (e) {
      throw Exception('Erreur lors de l\'initialisation des clés : $e');
    }
  }

  Future<String> setupNewKeys(String password) async {
    try {
      // 1. Generate User Salt
      final rng = Random.secure();
      final salt = Uint8List.fromList(
        List.generate(32, (_) => rng.nextInt(256)),
      );

      // 2. Derive KEK (Key Encryption Key) from password
      const int iterations = 100000;
      final pbkdf2 = crypto_lib.Pbkdf2(
        macAlgorithm: crypto_lib.Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      );
      final kek = await pbkdf2.deriveKeyFromPassword(
        password: password.trim(),
        nonce: salt,
      );

      // 3. Generate Master Key (AES-256)
      final aes = crypto_lib.AesGcm.with256bits();
      final masterKey = await aes.newSecretKey();
      final masterKeyBytes = await masterKey.extractBytes();

      // 4. Encrypt Master Key with KEK (Password)
      final nonceKek = aes.newNonce();
      final encryptedMasterKeyBox = await aes.encrypt(
        masterKeyBytes,
        secretKey: kek,
        nonce: nonceKek,
      );
      final encryptedKEKPassword = Uint8List.fromList([
        ...nonceKek,
        ...encryptedMasterKeyBox.cipherText,
        ...encryptedMasterKeyBox.mac.bytes,
      ]);

      final recoveryKeyBytes = Uint8List.fromList(
        List.generate(32, (_) => rng.nextInt(256)),
      );
      final recoveryKeyB64 = base64UrlEncode(
        recoveryKeyBytes,
      ).replaceAll('=', '');

      final pbkdf2Recovery = crypto_lib.Pbkdf2(
        macAlgorithm: crypto_lib.Hmac.sha256(),
        iterations: 100000,  // CORRIGE: 1000 -> 100000 pour securite renforcee
        bits: 256,
      );
      final kekRecovery = await pbkdf2Recovery.deriveKeyFromPassword(
        password: recoveryKeyB64,
        nonce: salt,
      );

      final nonceRecovery = aes.newNonce();
      final encryptedMasterKeyRecoveryBox = await aes.encrypt(
        masterKeyBytes,
        secretKey: kekRecovery,
        nonce: nonceRecovery,
      );
      final encryptedKEKRecovery = Uint8List.fromList([
        ...nonceRecovery,
        ...encryptedMasterKeyRecoveryBox.cipherText,
        ...encryptedMasterKeyRecoveryBox.mac.bytes,
      ]);

      // 5. Generate Signing Keypair (Ed25519)
      final ed25519 = crypto_lib.Ed25519();
      final signingKeyPair = await ed25519.newKeyPair();
      final signingPublicKey = await signingKeyPair.extractPublicKey();
      final signingPrivateKeySeed = await signingKeyPair
          .extractPrivateKeyBytes();

      // 6. Encrypt Signing Private Key with Master Key
      final nonceMasterSign = aes.newNonce();
      final encryptedSigningKeyBox = await aes.encrypt(
        signingPrivateKeySeed,
        secretKey: masterKey,
        nonce: nonceMasterSign,
      );
      final encryptedSigningKey = Uint8List.fromList([
        ...nonceMasterSign,
        ...encryptedSigningKeyBox.cipherText,
        ...encryptedSigningKeyBox.mac.bytes,
      ]);

      // 7. Generate Encryption Keypair (X25519)
      final x25519 = crypto_lib.X25519();
      final encryptionKeyPair = await x25519.newKeyPair();
      final encryptionPublicKey = await encryptionKeyPair.extractPublicKey();
      final encryptionPrivateKeySeed = await encryptionKeyPair
          .extractPrivateKeyBytes();

      // 8. Encrypt Encryption Private Key with Master Key
      final nonceMasterEnc = aes.newNonce();
      final encryptedEncryptionKeyBox = await aes.encrypt(
        encryptionPrivateKeySeed,
        secretKey: masterKey,
        nonce: nonceMasterEnc,
      );
      final encryptedEncryptionKey = Uint8List.fromList([
        ...nonceMasterEnc,
        ...encryptedEncryptionKeyBox.cipherText,
        ...encryptedEncryptionKeyBox.mac.bytes,
      ]);

      // 9. Prepare Finalization Request
      final request = {
        'saltUserBase64': base64Encode(salt),
        'encryptedKEKPasswordBase64': base64Encode(encryptedKEKPassword),
        'encryptedKEKRecoveryBase64': base64Encode(encryptedKEKRecovery),
        'encryptedPrivateKeyBase64': base64Encode(encryptedSigningKey),
        'publicKeyBase64': base64Encode(signingPublicKey.bytes),
        'encryptedPrivateEncryptionKeyBase64': base64Encode(
          encryptedEncryptionKey,
        ),
        'publicEncryptionKeyBase64': base64Encode(encryptionPublicKey.bytes),
      };

      // 10. Call Backend to finalize
      await _apiService.finalizeAccount(request);

      // 11. Initialize local state
      _masterKey = masterKey;
      _signingKeyPair = signingKeyPair;
      _encryptionKeyPair = encryptionKeyPair;
      return recoveryKeyB64;
    } catch (e) {
      throw Exception('Erreur lors de la configuration des clés : $e');
    }
  }

  Future<void> rewrapMasterPasswordWithRecovery({
    required String recoveryKey,
    required String newPassword,
  }) async {
    try {
      final userData = await _apiService.getMe();

      final salt = base64Decode(userData['saltUserBase64']);
      final iterations = userData['iterations'] as int? ?? 100000;
      final encryptedKEKRecovery = base64Decode(
        userData['encryptedKEKRecoveryBase64'],
      );

      final encryptedPrivateKeyBase64 = userData['encryptedPrivateKeyBase64']
          ?.toString();
      final publicKeyBase64 = userData['publicKeyBase64']?.toString();
      final encryptedPrivateEncryptionKeyBase64 =
          userData['encryptedPrivateEncryptionKeyBase64']?.toString();
      final publicEncryptionKeyBase64 = userData['publicEncryptionKeyBase64']
          ?.toString();

      if (encryptedPrivateKeyBase64 == null ||
          publicKeyBase64 == null ||
          encryptedPrivateEncryptionKeyBase64 == null ||
          publicEncryptionKeyBase64 == null) {
        throw Exception('Profil incomplet: cles manquantes');
      }

      final aes = crypto_lib.AesGcm.with256bits();

      final pbkdf2Recovery = crypto_lib.Pbkdf2(
        macAlgorithm: crypto_lib.Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      );
      final kekRecovery = await pbkdf2Recovery.deriveKeyFromPassword(
        password: recoveryKey.trim(),
        nonce: salt,
      );

      final masterKeyBytes = await _decryptAesGcmBox(
        encryptedKEKRecovery,
        aes: aes,
        secretKey: kekRecovery,
      );

      final pbkdf2 = crypto_lib.Pbkdf2(
        macAlgorithm: crypto_lib.Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      );
      final kekNew = await pbkdf2.deriveKeyFromPassword(
        password: newPassword.trim(),
        nonce: salt,
      );

      final nonce = aes.newNonce();
      final encryptedMasterKeyBox = await aes.encrypt(
        masterKeyBytes,
        secretKey: kekNew,
        nonce: nonce,
      );
      final encryptedKEKPassword = Uint8List.fromList([
        ...nonce,
        ...encryptedMasterKeyBox.cipherText,
        ...encryptedMasterKeyBox.mac.bytes,
      ]);

      final request = {
        'saltUserBase64': base64Encode(salt),
        'encryptedKEKPasswordBase64': base64Encode(encryptedKEKPassword),
        'encryptedKEKRecoveryBase64': base64Encode(encryptedKEKRecovery),
        'encryptedPrivateKeyBase64': encryptedPrivateKeyBase64,
        'publicKeyBase64': publicKeyBase64,
        'encryptedPrivateEncryptionKeyBase64':
            encryptedPrivateEncryptionKeyBase64,
        'publicEncryptionKeyBase64': publicEncryptionKeyBase64,
      };

      await _apiService.finalizeAccount(request);
      await initializeKeys(newPassword);
    } catch (e) {
      throw Exception('Recuperation impossible: $e');
    }
  }

  Future<Uint8List> _decryptAesGcmBox(
    Uint8List box, {
    required crypto_lib.AesGcm aes,
    required crypto_lib.SecretKey secretKey,
  }) async {
    if (box.length < 12 + 16) {
      throw Exception('Donnees chiffrees invalides');
    }
    final nonce = box.sublist(0, 12);
    final mac = box.sublist(box.length - 16);
    final cipherText = box.sublist(12, box.length - 16);
    final clear = await aes.decrypt(
      crypto_lib.SecretBox(cipherText, nonce: nonce, mac: crypto_lib.Mac(mac)),
      secretKey: secretKey,
    );
    return Uint8List.fromList(clear);
  }

  void clearKeys() {
    _encryptionKeyPair = null;
    _signingKeyPair = null;
    _masterKey = null;
  }
}
