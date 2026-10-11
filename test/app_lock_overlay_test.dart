import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:project_notes/app/app.dart';
import 'package:project_notes/core/database/app_database.dart';
import 'package:project_notes/core/database/database_migrations.dart';
import 'package:project_notes/core/database/tables.dart';
import 'package:project_notes/core/security/auth_service.dart';
import 'package:project_notes/core/security/vault_service.dart';
import 'package:project_notes/core/storage/preferences_service.dart';
import 'package:project_notes/features/editor/screens/note_editor_screen.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('App Lock Root Overlay & Vault Integration Tests (P0-4)', () {
    late Database testDb;
    late AppDatabase appDb;
    late VaultService vaultService;
    late AuthService authService;

    setUp(() async {
      PreferencesService.instance.initForTest();
      FlutterSecureStorage.setMockInitialValues({});
      testDb = await openDatabase(
        inMemoryDatabasePath,
        version: Tables.currentVersion,
        onConfigure: (db) async =>
            await db.execute('PRAGMA foreign_keys = ON;'),
        onCreate: DatabaseMigrations.onCreate,
      );
      appDb = AppDatabase.forTest(testDb);
      AppDatabase.setTestInstance(appDb);

      vaultService = VaultService();
      authService = AuthService();
    });

    tearDown(() async {
      await testDb.close();
      AppDatabase.resetInstance();
    });

    testWidgets(
      'Push a route, simulate lifecycle pause/resume, assert lock overlay is on top and vault is locked',
      (WidgetTester tester) async {
        // 1. Enable app lock with PIN '1234' and 0s timeout (immediate)
        await authService.enableAppLock(pin: '1234', enableBiometrics: false);
        await authService.setAutoLockSeconds(0);
        expect(await authService.isAppLockEnabled(), isTrue);

        // 2. Setup vault and unlock it
        await vaultService.setupVault('VaultMasterSecret123!');
        expect(vaultService.isUnlocked, isTrue);

        // 3. Launch App
        await tester.pumpWidget(
          ProjectNotesApp(vaultService: vaultService, authService: authService),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // On initial launch with app lock enabled, lock screen should be visible
        expect(find.text('App Locked'), findsOneWidget);

        // 4. Unlock with PIN '1234'
        final pinField = find.byType(TextField);
        await tester.enterText(pinField, '1234');
        await tester.pump();

        final unlockButton = find.text('Unlock');
        await tester.tap(unlockButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Assert app is unlocked and home screen is visible
        expect(find.text('App Locked'), findsNothing);

        // Re-unlock vault
        await vaultService.unlock('VaultMasterSecret123!');
        expect(vaultService.isUnlocked, isTrue);

        // 5. Push a new route on top of the Navigator (NoteEditorScreen)
        final navContext = tester.element(find.byType(Navigator));
        Navigator.of(
          navContext,
        ).push(MaterialPageRoute(builder: (_) => const NoteEditorScreen()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Verify NoteEditorScreen is rendered
        expect(find.byType(NoteEditorScreen), findsOneWidget);
        expect(find.byTooltip('Save & Back'), findsOneWidget);

        // 6. Simulate lifecycle transition: inactive -> hidden -> paused -> hidden -> inactive -> resumed
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // 7. Assert that:
        // A) The lock overlay is visible ON TOP of the pushed NoteEditorScreen!
        expect(find.text('App Locked'), findsOneWidget);

        // B) The vault has been automatically locked!
        expect(vaultService.isUnlocked, isFalse);

        // 8. Unlock again and verify NoteEditorScreen is still active underneath without route loss
        final unlockPinField = find.byWidgetPredicate(
          (w) => w is TextField && w.obscureText,
        );
        await tester.enterText(unlockPinField, '1234');
        await tester.pump();

        await tester.tap(find.text('Unlock'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('App Locked'), findsNothing);
        expect(find.byType(NoteEditorScreen), findsOneWidget);

        // Allow any internal sqflite lock timer to clear
        await tester.pump(const Duration(seconds: 10));
      },
    );
  });
}
