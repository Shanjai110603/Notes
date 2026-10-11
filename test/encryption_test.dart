import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_notes/core/security/encryption_service.dart';

void main() {
  group('EncryptionService Tests', () {
    test('Derives key, encrypts, and decrypts successfully', () {
      const password = 'CorrectHorseBatteryStaple123!';
      final salt = EncryptionService.generateSalt();
      final iv = EncryptionService.generateIv();

      final keyBytes = EncryptionService.deriveKey(password, salt);
      const originalText =
          'Sensitive Vault Information: Top Secret Project Notes.';

      final encryptedJson = EncryptionService.encrypt(
        plainText: originalText,
        keyBytes: keyBytes,
        ivBase64: iv,
      );

      expect(encryptedJson, isNotEmpty);
      expect(encryptedJson.contains('cipher'), isTrue);
      expect(encryptedJson.contains('mac'), isTrue);

      final decrypted = EncryptionService.decrypt(
        cipherJson: encryptedJson,
        keyBytes: keyBytes,
        ivBase64: iv,
      );

      expect(decrypted, equals(originalText));
    });

    test('Throws on incorrect password/key', () {
      final salt = EncryptionService.generateSalt();
      final iv = EncryptionService.generateIv();

      final correctKey = EncryptionService.deriveKey('password123', salt);
      final wrongKey = EncryptionService.deriveKey('wrongPassword', salt);

      final encryptedJson = EncryptionService.encrypt(
        plainText: 'Confidential Note',
        keyBytes: correctKey,
        ivBase64: iv,
      );

      expect(
        () => EncryptionService.decrypt(
          cipherJson: encryptedJson,
          keyBytes: wrongKey,
          ivBase64: iv,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Detects ciphertext tampering via HMAC validation', () {
      final salt = EncryptionService.generateSalt();
      final iv = EncryptionService.generateIv();
      final keyBytes = EncryptionService.deriveKey('masterKey', salt);

      final encryptedJson = EncryptionService.encrypt(
        plainText: 'Original Untampered Text',
        keyBytes: keyBytes,
        ivBase64: iv,
      );

      // Tamper with the ciphertext value inside JSON
      final Map<String, dynamic> payload = jsonDecode(encryptedJson);
      final originalCipher = payload['cipher'] as String;
      final tamperedCipher =
          '${originalCipher.substring(0, originalCipher.length - 2)}AA';
      payload['cipher'] = tamperedCipher;
      final tamperedJson = jsonEncode(payload);

      expect(
        () => EncryptionService.decrypt(
          cipherJson: tamperedJson,
          keyBytes: keyBytes,
          ivBase64: iv,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
