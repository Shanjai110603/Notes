import 'package:flutter/material.dart';
import '../../core/security/auth_service.dart';
import '../../core/security/vault_service.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/note_card.dart';
import '../editor/screens/note_editor_screen.dart';
import '../notes/models/note_model.dart';
import '../notes/repositories/notes_repository.dart';

/// Screen managing Protected Vault lifecycle: setup, unlock challenge,
/// and browsing encrypted notes.
class VaultScreen extends StatefulWidget {
  final VaultService vaultService;
  final AuthService? authService;

  const VaultScreen({super.key, required this.vaultService, this.authService});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final NotesRepository _notesRepo = NotesRepository();
  final TextEditingController _passphraseController = TextEditingController();
  final TextEditingController _confirmPassphraseController =
      TextEditingController();

  bool _isConfigured = false;
  bool _isLoading = true;
  String? _errorMessage;
  List<NoteModel> _vaultNotes = [];

  @override
  void initState() {
    super.initState();
    _checkVaultStatus();
  }

  Future<void> _checkVaultStatus() async {
    final configured = await widget.vaultService.isVaultConfigured();
    if (mounted) {
      setState(() {
        _isConfigured = configured;
        _isLoading = false;
      });
      if (widget.vaultService.isUnlocked) {
        _loadVaultNotes();
      }
    }
  }

  Future<void> _loadVaultNotes() async {
    if (widget.vaultService.isDecoyActive) {
      if (mounted) {
        setState(() {
          _vaultNotes = [];
        });
      }
      return;
    }

    final notes = await _notesRepo.getNotes(isVault: true);
    final decrypted = <NoteModel>[];
    for (final n in notes) {
      try {
        decrypted.add(widget.vaultService.decryptNote(n));
      } catch (_) {
        decrypted.add(n); // fallback display encrypted
      }
    }
    if (mounted) {
      setState(() {
        _vaultNotes = decrypted;
      });
    }
  }

  Future<void> _setupVault() async {
    final pass = _passphraseController.text;
    final confirm = _confirmPassphraseController.text;

    if (pass.length < 6) {
      setState(
        () => _errorMessage = 'Passphrase must be at least 6 characters long.',
      );
      return;
    }
    if (pass != confirm) {
      setState(() => _errorMessage = 'Passphrases do not match.');
      return;
    }

    setState(() => _isLoading = true);
    await widget.vaultService.setupVault(pass);
    _passphraseController.clear();
    _confirmPassphraseController.clear();

    await _checkVaultStatus();
  }

  Future<void> _unlockVault() async {
    final pass = _passphraseController.text;
    if (pass.isEmpty) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final success = await widget.vaultService.unlock(pass);
    if (success) {
      _passphraseController.clear();
      setState(() => _isLoading = false);
      _loadVaultNotes();
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Incorrect passphrase. Please try again.';
      });
    }
  }

  void _lockVault() {
    widget.vaultService.lock();
    setState(() {
      _vaultNotes = [];
    });
  }

  Future<void> _showChangePassphraseDialog() async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    String? localError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.password_rounded),
              SizedBox(width: 8),
              Text('Change Passphrase'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Changing your master passphrase will atomically re-key and re-encrypt all notes stored in your Protected Vault.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: currentController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Current Passphrase',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'New Passphrase',
                    prefixIcon: Icon(Icons.key_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm New Passphrase',
                    prefixIcon: Icon(Icons.key_rounded),
                  ),
                ),
                if (localError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    localError!,
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final current = currentController.text;
                final next = newController.text;
                final confirm = confirmController.text;

                if (current.isEmpty) {
                  setDialogState(
                    () => localError = 'Current passphrase is required.',
                  );
                  return;
                }
                if (next.length < 6) {
                  setDialogState(
                    () => localError =
                        'New passphrase must be at least 6 characters.',
                  );
                  return;
                }
                if (next != confirm) {
                  setDialogState(
                    () => localError = 'New passphrases do not match.',
                  );
                  return;
                }

                Navigator.of(ctx).pop();
                setState(() => _isLoading = true);
                final success = await widget.vaultService.changePassphrase(
                  oldPassword: current,
                  newPassword: next,
                  notesRepository: _notesRepo,
                );
                if (mounted) {
                  setState(() => _isLoading = false);
                  if (success) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Vault passphrase changed and all notes re-keyed successfully.',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                    _loadVaultNotes();
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Failed to change passphrase. Verify your current passphrase.',
                        ),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              child: const Text('Change'),
            ),
          ],
        ),
      ),
    );
    currentController.dispose();
    newController.dispose();
    confirmController.dispose();
  }

  Future<void> _showDecoyPasscodeDialog() async {
    final isConfigured = await widget.vaultService.isDecoyVaultConfigured();
    if (!mounted) return;

    if (isConfigured) {
      final action = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.shield_outlined, color: Colors.amber),
              SizedBox(width: 8),
              Text('Decoy Passcode Active'),
            ],
          ),
          content: const Text(
            'A secondary duress passcode is currently configured. Entering it when opening the vault unlocks into a harmless decoy empty vault.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('remove'),
              child: const Text(
                'Disable Decoy',
                style: TextStyle(color: Colors.red),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('change'),
              child: const Text('Change Passcode'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );

      if (action == 'remove') {
        await widget.vaultService.removeDecoyVault();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Decoy passcode disabled.')),
          );
        }
        return;
      } else if (action != 'change') {
        return;
      }
    }

    if (!mounted) return;
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    String? localError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.emergency_outlined, color: Colors.amber),
              SizedBox(width: 8),
              Text('Duress / Decoy Passcode'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'If coerced to open your vault, enter this passcode instead. The vault will open into an empty, decoy library without any alert.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: newController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Decoy Passcode (min 6 chars)',
                    prefixIcon: Icon(Icons.key_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm Decoy Passcode',
                    prefixIcon: Icon(Icons.key_outlined),
                  ),
                ),
                if (localError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    localError!,
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final next = newController.text;
                final confirm = confirmController.text;

                if (next.length < 6) {
                  setDialogState(
                    () => localError =
                        'Decoy passcode must be at least 6 characters.',
                  );
                  return;
                }
                if (next != confirm) {
                  setDialogState(() => localError = 'Passcodes do not match.');
                  return;
                }

                Navigator.of(ctx).pop();
                await widget.vaultService.setupDecoyVault(next);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Decoy passcode saved. Entering it at the vault lock unlocks decoy mode.',
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              },
              child: const Text('Save Decoy'),
            ),
          ],
        ),
      ),
    );
    newController.dispose();
    confirmController.dispose();
  }

  @override
  void dispose() {
    _passphraseController.dispose();
    _confirmPassphraseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // Vault is unlocked: Show protected notes
    if (widget.vaultService.isUnlocked) {
      final isDecoy = widget.vaultService.isDecoyActive;
      return Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Icon(
                Icons.lock_open_rounded,
                color: isDecoy ? Colors.amber : Colors.green,
              ),
              const SizedBox(width: 8),
              const Text('Protected Vault'),
            ],
          ),
          actions: [
            if (!isDecoy) ...[
              IconButton(
                icon: const Icon(Icons.shield_outlined),
                tooltip: 'Duress / Decoy Passcode',
                onPressed: _showDecoyPasscodeDialog,
              ),
              IconButton(
                icon: const Icon(Icons.key_rounded),
                tooltip: 'Change Passphrase',
                onPressed: _showChangePassphraseDialog,
              ),
            ],
            IconButton(
              icon: const Icon(Icons.lock_outline_rounded),
              tooltip: 'Lock Vault Now',
              onPressed: _lockVault,
            ),
          ],
        ),
        body: _vaultNotes.isEmpty
            ? EmptyState(
                icon: Icons.shield_outlined,
                title: 'Vault is Empty',
                description:
                    'Notes created here are cryptographically encrypted with AES-256 before being saved to disk.',
                actionLabel: 'Create Encrypted Note',
                onAction: () {
                  Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (context) => NoteEditorScreen(
                            vaultService: widget.vaultService,
                            initialNote: NoteModel(
                              id: '', // Will be assigned
                              title: '',
                              content: '',
                              isVault: true,
                              createdAt: DateTime.now(),
                              updatedAt: DateTime.now(),
                            ),
                          ),
                        ),
                      )
                      .then((_) => _loadVaultNotes());
                },
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _vaultNotes.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final note = _vaultNotes[index];
                  return NoteCard(
                    note: note,
                    onTap: () {
                      Navigator.of(context)
                          .push(
                            MaterialPageRoute(
                              builder: (context) => NoteEditorScreen(
                                initialNote: note,
                                vaultService: widget.vaultService,
                              ),
                            ),
                          )
                          .then((_) => _loadVaultNotes());
                    },
                  );
                },
              ),
        floatingActionButton: FloatingActionButton(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          onPressed: () {
            Navigator.of(context)
                .push(
                  MaterialPageRoute(
                    builder: (context) => NoteEditorScreen(
                      vaultService: widget.vaultService,
                      initialNote: NoteModel(
                        id: '',
                        title: '',
                        content: '',
                        isVault: true,
                        createdAt: DateTime.now(),
                        updatedAt: DateTime.now(),
                      ),
                    ),
                  ),
                )
                .then((_) => _loadVaultNotes());
          },
          tooltip: 'New Encrypted Note',
          child: const Icon(Icons.edit_note_rounded, size: 28),
        ),
      );
    }

    // Vault is not configured: First-time setup
    if (!_isConfigured) {
      return Scaffold(
        appBar: AppBar(title: const Text('Setup Protected Vault')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withAlpha(25),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.shield_rounded,
                        size: 48,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Zero-Knowledge Encrypted Vault',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Vault notes are encrypted using AES-256 authenticated encryption with PBKDF2 key derivation. Your master passphrase is never stored on disk.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _passphraseController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Create Master Passphrase',
                        prefixIcon: Icon(Icons.key_rounded),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _confirmPassphraseController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Confirm Master Passphrase',
                        prefixIcon: Icon(Icons.key_rounded),
                      ),
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: theme.colorScheme.error,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _setupVault,
                      icon: const Icon(Icons.lock_rounded),
                      label: const Text('Create Encrypted Vault'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Vault is configured but locked: Unlock screen
    return Scaffold(
      appBar: AppBar(title: const Text('Unlock Vault')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondary.withAlpha(25),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.lock_rounded,
                      size: 48,
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Enter Vault Passphrase',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _passphraseController,
                    obscureText: true,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'Passphrase',
                      prefixIcon: const Icon(Icons.key_rounded),
                      errorText: _errorMessage,
                    ),
                    onSubmitted: (_) => _unlockVault(),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _unlockVault,
                    icon: const Icon(Icons.lock_open_rounded),
                    label: const Text('Unlock Vault'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
