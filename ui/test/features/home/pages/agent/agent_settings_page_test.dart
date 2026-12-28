import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/agent/agent_settings_catalog.dart';
import 'package:ui/features/home/pages/agent/agent_settings_page.dart';
import 'package:ui/services/agent_runtime_service.dart';
import 'package:ui/widgets/settings_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const agentRuntimeChannel = MethodChannel('cn.com.omnimind.bot/AgentRuntime');
  late String kind;
  late String content;
  late List<Map<Object?, Object?>> writes;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    kind = 'json';
    content = '{}';
    writes = [];
    messenger.setMockMethodCallHandler(agentRuntimeChannel, (call) async {
      if (call.method == 'agent/config/write') {
        writes.add(call.arguments as Map<Object?, Object?>);
      }
      return {'kind': kind, 'content': content, 'revision': 1};
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(agentRuntimeChannel, null));

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: AgentSettingsPage(agentId: 'claude-copy')),
    );
    await tester.pumpAndSettle();
  }

  Finder inRow(String key, Type type) => find.descendant(
    of: find.byKey(Key('agent-setting-$key')),
    matching: find.byType(type),
  );

  testWidgets('a switch writes only its own key', (tester) async {
    await pump(tester);
    expect(writes, isEmpty);
    await tester.tap(inRow('autoCompactEnabled', OmniSettingsSwitch));
    await tester.pumpAndSettle();
    expect(writes.single, {
      'agentId': 'claude-copy',
      'settingPath': ['autoCompactEnabled'],
      'settingValue': false,
    });
  });

  testWidgets('a value that weakens protection needs a confirmation', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(inRow('disableAllHooks', OmniSettingsSwitch));
    await tester.pumpAndSettle();
    expect(find.text('Weaken protection?'), findsOneWidget);
    expect(find.textContaining('block dangerous actions'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(writes, isEmpty);

    await tester.tap(inRow('disableAllHooks', OmniSettingsSwitch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change anyway'));
    await tester.pumpAndSettle();
    expect(writes.single['settingValue'], true);
  });

  testWidgets('a reset that weakens protection is confirmed too', (
    tester,
  ) async {
    content = '{"sandbox": {"enabled": true}}';
    await pump(tester);
    await tester.tap(
      find.byKey(const Key('agent-setting-reset-sandbox.enabled')),
    );
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    await tester.tap(find.text('Change anyway'));
    await tester.pumpAndSettle();
    expect(writes.single['settingPath'], ['sandbox', 'enabled']);
    expect(writes.single['settingValue'], isNull);
  });

  testWidgets('a number below its minimum cannot be saved', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('agent-setting-cleanupPeriodDays')));
    await tester.pumpAndSettle();
    final save = find.byKey(const Key('agent-setting-save'));
    await tester.enterText(find.byKey(const Key('agent-setting-entry')), '0');
    await tester.pump();
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.byKey(const Key('agent-setting-entry')), '7');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(writes.single['settingValue'], 7);
  });

  testWidgets('a broken file offers the raw editor and no rows', (
    tester,
  ) async {
    content = '{"env": "hunter2"';
    await pump(tester);
    expect(find.byKey(const Key('agent-settings-raw')), findsOneWidget);
    expect(find.byType(OmniSettingsSwitch), findsNothing);
    expect(find.textContaining('hunter2'), findsNothing);
  });

  testWidgets('environment values are never shown', (tester) async {
    content = '{"env": {"TOKEN": "hunter2"}, "language": "german"}';
    await pump(tester);
    expect(find.text('german'), findsOneWidget);
    expect(find.text('Set'), findsOneWidget);
    expect(find.textContaining('hunter2'), findsNothing);
    expect(find.textContaining('TOKEN'), findsNothing);
  });

  test('every catalogue entry is complete', () {
    final settings = [
      for (final group in agentSettingsForKind('json')!.groups)
        ...group.settings,
    ];
    expect(hasAgentSettings('claude'), isFalse);
    expect(hasAgentSettings('claude-code-acp'), isTrue);
    expect(settings.map((s) => s.key).toSet(), hasLength(settings.length));
    for (final setting in settings) {
      expect(
        setting.type == AgentSettingType.choice,
        setting.choices.isNotEmpty,
        reason: setting.key,
      );
      expect(
        setting.defaultValue == null || setting.accepts(setting.defaultValue),
        isTrue,
        reason: setting.key,
      );
    }
    final mode = settings.firstWhere((s) => s.key == 'permissions.defaultMode');
    expect(mode.riskOf(null, 'bypassPermissions'), isNotNull);
    expect(mode.riskOf('bypassPermissions', null), isNull);
  });
}
