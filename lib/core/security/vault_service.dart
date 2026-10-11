import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../features/notes/models/note_model.dart';
import '../../features/notes/models/checklist_item_model.dart';
import '../../features/notes/repositories/notes_repository.dart';
import '../database/app_database.dart';
import '../database/tables.dart';
import 'encryption_service.dart';

/// Manages Protected Vault state, key derivation, unlocking/locking sessions,
/// and note encryption/decryption.
class VaultService {
  static const String _prefVaultSalt = 'vault_salt';
  static const String _prefVaultVerifier = 'vault_verifier';
  static const String _prefVaultIv = 'vault_iv';
  static const String _verifierPlaintext = '__VAULT_VERIFIER_TOKEN_VALID__';

  static const String _prefDecoySalt = 'decoy_vault_salt';
  static const String _prefDecoyVerifier = 'decoy_vault_verifier';
  static const String _prefDecoyIv = 'decoy_vault_iv';
  static const String _decoyVerifierPlaintext =
      '__DECOY_VAULT_VERIFIER_TOKEN_VALID__';

  final FlutterSecureStorage _secureStorage;
  Uint8List? _activeKey;
  DateTime? _lastUnlockedAt;
  bool _isDecoyActive = false;
  Duration autoLockDuration = const Duration(minutes: 5);

  VaultService({FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  bool get isUnlocked => _activeKey != null;

  bool get isDecoyActive => _isDecoyActive;

  Uint8List? get activeKey => _activeKey;

  /// Check if the vault has been set up with a master passphrase.
  Future<bool> isVaultConfigured() async {
    final salt = await _secureStorage.read(key: _prefVaultSalt);
    return salt != null && salt.isNotEmpty;
  }

  /// Initial vault setup with master password.
  Future<void> setupVault(String password) async {
    final salt = EncryptionService.generateSalt();
    final iv = EncryptionService.generateIv();
    final keyBytes = EncryptionService.deriveKey(password, salt);

    // Create verification cipher to validate passphrase upon unlocking
    final verifierCipher = EncryptionService.encrypt(
      plainText: _verifierPlaintext,
      keyBytes: keyBytes,
      ivBase64: iv,
    );

    await _secureStorage.write(key: _prefVaultSalt, value: salt);
    await _secureStorage.write(key: _prefVaultIv, value: iv);
    await _secureStorage.write(key: _prefVaultVerifier, value: verifierCipher);

    _activeKey = keyBytes;
    _lastUnlockedAt = DateTime.now();
  }

  /// Check if a secondary decoy/duress passphrase is configured.
  Future<bool> isDecoyVaultConfigured() async {
    final salt = await _secureStorage.read(key: _prefDecoySalt);
    return salt != null && salt.isNotEmpty;
  }

  /// Sets up a decoy/duress passphrase for emergency coercion protection.
  Future<void> setupDecoyVault(String password) async {
    final salt = EncryptionService.generateSalt();
    final iv = EncryptionService.generateIv();
    final keyBytes = EncryptionService.deriveKey(password, salt);

    final verifierCipher = EncryptionService.encrypt(
      plainText: _decoyVerifierPlaintext,
      keyBytes: keyBytes,
      ivBase64: iv,
    );

    await _secureStorage.write(key: _prefDecoySalt, value: salt);
    await _secureStorage.write(key: _prefDecoyIv, value: iv);
    await _secureStorage.write(key: _prefDecoyVerifier, value: verifierCipher);
  }

  /// Clears the decoy vault configuration.
  Future<void> removeDecoyVault() async {
    await _secureStorage.delete(key: _prefDecoySalt);
    await _secureStorage.delete(key: _prefDecoyIv);
    await _secureStorage.delete(key: _prefDecoyVerifier);
  }

  /// Attempts to unlock the vault with the given passphrase.
  /// If the real passphrase is entered, unlocks into authentic vault mode.
  /// If the decoy passphrase is entered, seamlessly unlocks into decoy mode.
  /// Returns true if unlocked successfully, false if credentials are invalid.
  Future<bool> unlock(String password) async {
    final salt = await _secureStorage.read(key: _prefVaultSalt);
    final iv = await _secureStorage.read(key: _prefVaultIv);
    final verifierCipher = await _secureStorage.read(key: _prefVaultVerifier);

    if (salt != null && iv != null && verifierCipher != null) {
      try {
        final keyBytes = EncryptionService.deriveKey(password, salt);
        final decrypted = EncryptionService.decrypt(
          cipherJson: verifierCipher,
          keyBytes: keyBytes,
          ivBase64: iv,
        );

        if (decrypted == _verifierPlaintext) {
          _isDecoyActive = false;
          _activeKey = keyBytes;
          _lastUnlockedAt = DateTime.now();
          return true;
        }
      } catch (_) {
        // Fall through to test decoy passphrase
      }
    }

    // Test secondary decoy passphrase
    final decoySalt = await _secureStorage.read(key: _prefDecoySalt);
    final decoyIv = await _secureStorage.read(key: _prefDecoyIv);
    final decoyVerifier = await _secureStorage.read(key: _prefDecoyVerifier);

    if (decoySalt != null && decoyIv != null && decoyVerifier != null) {
      try {
        final decoyKey = EncryptionService.deriveKey(password, decoySalt);
        final decryptedDecoy = EncryptionService.decrypt(
          cipherJson: decoyVerifier,
          keyBytes: decoyKey,
          ivBase64: decoyIv,
        );

        if (decryptedDecoy == _decoyVerifierPlaintext) {
          _isDecoyActive = true;
          _activeKey = decoyKey;
          _lastUnlockedAt = DateTime.now();
          return true;
        }
      } catch (_) {}
    }

    return false;
  }

  /// Locks the vault and clears the in-memory encryption key and decoy state.
  void lock() {
    if (_activeKey != null) {
      // Best-effort in-memory buffer clearing
      for (int i = 0; i < _activeKey!.length; i++) {
        _activeKey![i] = 0;
      }
    }
    _activeKey = null;
    _lastUnlockedAt = null;
    _isDecoyActive = false;
  }

  /// Alias for lock() to lock vault immediately.
  void lockVault() => lock();

  /// Checks if auto-lock timeout has elapsed.
  void checkAutoLock() {
    if (_lastUnlockedAt == null) return;
    if (DateTime.now().difference(_lastUnlockedAt!) > autoLockDuration) {
      lock();
    }
  }

  /// Encrypts a note's title, body, and checklist items.
  /// Returns a new [NoteModel] with encrypted payload and updated salt/iv.
  NoteModel encryptNote(NoteModel note) {
    if (!isUnlocked) {
      throw StateError('Vault must be unlocked to encrypt note data.');
    }

    final iv = EncryptionService.generateIv();
    final salt = note.vaultSalt ?? EncryptionService.generateSalt();

    // Package content and checklists into a single encrypted payload
    final dataBundle = {
      'title': note.title,
      'content': note.content,
      'checklist_items': note.checklistItems.map((c) => c.toMap()).toList(),
    };

    final encryptedPayload = EncryptionService.encrypt(
      plainText: jsonEncode(dataBundle),
      keyBytes: _activeKey!,
      ivBase64: iv,
    );

    return note.copyWith(
      title: '🔒 Encrypted Note',
      content: encryptedPayload,
      isVault: true,
      vaultSalt: salt,
      vaultIv: iv,
      checklistItems: const [], // Cleared from unencrypted view
    );
  }

  /// Decrypts a vault note's payload.
  /// Returns a decrypted [NoteModel] with original title, content, and checklists.
  NoteModel decryptNote(NoteModel note) {
    if (!note.isVault) return note;
    if (!isUnlocked) {
      throw StateError('Vault must be unlocked to decrypt note data.');
    }
    if (note.vaultIv == null) {
      throw const FormatException('Missing vault IV metadata for note.');
    }

    final decryptedJson = EncryptionService.decrypt(
      cipherJson: note.content,
      keyBytes: _activeKey!,
      ivBase64: note.vaultIv!,
    );

    final Map<String, dynamic> bundle = jsonDecode(decryptedJson);
    final title = (bundle['title'] as String?) ?? '';
    final content = (bundle['content'] as String?) ?? '';
    final rawChecklists = (bundle['checklist_items'] as List<dynamic>?) ?? [];
    final items = rawChecklists
        .map(
          (e) =>
              ChecklistItemModel.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList();

    return note.copyWith(title: title, content: content, checklistItems: items);
  }

  /// Rotates vault master passphrase and re-encrypts all vault notes atomically in SQLite.
  Future<bool> changePassphrase({
    required String oldPassword,
    required String newPassword,
    required NotesRepository notesRepository,
  }) async {
    final unlocked = await unlock(oldPassword);
    if (!unlocked || _activeKey == null) {
      return false;
    }

    // 1. Decrypt all vault notes with the verified active key
    final allVaultNotes = await notesRepository.getNotes(isVault: true);
    final decryptedNotes = <NoteModel>[];
    for (final note in allVaultNotes) {
      try {
        final dec = decryptNote(note);
        decryptedNotes.add(dec);
      } catch (_) {
        return false;
      }
    }

    // 2. Generate new key and credentials
    final newSalt = EncryptionService.generateSalt();
    final newIv = EncryptionService.generateIv();
    final newKey = EncryptionService.deriveKey(newPassword, newSalt);

    final newVerifierCipher = EncryptionService.encrypt(
      plainText: _verifierPlaintext,
      keyBytes: newKey,
      ivBase64: newIv,
    );

    // 3. Switch active key to newKey and re-encrypt all notes
    _activeKey = newKey;
    final reEncryptedNotes = <NoteModel>[];
    for (final decNote in decryptedNotes) {
      final reEnc = encryptNote(decNote);
      reEncryptedNotes.add(reEnc);
    }

    // 4. Atomically commit all re-encrypted records in SQLite
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      for (final reEnc in reEncryptedNotes) {
        await txn.update(
          Tables.notes,
          reEnc.toMap(),
          where: 'id = ?',
          whereArgs: [reEnc.id],
        );
      }
    });

    // 5. Update secure storage with new salt, iv, and verifier
    await _secureStorage.write(key: _prefVaultSalt, value: newSalt);
    await _secureStorage.write(key: _prefVaultIv, value: newIv);
    await _secureStorage.write(
      key: _prefVaultVerifier,
      value: newVerifierCipher,
    );

    _lastUnlockedAt = DateTime.now();
    return true;
  }
}
