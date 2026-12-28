import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/pages/settings/default_agent_dropdown.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/models/conversation_model.dart';
import 'package:ui/services/default_agent_settings.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('cn.com.omnimind.bot/AgentRuntime');

  Map<String, Object?> agent(String id, String name, {bool installed = true}) =>
      {
        'id': id,
        'name': name,
        'enabled': true,
        'installed': installed,
        'status': installed ? 'online' : 'missing',
      };

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async => {
            'agents': [
              agent('xiaowan-acp', '小万'),
              agent('opencode-acp', 'OpenCode'),
              agent('codex-acp', 'Codex', installed: false),
            ],
          },
        );
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  testWidgets('offers installed agents and saves the choice', (tester) async {
    expect(DefaultAgentSettings.id, 'xiaowan-acp');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: DefaultAgentDropdown()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Omnibot'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('default-agent')));
    await tester.pumpAndSettle();
    expect(find.text('Codex'), findsNothing);
    expect(find.text('Pure chat'), findsOneWidget);
    await tester.tap(find.text('OpenCode'));
    await tester.pumpAndSettle();
    expect(DefaultAgentSettings.id, 'opencode-acp');
    expect(DefaultAgentSettings.newConversationTarget().agentId, 'opencode-acp');
    expect(find.text('OpenCode'), findsOneWidget);
  });

  test('pure chat needs no agent, an agent chat falls back', () async {
    await DefaultAgentSettings.save(DefaultAgentSettings.pureChatId);
    expect(
      DefaultAgentSettings.newConversationTarget().mode,
      ConversationMode.chatOnly,
    );
    expect(DefaultAgentSettings.agentId, 'xiaowan-acp');
  });
}
