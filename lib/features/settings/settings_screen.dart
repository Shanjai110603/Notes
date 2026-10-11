import 'package:flutter/material.dart';
import '../../core/database/app_database.dart';
import '../../core/security/auth_service.dart';
import '../../core/security/security_service.dart';
import '../../core/security/vault_service.dart';
import '../../core/storage/preferences_service.dart';
import '../backup/backup_restore_screen.dart';
import '../import_export/import_export_screen.dart';
import '../vault/vault_screen.dart';
import 'about_screen.dart';
import 'privacy_screen.dart';
import 'storage_usage_screen.dart';

/// Central settings screen providing theme customization, App Lock controls,
/// vault management, and backup shortcuts.
class SettingsScreen extends StatefulWidget {
  final ValueChanged<ThemeMode> onThemeChanged;
  final VaultService vaultService;
  final AuthService authService;
  final VoidCallback? onBack;
  final Widget? bottomNavigationBar;

  const SettingsScreen({
    super.key,
    required this.onThemeChanged,
    required this.vaultService,
    required this.authService,
    this.onBack,
    this.bottomNavigationBar,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final PreferencesService _prefs = PreferencesService.instance;
  bool _isAppLockEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final lockEnabled = await widget.authService.isAppLockEnabled();
    if (mounted) {
      setState(() {
        _isAppLockEnabled = lockEnabled;
      });
    }
  }

  void _showThemeDialog() {
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Choose Theme'),
        children: [
          ListTile(
            leading: Icon(
              _prefs.themeMode == 'system'
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
            ),
            title: const Text('System Default'),
            onTap: () {
              _prefs.setThemeMode('system');
              widget.onThemeChanged(ThemeMode.system);
              Navigator.of(context).pop();
              setState(() {});
            },
          ),
          ListTile(
            leading: Icon(
              _prefs.themeMode == 'light'
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
            ),
            title: const Text('Light'),
            onTap: () {
              _prefs.setThemeMode('light');
              widget.onThemeChanged(ThemeMode.light);
              Navigator.of(context).pop();
              setState(() {});
            },
          ),
          ListTile(
            leading: Icon(
              _prefs.themeMode == 'dark'
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
            ),
            title: const Text('Dark (Obsidian)'),
            onTap: () {
              _prefs.setThemeMode('dark');
              widget.onThemeChanged(ThemeMode.dark);
              Navigator.of(context).pop();
              setState(() {});
            },
          ),
        ],
      ),
    );
  }

  Future<void> _toggleAppLock(bool enable) async {
    if (enable) {
      final pinController = TextEditingController();
      final pin = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Set 4-Digit Security PIN'),
          content: TextField(
            controller: pinController,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'PIN (4 digits)'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(pinController.text.trim()),
              child: const Text('Enable PIN'),
            ),
          ],
        ),
      );

      if (pin != null && pin.length == 4) {
        await widget.authService.enableAppLock(
          pin: pin,
          enableBiometrics: true,
        );
        setState(() => _isAppLockEnabled = true);
      }
    } else {
      await widget.authService.disableAppLock();
      setState(() => _isAppLockEnabled = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeName = _prefs.themeMode == 'system'
        ? 'System Default'
        : _prefs.themeMode == 'light'
        ? 'Light'
        : 'Dark (Obsidian)';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else if (widget.onBack != null) {
          widget.onBack!();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Back to Notes',
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else if (widget.onBack != null) {
                widget.onBack!();
              }
            },
          ),
          title: const Text('Settings'),
        ),
        bottomNavigationBar: widget.bottomNavigationBar,
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildSectionHeader('Appearance & Display'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.palette_outlined),
                    title: const Text('Theme'),
                    subtitle: Text(themeName),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                    ),
                    onTap: _showThemeDialog,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.grid_view_rounded),
                    title: const Text('Default View Layout'),
                    subtitle: Text(
                      _prefs.viewMode == NoteViewMode.grid
                          ? 'Grid View'
                          : 'List View',
                    ),
                    trailing: Switch(
                      value: _prefs.viewMode == NoteViewMode.grid,
                      onChanged: (isGrid) {
                        _prefs.setViewMode(
                          isGrid ? NoteViewMode.grid : NoteViewMode.list,
                        );
                        setState(() {});
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            _buildSectionHeader('Security & Vault'),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.fingerprint_rounded),
                    title: const Text('App Lock (PIN & Biometrics)'),
                    subtitle: const Text(
                      'Require authentication when opening or resuming app',
                    ),
                    value: _isAppLockEnabled,
                    onChanged: _toggleAppLock,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.security_rounded),
                    title: const Text('Privacy Shield in Recents'),
                    subtitle: const Text(
                      'Masks app content in Android task switcher and blocks screenshots',
                    ),
                    value: _prefs.isPrivacyScreenEnabled,
                    onChanged: (val) async {
                      await _prefs.setPrivacyScreenEnabled(val);
                      await SecurityService.setFlagSecure(val);
                      setState(() {});
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.shield_rounded),
                    title: const Text('Protected Vault'),
                    subtitle: const Text(
                      'Zero-knowledge AES-256 encrypted notes',
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => VaultScreen(
                            vaultService: widget.vaultService,
                            authService: widget.authService,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            _buildSectionHeader('Data Management'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.backup_outlined),
                    title: const Text('Full Backup & Restore'),
                    subtitle: const Text(
                      'Create verified ZIP archives with attachments',
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const BackupRestoreScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.import_export_rounded),
                    title: const Text('Import & Export'),
                    subtitle: const Text(
                      'Markdown (.md), plain text, and ZIP collections',
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const ImportExportScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.storage_outlined),
                    title: const Text('Storage Footprint'),
                    subtitle: const Text(
                      'View database and attachment disk usage',
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const StorageUsageScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.manage_search_rounded),
                    title: const Text('Rebuild Search Index'),
                    subtitle: const Text(
                      'Reconstruct SQLite Full-Text Search (FTS) index',
                    ),
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Rebuild Search Index?'),
                          content: const Text(
                            'This will completely repopulate SQLite Full-Text Search virtual tables from current note data.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: const Text('Rebuild'),
                            ),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Row(
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text('Rebuilding search index...'),
                              ],
                            ),
                          ),
                        );
                        await AppDatabase.instance.rebuildFtsIndex();
                        messenger.hideCurrentSnackBar();
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Search index successfully rebuilt.'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            _buildSectionHeader('About & Privacy'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.verified_user_outlined),
                    title: const Text('Privacy Architecture'),
                    subtitle: const Text(
                      'No tracking, zero telemetry, local-only statement',
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const PrivacyScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: const Text('About Project Notes'),
                    subtitle: const Text('Version, licenses, and architecture'),
                    trailing: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const AboutScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.8,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
