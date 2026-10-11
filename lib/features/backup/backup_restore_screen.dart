import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/widgets/confirm_dialog.dart';
import 'backup_service.dart';

/// Screen managing local full-library backup creation and verified restorations.
class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  final BackupService _backupService = BackupService();
  bool _isProcessing = false;
  String? _statusMessage;
  File? _lastCreatedBackup;

  Future<void> _createBackup() async {
    final passController = TextEditingController();
    bool shouldEncrypt = false;

    final shouldProceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Create Full Library Backup'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Exports notes, checklists, tags, folders, and media attachments into a standalone ZIP file.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Encrypt with AES-256',
                  style: TextStyle(fontSize: 14),
                ),
                subtitle: const Text(
                  'Protect database records with a master passphrase',
                  style: TextStyle(fontSize: 12),
                ),
                value: shouldEncrypt,
                onChanged: (val) => setDialogState(() => shouldEncrypt = val),
              ),
              if (shouldEncrypt) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: passController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Backup Passphrase',
                    prefixIcon: Icon(Icons.key_rounded),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (shouldEncrypt && passController.text.trim().isEmpty) {
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Create Backup'),
            ),
          ],
        ),
      ),
    );

    if (shouldProceed != true) return;
    final chosenPassphrase = shouldEncrypt ? passController.text.trim() : null;

    setState(() {
      _isProcessing = true;
      _statusMessage =
          'Exporting database, hashing records, and compressing attachments...';
    });

    try {
      final file = await _backupService.createBackup(
        passphrase: chosenPassphrase,
      );
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _lastCreatedBackup = file;
          _statusMessage =
              'Backup created successfully!${chosenPassphrase != null ? ' (AES-256 Encrypted)' : ''}\nLocation: ${file.path}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _statusMessage = 'Backup failed: $e';
        });
      }
    }
  }

  Future<void> _restoreBackup() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );

    if (file == null || file.path == null) return;
    if (!mounted) return;

    final isEncrypted = await _backupService.isBackupEncrypted(file.path!);
    String? enteredPassphrase;

    if (isEncrypted) {
      if (!mounted) return;
      final passController = TextEditingController();
      final gotPass = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.lock_outline, color: Colors.amber),
              SizedBox(width: 8),
              Text('Encrypted Backup'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This backup archive is encrypted with AES-256. Please enter its passphrase to decrypt and restore.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: passController,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Backup Passphrase',
                  prefixIcon: Icon(Icons.key_rounded),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Decrypt & Restore'),
            ),
          ],
        ),
      );

      if (gotPass != true) return;
      enteredPassphrase = passController.text.trim();
    }

    if (!mounted) return;
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Restore Backup Archive?',
      message:
          'This will restore all notes, folders, tags, and attachments from the verified backup.\nExisting records will be updated safely.',
      confirmLabel: 'Restore Archive',
    );

    if (!confirmed) return;

    setState(() {
      _isProcessing = true;
      _statusMessage = 'Verifying SHA-256 checksum and restoring records...';
    });

    try {
      final report = await _backupService.restoreBackup(
        file.path!,
        passphrase: enteredPassphrase,
      );
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _statusMessage =
              'Restoration complete!\nRestored: ${report['notes']} notes, ${report['folders']} folders, ${report['tags']} tags, ${report['attachments']} attachments.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _statusMessage = 'Restore failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.backup_rounded,
                        color: theme.colorScheme.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Full Library Backup',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Exports your notes, checklists, tags, folders, and media attachments into a standalone ZIP file with SHA-256 cryptographic integrity verification.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _isProcessing ? null : _createBackup,
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Create Full Backup Now'),
                  ),
                  if (_lastCreatedBackup != null) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () {
                        SharePlus.instance.share(
                          ShareParams(
                            text: 'Project Notes Backup',
                            files: [XFile(_lastCreatedBackup!.path)],
                          ),
                        );
                      },
                      icon: const Icon(Icons.share_rounded),
                      label: const Text('Share / Save Backup File'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.restore_page_rounded,
                        color: theme.colorScheme.secondary,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Restore from Backup',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Select a verified backup archive (.zip). The app verifies record checksums before safely writing to disk to prevent corrupted data.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.tonalIcon(
                    onPressed: _isProcessing ? null : _restoreBackup,
                    icon: const Icon(Icons.upload_file_rounded),
                    label: const Text('Select Backup Archive to Restore'),
                  ),
                ],
              ),
            ),
          ),
          if (_isProcessing) ...[
            const SizedBox(height: 32),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_statusMessage != null) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: theme.colorScheme.outline.withAlpha(50),
                ),
              ),
              child: Text(
                _statusMessage!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
