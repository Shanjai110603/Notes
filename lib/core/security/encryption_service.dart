import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:pointycastle/api.dart';
import 'package:pointycastle/block/aes.dart';
import 'package:pointycastle/block/modes/gcm.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/macs/hmac.dart';
import 'package:pointycastle/key_derivators/api.dart';
import 'package:pointycastle/key_derivators/pbkdf2.dart';

/// Cryptographic service providing authenticated AES-256-GCM encryption,
/// constant-time verification, isolate-based PBKDF2-HMAC-SHA256 key derivation,
/// and master key wrapping.
class EncryptionService {
  /// Format version byte identifying AES-256-GCM encrypted payloads
  static const int formatVersionGcm = 2;

  /// High-iteration PBKDF2 count for slow KDF hardening (600,000 iterations)
  static const int pbkdf2Iterations = 600000;

  static const int keyLengthBytes = 32; // 256 bits
  static const int saltLengthBytes = 16;
  static const int gcmNonceLengthBytes = 12; // Standard 96-bit GCM nonce
  static const int gcmTagLengthBits = 128; // 128-bit authentication tag
  static const int legacyIvLengthBytes = 16;

  /// Generates a cryptographically secure random byte array.
  static Uint8List generateRandomBytes(int length) {
    final random = Random.secure();
    final bytes = Uint8List(length);
    for (int i = 0; i < length; i++) {
      bytes[i] = random.nextInt(256);
    }
    return bytes;
  }

  /// Generates a random Base64 salt.
  static String generateSalt([int length = saltLengthBytes]) {
    return base64Encode(generateRandomBytes(length));
  }

  /// Generates a random Base64 12-byte GCM nonce.
  static String generateNonce() {
    return base64Encode(generateRandomBytes(gcmNonceLengthBytes));
  }

  /// Generates a legacy 16-byte Base64 IV for backward compatibility.
  static String generateIv() {
    return base64Encode(generateRandomBytes(legacyIvLengthBytes));
  }

  /// Constant-time byte array comparison preventing timing side-channel attacks.
  static bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var result = 0;
    for (var i = 0; i < a.length; i++) {
      result |= a[i] ^ b[i];
    }
    return result == 0;
  }

  /// Derives a 256-bit encryption key using PBKDF2-HMAC-SHA256.
  static Uint8List deriveKey(
    String password,
    String saltBase64, {
    int iterations = pbkdf2Iterations,
  }) {
    final salt = base64Decode(saltBase64);
    final pbkdf2 = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, iterations, keyLengthBytes));
    return pbkdf2.process(Uint8List.fromList(utf8.encode(password)));
  }

  /// Offloads heavy key derivation to a background isolate.
  static Future<Uint8List> deriveKeyAsync(
    String password,
    String saltBase64, {
    int iterations = pbkdf2Iterations,
  }) {
    return Isolate.run(
      () => deriveKey(password, saltBase64, iterations: iterations),
    );
  }

  /// Generates a random 256-bit master encryption key.
  static Uint8List generateMasterKey() {
    return generateRandomBytes(keyLengthBytes);
  }

  /// Wraps (encrypts) the master key with a key-encryption-key (KEK) using AES-256-GCM.
  static String wrapMasterKey(Uint8List masterKey, Uint8List kek) {
    return encryptBytesGcm(plainBytes: masterKey, keyBytes: kek);
  }

  /// Unwraps (decrypts) the master key using a key-encryption-key (KEK).
  static Uint8List unwrapMasterKey(String wrappedKeyBase64, Uint8List kek) {
    return decryptBytesGcm(cipherBase64: wrappedKeyBase64, keyBytes: kek);
  }

  /// Encrypts raw bytes using AES-256-GCM with a random 12-byte nonce and 1-byte format header.
  /// Output format: base64([version (1 byte = 0x02)] + [nonce (12 bytes)] + [ciphertext + tag])
  static String encryptBytesGcm({
    required Uint8List plainBytes,
    required Uint8List keyBytes,
    Uint8List? nonceBytes,
  }) {
    final nonce = nonceBytes ?? generateRandomBytes(gcmNonceLengthBytes);
    final cipher = GCMBlockCipher(AESEngine());
    final params = AEADParameters(
      KeyParameter(keyBytes),
      gcmTagLengthBits,
      nonce,
      Uint8List(0),
    );
    cipher.init(true, params);

    final out = Uint8List(cipher.getOutputSize(plainBytes.length));
    var len = cipher.processBytes(plainBytes, 0, plainBytes.length, out, 0);
    len += cipher.doFinal(out, len);
    final cipherWithTag = out.sublist(0, len);

    // Header: 1-byte format version + 12-byte nonce + ciphertext + 16-byte tag
    final result = Uint8List(1 + gcmNonceLengthBytes + cipherWithTag.length);
    result[0] = formatVersionGcm;
    result.setRange(1, 1 + gcmNonceLengthBytes, nonce);
    result.setRange(1 + gcmNonceLengthBytes, result.length, cipherWithTag);

    return base64Encode(result);
  }

  /// Decrypts raw bytes from an AES-256-GCM formatted payload.
  static Uint8List decryptBytesGcm({
    required String cipherBase64,
    required Uint8List keyBytes,
  }) {
    final data = base64Decode(cipherBase64);
    if (data.length < 1 + gcmNonceLengthBytes + (gcmTagLengthBits ~/ 8)) {
      throw const FormatException(
        'Ciphertext payload is too short for AES-GCM.',
      );
    }

    final version = data[0];
    if (version != formatVersionGcm) {
      throw FormatException('Unsupported encryption format version: $version');
    }

    final nonce = data.sublist(1, 1 + gcmNonceLengthBytes);
    final cipherWithTag = data.sublist(1 + gcmNonceLengthBytes);

    final cipher = GCMBlockCipher(AESEngine());
    final params = AEADParameters(
      KeyParameter(keyBytes),
      gcmTagLengthBits,
      nonce,
      Uint8List(0),
    );
    cipher.init(false, params);

    try {
      final out = Uint8List(cipher.getOutputSize(cipherWithTag.length));
      var len = cipher.processBytes(
        cipherWithTag,
        0,
        cipherWithTag.length,
        out,
        0,
      );
      len += cipher.doFinal(out, len);
      return out.sublist(0, len);
    } catch (e) {
      throw const FormatException(
        'Authentication tag verification failed: Data tampered with or incorrect key.',
      );
    }
  }

  /// Primary string encryption: Encrypts [plainText] using modern AES-256-GCM.
  static String encrypt({
    required String plainText,
    required Uint8List keyBytes,
    String? ivBase64, // Ignored or used for deterministic tests
  }) {
    final plainBytes = Uint8List.fromList(utf8.encode(plainText));
    final nonceBytes =
        ivBase64 != null && base64Decode(ivBase64).length == gcmNonceLengthBytes
        ? base64Decode(ivBase64)
        : null;
    return encryptBytesGcm(
      plainBytes: plainBytes,
      keyBytes: keyBytes,
      nonceBytes: nonceBytes,
    );
  }

  /// Primary string decryption: Supports modern AES-256-GCM and provides transparent
  /// backward compatibility for legacy v1 (AES-CBC + HMAC-SHA256) encrypted records.
  static String decrypt({
    required String cipherJson,
    required Uint8List keyBytes,
    String? ivBase64,
  }) {
    // Check if payload is legacy v1 JSON bundle
    if (cipherJson.trim().startsWith('{')) {
      return _decryptLegacyV1(
        cipherJson: cipherJson,
        keyBytes: keyBytes,
        ivBase64: ivBase64,
      );
    }

    // Modern v2 AES-GCM payload
    final decryptedBytes = decryptBytesGcm(
      cipherBase64: cipherJson,
      keyBytes: keyBytes,
    );
    return utf8.decode(decryptedBytes);
  }

  /// Legacy v1 decryption (AES-256-CBC + HMAC-SHA256).
  static String _decryptLegacyV1({
    required String cipherJson,
    required Uint8List keyBytes,
    String? ivBase64,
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

    if (ivBase64 == null) {
      throw const FormatException('Missing legacy IV metadata for decryption.');
    }

    // Verify HMAC-SHA256 before decryption
    final hmac = Hmac(sha256, keyBytes);
    final expectedMac = hmac
        .convert(utf8.encode('$ivBase64:$cipherBase64'))
        .toString();

    if (!constantTimeEquals(utf8.encode(macTag), utf8.encode(expectedMac))) {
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
