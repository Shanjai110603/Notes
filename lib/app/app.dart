import 'package:flutter/material.dart';
import '../core/security/auth_service.dart';
import '../core/security/security_service.dart';
import '../core/security/vault_service.dart';
import '../core/storage/preferences_service.dart';
import '../features/home/home_screen.dart';
import 'configuration/app_config.dart';
import 'theme/app_theme.dart';

/// Root application widget managing theme lifecycle, security lock screens,
/// and offline service initialization.
class ProjectNotesApp extends StatefulWidget {
  final VaultService vaultService;
  final AuthService authService;

  const ProjectNotesApp({
    super.key,
    required this.vaultService,
    required this.authService,
  });

  @override
  State<ProjectNotesApp> createState() => _ProjectNotesAppState();
}

class _ProjectNotesAppState extends State<ProjectNotesApp>
    with WidgetsBindingObserver {
  final PreferencesService _prefs = PreferencesService.instance;
  ThemeMode _themeMode = ThemeMode.system;
  bool _isLocked = false;
  bool _isCheckingLock = true;
  final TextEditingController _pinController = TextEditingController();
  String? _pinError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initApp();
  }

  Future<void> _initApp() async {
    try {
      await _prefs.init();
      if (_prefs.isPrivacyScreenEnabled) {
        await SecurityService.setFlagSecure(true);
      }
      final savedMode = _prefs.themeMode;
      final mode = savedMode == 'light'
          ? ThemeMode.light
          : savedMode == 'dark'
          ? ThemeMode.dark
          : ThemeMode.system;

      final appLockEnabled = await widget.authService.isAppLockEnabled();

      if (mounted) {
        setState(() {
          _themeMode = mode;
          _isLocked = appLockEnabled;
          _isCheckingLock = false;
        });
      }

      if (appLockEnabled) {
        widget.vaultService.lockVault();
        // Try prompt biometric auth automatically on cold start
        _attemptBiometricAuth();
      }
    } catch (e) {
      debugPrint('Initialization error in app: $e');
      if (mounted) {
        setState(() {
          _isCheckingLock = false;
          _isLocked = false;
        });
      }
    }
  }

  Future<void> _attemptBiometricAuth() async {
    final success = await widget.authService.authenticateWithBiometrics();
    if (success && mounted) {
      setState(() {
        _isLocked = false;
      });
    }
  }

  Future<void> _verifyPin() async {
    final entered = _pinController.text.trim();
    if (entered.length < 4) return;

    final isValid = await widget.authService.verifyPin(entered);
    if (isValid && mounted) {
      _pinController.clear();
      setState(() {
        _isLocked = false;
        _pinError = null;
      });
    } else if (mounted) {
      setState(() {
        _pinError = 'Incorrect PIN. Try again.';
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.authService.shouldLockOnResume().then((shouldLock) {
        if (shouldLock && mounted) {
          setState(() {
            _isLocked = true;
          });
          widget.vaultService.lockVault();
          _attemptBiometricAuth();
        }
      });
      // Check vault timeout
      widget.vaultService.checkAutoLock();
    } else if (state == AppLifecycleState.paused) {
      widget.authService.recordActivity();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pinController.dispose();
    super.dispose();
  }

  void _onThemeChanged(ThemeMode mode) {
    setState(() => _themeMode = mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,
      home: HomeScreen(
        onThemeChanged: _onThemeChanged,
        vaultService: widget.vaultService,
        authService: widget.authService,
      ),
      builder: (context, child) {
        return Stack(
          children: [
            ?child,
            if (_isCheckingLock)
              const Positioned.fill(
                child: Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (_isLocked)
              Positioned.fill(
                child: Overlay(
                  initialEntries: [
                    OverlayEntry(
                      builder: (overlayContext) => _buildLockScreen(),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildLockScreen() {
    return Builder(
      builder: (context) {
        final theme = Theme.of(context);
        return Scaffold(
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.lock_rounded,
                      size: 48,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'App Locked',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Enter your security PIN or authenticate with biometrics.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: 220,
                    child: TextField(
                      controller: _pinController,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      obscureText: true,
                      textAlign: TextAlign.center,
                      autofocus: true,
                      style: const TextStyle(
                        fontSize: 24,
                        letterSpacing: 8,
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: InputDecoration(
                        hintText: '••••',
                        counterText: '',
                        errorText: _pinError,
                      ),
                      onSubmitted: (_) => _verifyPin(),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: _verifyPin,
                        icon: const Icon(Icons.arrow_forward_rounded),
                        label: const Text('Unlock'),
                      ),
                      const SizedBox(width: 12),
                      IconButton.filledTonal(
                        onPressed: _attemptBiometricAuth,
                        icon: const Icon(Icons.fingerprint_rounded),
                        tooltip: 'Use Biometrics',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
