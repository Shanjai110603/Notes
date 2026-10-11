import 'package:flutter/material.dart';
import 'app/app.dart';
import 'core/database/app_database.dart';
import 'core/security/auth_service.dart';
import 'core/security/vault_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize SQLite persistence & FTS engine
  try {
    await AppDatabase.instance.database;
  } catch (e) {
    debugPrint('Database startup initialization note: $e');
  }

  final vaultService = VaultService();
  final authService = AuthService();

  runApp(ProjectNotesApp(vaultService: vaultService, authService: authService));
}
