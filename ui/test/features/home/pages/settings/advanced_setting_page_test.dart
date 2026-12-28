import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/features/home/pages/settings/advanced_setting_page.dart';
import 'package:ui/features/home/pages/settings/settings_page.dart';
import 'package:ui/features/home/router_config.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/runtime_tunables_service.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/widgets/omni_slider.dart';
import 'package:ui/widgets/settings_ui.dart';

Map<String, Object?> _row(
  String key, {
  String type = 'int',
  String group = 'model',
  required int value,
  required int min,
  required int max,
  List<int> choices = const [],
  String unit = '',
  String applies = 'live',
}) => {
  'key': key,
  'type': type,
  'group': group,
  'groupTitle': {'zh': '组$group', 'en': 'Group $group'},
  'title': {'zh': '标题$key', 'en': 'Title $key'},
  'description': {'zh': '说明$key', 'en': 'Effect of $key'},
  'value': value,
  'default': value,
  'changed': false,
  'min': min,
  'max': max,
  'choices': choices,
  'unit': unit,
  'applies': applies,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<Map<String, Object?>> rows;
  late List<MethodCall> writes;
  String? failWith;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    writes = [];
    failWith = null;
    rows = [
      _row('retries', value: 2, min: 0, max: 5),
      _row(
        'start',
        group: 'agents',
        value: 90,
        min: 15,
        max: 600,
        unit: 's',
        applies: 'agent_restart',
      ),
      _row(
        'page',
        type: 'choice',
        group: 'tools',
        value: 8,
        min: 0,
        max: 1,
        choices: [4, 8],
        applies: 'next_turn',
      ),
      // No native tunable is a switch yet: a new one must render unaided.
      _row('flag', type: 'bool', group: 'new', value: 0, min: 0, max: 1),
    ];
    messenger.setMockMethodCallHandler(RuntimeTunablesService.channel, (
      call,
    ) async {
      if (failWith != null) throw PlatformException(code: failWith!);
      if (call.method == 'getTunables') return rows;
      writes.add(call);
      final key = (call.arguments as Map)['key'];
      for (final row in rows) {
        if (key != null && row['key'] != key) continue;
        var next = row['default'] as int;
        if (call.method == 'setTunable') {
          final value = (call.arguments as Map)['value'] as Object;
          next = value is bool ? (value ? 1 : 0) : value as int;
          if (row['type'] == 'int') {
            next = next.clamp(row['min'] as int, row['max'] as int);
          }
        }
        row['value'] = next;
        row['changed'] = next != row['default'];
        if (call.method == 'setTunable') return row;
      }
      return rows;
    });
  });

  tearDown(
    () => messenger.setMockMethodCallHandler(
      RuntimeTunablesService.channel,
      null,
    ),
  );

  Future<void> pump(
    WidgetTester tester, {
    Widget page = const AdvancedSettingPage(),
    String locale = 'en',
  }) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        // Toasts show on the root navigator.
        navigatorKey: GoRouterManager.rootNavigatorKey,
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: page,
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder row(String key) => find.byKey(ValueKey('tunable-$key'));
  Finder inRow(String key, Finder finder) =>
      find.descendant(of: row(key), matching: finder);

  Future<void> enter(WidgetTester tester, String key, String value) async {
    await tester.tap(find.text('Title $key'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      ),
      value,
    );
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  testWidgets('settings opens the advanced page', (tester) async {
    await pump(tester, page: const SettingsPage());
    expect(
      find.byKey(const ValueKey('settings-open-/home/advanced_setting')),
      findsOneWidget,
    );
    expect(
      homeRoutes.map((route) => route.path),
      contains('/home/advanced_setting'),
    );
  });

  testWidgets('renders every native row by its type', (tester) async {
    await pump(tester);

    expect(find.text('Group agents'), findsOneWidget);
    expect(find.text('Effect of start'), findsOneWidget);
    expect(inRow('start', find.text('90 s')), findsOneWidget);
    expect(
      find.text(
        'Default 90 s · Range 15–600 · Applies after the agent restarts',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Default 8 · Applies from the next message'),
      findsOneWidget,
    );
    expect(find.text('Default Off · Applies immediately'), findsOneWidget);
    expect(inRow('flag', find.byType(OmniSettingsSwitch)), findsOneWidget);
    expect(
      tester
          .widget<OmniSettingsDropdown<int>>(
            inRow('page', find.byType(OmniSettingsDropdown<int>)),
          )
          .options
          .map((option) => option.value),
      [4, 8],
    );
    expect(find.text('Reset all'), findsNothing);
  });

  testWidgets('shows the Chinese texts of the rows', (tester) async {
    await pump(tester, locale: 'zh');
    expect(find.text('标题retries'), findsOneWidget);
    expect(find.text('默认 2 · 范围 0–5 · 立即生效'), findsOneWidget);
  });

  testWidgets('search filters rows and reports no match', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'group AGENTS');
    await tester.pumpAndSettle();
    expect(row('start'), findsOneWidget);
    expect(row('retries'), findsNothing);

    await tester.enterText(find.byType(TextField), 'nothing here');
    await tester.pumpAndSettle();
    expect(find.text('No matching settings'), findsOneWidget);
  });

  testWidgets('saves an exact number, a choice and a switch', (tester) async {
    await pump(tester);
    await enter(tester, 'retries', '4');
    await settle(tester);
    expect(inRow('retries', find.text('4')), findsOneWidget);

    await tester.tap(find.text('Title flag'));
    await tester.pumpAndSettle();
    tester
        .widget<OmniSettingsDropdown<int>>(
          inRow('page', find.byType(OmniSettingsDropdown<int>)),
        )
        .onChanged!(4);
    await tester.pumpAndSettle();

    expect(writes.map((call) => call.arguments), [
      {'key': 'retries', 'value': 4},
      {'key': 'flag', 'value': true},
      {'key': 'page', 'value': 4},
    ]);
  });

  testWidgets('the slider sets the exact entry', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Title retries'));
    await tester.pumpAndSettle();
    tester.widget<OmniSlider>(find.byType(OmniSlider)).onChanged!(3.4);
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(writes.single.arguments, {'key': 'retries', 'value': 3});
  });

  testWidgets('reports a value the native side clamped', (tester) async {
    await pump(tester);
    await enter(tester, 'start', '9999');
    expect(find.text('Set to 600 s. Allowed: 15–600.'), findsOneWidget);
    await settle(tester);
    expect(inRow('start', find.text('600 s')), findsOneWidget);
  });

  testWidgets('resets one row, then all after a confirmation', (tester) async {
    for (final row in rows) {
      row['value'] = 1;
      row['changed'] = true;
    }
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('tunable-reset-retries')));
    await tester.pumpAndSettle();
    expect(inRow('retries', find.text('2')), findsOneWidget);
    expect(inRow('start', find.text('1 s')), findsOneWidget);

    await tester.tap(find.text('Reset all'));
    await tester.pumpAndSettle();
    expect(writes, hasLength(1));
    await tester.tap(find.text('Reset to default'));
    await tester.pumpAndSettle();
    expect(writes.last.method, 'resetTunables');
    expect((writes.last.arguments as Map)['key'], isNull);
    expect(inRow('start', find.text('90 s')), findsOneWidget);
    expect(find.text('Reset all'), findsNothing);
  });

  testWidgets('a failed save keeps the entry and the old value', (
    tester,
  ) async {
    await pump(tester);
    failWith = 'TUNABLE_STORE_FAILED';
    await enter(tester, 'retries', '4');
    expect(find.text('Failed to save settings'), findsWidgets);
    expect(find.text('Save'), findsOneWidget);
    expect(inRow('retries', find.text('2')), findsOneWidget);
    await settle(tester);
  });

  testWidgets('a failed reset keeps the value and says so', (tester) async {
    rows.first
      ..['value'] = 4
      ..['changed'] = true;
    await pump(tester);
    failWith = 'TUNABLE_STORE_FAILED';
    await tester.tap(find.byKey(const ValueKey('tunable-reset-retries')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Failed to save settings'), findsOneWidget);
    expect(inRow('retries', find.text('4')), findsOneWidget);
    await settle(tester);
  });

  testWidgets('a failed load can be retried', (tester) async {
    failWith = 'TUNABLE_STORE_FAILED';
    await pump(tester);
    failWith = null;
    await tester.tap(find.text('Could not load. Tap to retry.'));
    await tester.pumpAndSettle();
    expect(row('retries'), findsOneWidget);
  });
}
