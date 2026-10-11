import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Authentication service managing App Lock (PIN / Biometrics)
/// and security state.
class AuthService {
  static const String _prefAppLockEnabled = 'app_lock_enabled';
  static const String _prefPinHash = 'app_lock_pin_hash';
  static const String _prefBiometricEnabled = 'app_lock_biometric_enabled';
  static const String _prefAutoLockSeconds = 'app_lock_auto_seconds';

  final FlutterSecureStorage _secureStorage;
  final LocalAuthentication _localAuth;

  bool _isAuthenticated = false;
  DateTime? _lastActiveTimestamp;

  AuthService({
    FlutterSecureStorage? secureStorage,
    LocalAuthentication? localAuth,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
       _localAuth = localAuth ?? LocalAuthentication();

  bool get isAuthenticated => _isAuthenticated;

  /// Check whether app lock is enabled.
  Future<bool> isAppLockEnabled() async {
    try {
      final enabled = await _secureStorage.read(key: _prefAppLockEnabled);
      return enabled == 'true';
    } catch (_) {
      return false;
    }
  }

  /// Check whether biometric authentication is enabled.
  Future<bool> isBiometricEnabled() async {
    try {
      final enabled = await _secureStorage.read(key: _prefBiometricEnabled);
      return enabled == 'true';
    } catch (_) {
      return false;
    }
  }

  /// Enables app lock with a given PIN.
  Future<void> enableAppLock({
    required String pin,
    bool enableBiometrics = true,
  }) async {
    final hash = sha256.convert(utf8.encode(pin)).toString();
    await _secureStorage.write(key: _prefPinHash, value: hash);
    await _secureStorage.write(key: _prefAppLockEnabled, value: 'true');
    await _secureStorage.write(
      key: _prefBiometricEnabled,
      value: enableBiometrics ? 'true' : 'false',
    );
    _isAuthenticated = true;
    _lastActiveTimestamp = DateTime.now();
  }

  /// Disables app lock.
  Future<void> disableAppLock() async {
    await _secureStorage.delete(key: _prefPinHash);
    await _secureStorage.write(key: _prefAppLockEnabled, value: 'false');
    await _secureStorage.write(key: _prefBiometricEnabled, value: 'false');
    _isAuthenticated = true;
  }

  /// Verifies PIN.
  Future<bool> verifyPin(String enteredPin) async {
    final storedHash = await _secureStorage.read(key: _prefPinHash);
    if (storedHash == null) return false;
    final enteredHash = sha256.convert(utf8.encode(enteredPin)).toString();
    if (enteredHash == storedHash) {
      _isAuthenticated = true;
      _lastActiveTimestamp = DateTime.now();
      return true;
    }
    return false;
  }

  /// Authenticates using biometrics if available and enabled.
  Future<bool> authenticateWithBiometrics({
    String reason = 'Authenticate to access Project Notes',
  }) async {
    try {
      final isBio = await isBiometricEnabled();
      if (!isBio) return false;

      final canAuth =
          await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
      if (!canAuth) return false;

      final didAuth = await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );

      if (didAuth) {
        _isAuthenticated = true;
        _lastActiveTimestamp = DateTime.now();
      }
      return didAuth;
    } catch (_) {
      return false;
    }
  }

  /// Marks the app as locked.
  void lock() {
    _isAuthenticated = false;
  }

  /// Updates activity timestamp to prevent premature lock.
  void recordActivity() {
    _lastActiveTimestamp = DateTime.now();
  }

  /// Get configured auto-lock delay in seconds.
  Future<int> getAutoLockSeconds() async {
    try {
      final val = await _secureStorage.read(key: _prefAutoLockSeconds);
      return val != null ? (int.tryParse(val) ?? 30) : 30;
    } catch (_) {
      return 30;
    }
  }

  /// Set auto-lock delay in seconds.
  Future<void> setAutoLockSeconds(int seconds) async {
    await _secureStorage.write(
      key: _prefAutoLockSeconds,
      value: seconds.toString(),
    );
  }

  /// Check whether auto-lock should engage based on elapsed background time.
  Future<bool> shouldLockOnResume() async {
    if (!await isAppLockEnabled()) return false;
    if (_lastActiveTimestamp == null) return true;
    final timeout = await getAutoLockSeconds();
    final diff = DateTime.now().difference(_lastActiveTimestamp!);
    return diff.inSeconds >= timeout;
  }
}
