# Security Architecture and Threat Model — Project Notes

## 1. Threat Model

Project Notes is designed for threat environments where:
- The device may be shared, stolen, or examined without authorization.
- The operating system may create background cache snapshots or previews.
- Hostile networks or rogue Wi-Fi access points may be present (mitigated by zero network calls).
- The user requires mathematical guarantees that sensitive records cannot be read without a master passphrase.

---

## 2. Cryptographic Architecture

### Algorithm Standards
- **Authenticated Encryption:** AES-256-CBC with HMAC-SHA256 (Encrypt-then-MAC construction).
- **Key Derivation Function (KDF):** PBKDF2 with HMAC-SHA256, 100,000 iterations, and a 16-byte cryptographically secure random salt generated via `Random.secure()`.
- **Initialization Vector (IV):** Unique 16-byte random IV generated per encryption event. Never reused.
- **Integrity Tag:** HMAC-SHA256 computed over `IV:Ciphertext`. Mismatches trigger immediate tamper failure (`FormatException`) before decryption attempts.

### In-Memory Key Management
- When the vault is unlocked, the 256-bit derived key resides only in an in-memory buffer (`Uint8List? _activeKey`).
- The active key is never written to disk or logged.
- Locking the vault overwrites the byte buffer with zeros and sets the reference to null.
- Auto-lock initiates automatically after 5 minutes of inactivity or when the app is backgrounded.

### Protected Scope of Vault Notes
When a note is moved into the Protected Vault:
- **Title:** Encrypted into the ciphertext payload; displayed as `🔒 Encrypted Note` in unencrypted lists.
- **Content:** Encrypted into the ciphertext payload.
- **Checklists:** Encrypted into the ciphertext bundle.
- **FTS5 Index:** Explicitly excluded from disk FTS5 tables to prevent plaintext memory leaks.
- **Revision History:** Unencrypted version snapshots are disabled for vault notes.

---

## 3. App Lock (PIN & Biometrics)

- **PIN Security:** 4-digit PIN is hashed using SHA-256 before storage in Keystore-backed `flutter_secure_storage`.
- **Biometrics:** Authenticates via Android BiometricPrompt (`USE_BIOMETRIC` permission).
- **Auto-Lock on Resume:** Configurable timeout (default 30 seconds) requires re-authentication after returning from other applications.

---

## 4. Known Limitations

- **Rooted Devices:** If a device is rooted and memory inspection tools are attached while the vault is actively unlocked, in-memory keys may be extractable.
- **Garbage Collection:** Dart does not guarantee instantaneous zeroization of garbage-collected strings, though byte buffers are explicitly overwritten on lock.
- **Zero-Knowledge Recovery:** There is no back-door or cloud recovery mechanism. If the vault master passphrase is forgotten, encrypted records cannot be restored.
