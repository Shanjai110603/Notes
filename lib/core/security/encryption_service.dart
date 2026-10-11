import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/macs/hmac.dart';
import 'package:pointycastle/key_derivators/api.dart';
import 'package:pointycastle/key_derivators/pbkdf2.dart';

/// Cryptographic service providing authenticated AES encryption
/// and PBKDF2 key derivation.
class EncryptionService {
  static const int pbkdf2Iterations = 100000;
  static const int keyLengthBytes = 32; // 256 bits
  static const int saltLengthBytes = 16;
  static const int ivLengthBytes = 16;

  /// Generates a cryptographically random byte array.
  static Uint8List generateRandomBytes(int length) {
    final random = Random.secure();
    final bytes = Uint8List(length);
    for (int i = 0; i < length; i++) {
      bytes[i] = random.nextInt(256);
    }
    return bytes;
  }

  /// Generates a random Base64 salt.
  static String generateSalt() {
    return base64Encode(generateRandomBytes(saltLengthBytes));
  }

  /// Generates a random Base64 IV.
  static String generateIv() {
    return base64Encode(generateRandomBytes(ivLengthBytes));
  }

  /// Derives a 256-bit encryption key from a passphrase and salt using PBKDF2-HMAC-SHA256.
  static Uint8List deriveKey(String password, String saltBase64) {
    final salt = base64Decode(saltBase64);
    final pbkdf2 = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, pbkdf2Iterations, keyLengthBytes));
    return pbkdf2.process(Uint8List.fromList(utf8.encode(password)));
  }

  /// Encrypts plaintext using AES-256-CBC with HMAC-SHA256 authentication (Encrypt-then-MAC).
  /// Returns a JSON-formatted ciphertext bundle containing ciphertext and MAC tag.
  static String encrypt({
    required String plainText,
    required Uint8List keyBytes,
    required String ivBase64,
  }) {
    final key = enc.Key(keyBytes);
    final iv = enc.IV(base64Decode(ivBase64));
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));

    final encrypted = encrypter.encrypt(plainText, iv: iv);
    final cipherBase64 = encrypted.base64;

    // Authenticate with HMAC-SHA256 over IV + Ciphertext
    final hmac = Hmac(sha256, keyBytes);
    final macTag = hmac
        .convert(utf8.encode('$ivBase64:$cipherBase64'))
        .toString();

    final payload = {'cipher': cipherBase64, 'mac': macTag};
    return jsonEncode(payload);
  }

  /// Decrypts authenticated ciphertext.
  /// Throws [FormatException] if the MAC verification fails (tamper detection).
  static String decrypt({
    required String cipherJson,
    required Uint8List keyBytes,
    required String ivBase64,
  }) {
    final dynamic decoded = jsonDecode(cipherJson);
    if (decoded is! Map ||
        !decoded.containsKey('cipher') ||
        !decoded.containsKey('mac')) {
      throw const FormatException(
        'Invalid ciphertext bundle payload structure.',
      );
    }
    final cipherBase64 = decoded['cipher'] as String;
    final macTag = decoded['mac'] as String;

    // Verify HMAC-SHA256 before decryption
    final hmac = Hmac(sha256, keyBytes);
    final expectedMac = hmac
        .convert(utf8.encode('$ivBase64:$cipherBase64'))
        .toString();

    if (macTag != expectedMac) {
      throw const FormatException(
        'MAC verification failed: Data has been tampered with or incorrect key.',
      );
    }

    final key = enc.Key(keyBytes);
    final iv = enc.IV(base64Decode(ivBase64));
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));

    return encrypter.decrypt64(cipherBase64, iv: iv);
  }
}
