import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_notes/core/security/encryption_service.dart';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

void main() {
  group('EncryptionService Tests', () {
    test(
      'Derives key, encrypts with AES-256-GCM, and decrypts successfully',
      () {
        const password = 'CorrectHorseBatteryStaple123!';
        final salt = EncryptionService.generateSalt();

        final keyBytes = EncryptionService.deriveKey(password, salt);
        const originalText =
            'Sensitive Vault Information: Top Secret Project Notes.';

        final cipherBase64 = EncryptionService.encrypt(
          plainText: originalText,
          keyBytes: keyBytes,
        );

        expect(cipherBase64, isNotEmpty);
        // Format starts with formatVersionGcm (0x02)
        final raw = base64Decode(cipherBase64);
        expect(raw[0], equals(EncryptionService.formatVersionGcm));

        final decrypted = EncryptionService.decrypt(
          cipherJson: cipherBase64,
          keyBytes: keyBytes,
        );

        expect(decrypted, equals(originalText));
      },
    );

    test('Throws on incorrect password/key with AES-256-GCM', () {
      final salt = EncryptionService.generateSalt();

      final correctKey = EncryptionService.deriveKey('password123', salt);
      final wrongKey = EncryptionService.deriveKey('wrongPassword', salt);

      final cipherBase64 = EncryptionService.encrypt(
        plainText: 'Confidential Note',
        keyBytes: correctKey,
      );

      expect(
        () => EncryptionService.decrypt(
          cipherJson: cipherBase64,
          keyBytes: wrongKey,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Detects ciphertext tampering in AES-256-GCM tag verification', () {
      final salt = EncryptionService.generateSalt();
      final keyBytes = EncryptionService.deriveKey('masterKey', salt);

      final cipherBase64 = EncryptionService.encrypt(
        plainText: 'Original Untampered Text',
        keyBytes: keyBytes,
      );

      final raw = base64Decode(cipherBase64);
      // Flip a bit in the ciphertext / tag region
      raw[raw.length - 1] ^= 0x01;
      final tamperedCipher = base64Encode(raw);

      expect(
        () => EncryptionService.decrypt(
          cipherJson: tamperedCipher,
          keyBytes: keyBytes,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test(
      'Seamlessly decrypts legacy v1 JSON payloads and detects tampering',
      () {
        final salt = EncryptionService.generateSalt();
        final iv = EncryptionService.generateIv();
        final keyBytes = EncryptionService.deriveKey('legacyPass', salt);

        // Create a genuine legacy v1 bundle (AES-256-CBC + HMAC-SHA256)
        const plainText = 'Legacy Vault Note from version 1';
        final encrypter = enc.Encrypter(
          enc.AES(enc.Key(keyBytes), mode: enc.AESMode.cbc),
        );
        final encrypted = encrypter.encrypt(
          plainText,
          iv: enc.IV(base64Decode(iv)),
        );
        final cipherBase64 = encrypted.base64;
        final hmac = Hmac(sha256, keyBytes);
        final macTag = hmac
            .convert(utf8.encode('$iv:$cipherBase64'))
            .toString();
        final legacyPayload = jsonEncode({
          'cipher': cipherBase64,
          'mac': macTag,
        });

        // Decrypt legacy payload
        final decrypted = EncryptionService.decrypt(
          cipherJson: legacyPayload,
          keyBytes: keyBytes,
          ivBase64: iv,
        );
        expect(decrypted, equals(plainText));

        // Tampering test on legacy payload
        final tamperedPayload = jsonEncode({
          'cipher': '${cipherBase64.substring(0, cipherBase64.length - 2)}AA',
          'mac': macTag,
        });
        expect(
          () => EncryptionService.decrypt(
            cipherJson: tamperedPayload,
            keyBytes: keyBytes,
            ivBase64: iv,
          ),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test('Wraps and unwraps 256-bit master key accurately', () {
      final masterKey = EncryptionService.generateMasterKey();
      final kek = EncryptionService.generateRandomBytes(32);

      final wrapped = EncryptionService.wrapMasterKey(masterKey, kek);
      expect(wrapped, isNotEmpty);

      final unwrapped = EncryptionService.unwrapMasterKey(wrapped, kek);
      expect(unwrapped, equals(masterKey));

      final wrongKek = EncryptionService.generateRandomBytes(32);
      expect(
        () => EncryptionService.unwrapMasterKey(wrapped, wrongKek),
        throwsA(isA<FormatException>()),
      );
    });

    test('Derives key in background isolate via deriveKeyAsync', () async {
      final salt = EncryptionService.generateSalt();
      final keyBytes = await EncryptionService.deriveKeyAsync(
        'asyncPassword',
        salt,
        iterations: 1000, // Reduced iterations for fast unit test
      );
      expect(keyBytes.length, equals(32));
    });

    test('constantTimeEquals detects equality and timing differences', () {
      final a = Uint8List.fromList([1, 2, 3, 4, 5]);
      final b = Uint8List.fromList([1, 2, 3, 4, 5]);
      final c = Uint8List.fromList([1, 2, 3, 4, 6]);
      final d = Uint8List.fromList([1, 2, 3]);

      expect(EncryptionService.constantTimeEquals(a, b), isTrue);
      expect(EncryptionService.constantTimeEquals(a, c), isFalse);
      expect(EncryptionService.constantTimeEquals(a, d), isFalse);
    });
  });
}
