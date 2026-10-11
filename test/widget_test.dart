import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:project_notes/app/app.dart';
import 'package:project_notes/core/security/auth_service.dart';
import 'package:project_notes/core/security/vault_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('ProjectNotesApp smoke test renders home dashboard', (
    WidgetTester tester,
  ) async {
    final vaultService = VaultService();
    final authService = AuthService();

    await tester.pumpWidget(
      ProjectNotesApp(vaultService: vaultService, authService: authService),
    );

    // Pump frames to complete initialization
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    // Verify main components render
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
