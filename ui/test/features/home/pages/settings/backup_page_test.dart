import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:ui/features/home/pages/settings/backup_page.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/backup_service.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/app_theme.dart';
import 'package:ui/theme/app_theme_controller.dart';
import 'package:ui/theme/app_theme_mode.dart';
import 'package:ui/theme/omni_theme_style.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const backup = MethodChannel('cn.com.omnimind.bot/Backup');
  const fileSave = MethodChannel('cn.com.omnimind.bot/file_save');
  const native = MethodChannel('cn.com.omnimind.bot/SpecialPermissionEvent');
  late Directory dir;
  late File exported;
  late List<MethodCall> calls;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('backup_page_test');
    exported = File('${dir.path}/backup');
    calls = [];
    SharedPreferences.setMockInitialValues({'theme_option': 'light'});
    await StorageService.init();
    messenger.setMockMethodCallHandler(backup, (call) async {
      calls.add(call);
      exported.writeAsStringSync('backup');
      return exported.path;
    });
  });

  tearDown(() {
    for (final channel in [backup, fileSave, native]) {
      messenger.setMockMethodCallHandler(channel, null);
    }
    dir.deleteSync(recursive: true);
  });

  Future<void> pump(WidgetTester tester, {ThemeData? theme}) async {
    tester.view.physicalSize = const Size(1200, 3000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: theme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const BackupPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('exports the checked categories without secrets by default', (
    tester,
  ) async {
    var existedWhileSaving = false;
    messenger.setMockMethodCallHandler(fileSave, (call) async {
      existedWhileSaving = exported.existsSync();
      return null; // The user closed the dialog.
    });
    await pump(tester);
    await tester.tap(find.byKey(const Key('backup-check-all')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('backup-check-mcp')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('backup-export')));
    await tester.pumpAndSettle();

    expect(calls.single.arguments, {
      'categories': ['mcp'],
      'includeSecrets': false,
      'password': null,
    });
    expect(existedWhileSaving, isTrue);
    expect(exported.existsSync(), isFalse);
  });

  for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
    testWidgets('buttons are readable on the ${theme.brightness.name} accent', (
      tester,
    ) async {
      await pump(tester, theme: theme);
      final style = tester
          .widget<FilledButton>(find.byKey(const Key('backup-export')))
          .style!;
      expect(
        contrastRatio(
          style.foregroundColor!.resolve({})!,
          style.backgroundColor!.resolve({})!,
        ),
        greaterThanOrEqualTo(4),
      );
    });
  }

  testWidgets('secrets need the same password twice', (tester) async {
    messenger.setMockMethodCallHandler(fileSave, (call) async => null);
    await pump(tester);
    await tester.tap(find.byKey(const Key('backup-include-secrets')));
    await tester.pumpAndSettle();
    final repeat = find.byKey(const Key('backup-password-repeat'));
    await tester.enterText(
      find.byKey(const Key('backup-password')),
      'long password',
    );
    await tester.enterText(repeat, 'other password');
    await tester.tap(find.byKey(const Key('backup-export')));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(calls, isEmpty);

    await tester.enterText(repeat, 'long password');
    await tester.tap(find.byKey(const Key('backup-export')));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect((calls.single.arguments as Map)['password'], 'long password');
  });

  test('a failed import still refreshes the Dart and terminal state', () async {
    MethodCall? sync;
    messenger.setMockMethodCallHandler(native, (call) async {
      sync = call;
      return null;
    });
    messenger.setMockMethodCallHandler(backup, (call) async {
      final store = SharedPreferencesStorePlatform.instance;
      await store.setValue('String', 'flutter.theme_option', 'dark');
      await store.setValue(
        'String',
        'flutter.chat_terminal_environment_variables',
        '[{"key":"A","value":"1"}]',
      );
      throw PlatformException(code: 'WRITE_FAILED');
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(appThemeModeProvider), AppThemeMode.light);

    await expectLater(
      BackupService.import(Uint8List(1), null, container),
      throwsA(isA<PlatformException>()),
    );
    expect(container.read(appThemeModeProvider), AppThemeMode.dark);
    expect((sync!.arguments as Map)['variables'], [
      {'key': 'A', 'value': '1'},
    ]);
  });
}
