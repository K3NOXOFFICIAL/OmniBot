import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/pages/agent/agent_config_page.dart';
import 'package:ui/features/home/pages/agent/agent_mode_setting_page.dart';
import 'package:ui/services/agent_runtime_service.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/widgets/agent_brand_icon.dart';

const _channel = MethodChannel('cn.com.omnimind.bot/AgentRuntime');

Map<String, Object?> _agent(String id, String name, {String? base}) => {
  'id': id,
  'name': name,
  'command': 'claude-agent-acp',
  'builtIn': base == null,
  'enabled': true,
  'installed': true,
  'status': 'online',
  'managedAdapter': true,
  'duplicable': true,
  'ownLoginAvailable': true,
  'baseHarnessId': base,
  'configurationAvailable': true,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  var agents = <Map<String, Object?>>[];

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    calls.clear();
    agents = [
      _agent('claude-code-acp', 'Claude Code'),
      _agent('setup-1', 'Work', base: 'claude-code-acp'),
    ];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          final args = (call.arguments as Map?) ?? const {};
          switch (call.method) {
            case 'agent/duplicate':
              agents.add(_agent('setup-2', 'Copy', base: 'claude-code-acp'));
              return {
                'agent': agents.last,
                'catalog': {'agents': agents},
              };
            case 'agent/ownLogin':
              agents.firstWhere(
                (agent) => agent['id'] == args['agentId'],
              )['ownLogin'] = args['enabled'];
            case 'agent/delete':
              agents.removeWhere((agent) => agent['id'] == args['agentId']);
            case 'agent/config/read':
              return {
                'agentId': args['agentId'],
                'kind': 'json',
                'path': '~/.omnibot/agent-setups/setup-1/settings.json',
                'content': '{}',
              };
          }
          return {'agents': agents};
        });
  });

  Future<void> pump(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(1200, 3000);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(locale: const Locale('en'), home: page),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('list duplicates and deletes setups', (tester) async {
    await pump(tester, const AgentModeSettingPage());
    await tester.tap(find.byKey(const Key('agent-more-claude-code-acp')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agent-delete-claude-code-acp')), findsNothing);
    await tester.tap(find.byKey(const Key('agent-duplicate-claude-code-acp')));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agent-more-setup-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agent-rename-setup-1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('agent-delete-setup-1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('config folder'), findsOneWidget);
    await tester.tap(find.byKey(const Key('agent-delete-confirm-setup-1')));
    await tester.pumpAndSettle();
    expect(find.text('Work'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('signing in with Claude drops the shared Provider', (
    tester,
  ) async {
    await pump(tester, const AgentConfigPage(agentId: 'setup-1'));
    const selector = Key('agent-shared-provider-model-selector');
    expect(find.byKey(selector), findsOneWidget);

    await tester.tap(find.byKey(const Key('agent-config-own-login')));
    await tester.pumpAndSettle();
    final call = calls.singleWhere((call) => call.method == 'agent/ownLogin');
    expect(call.arguments, {'agentId': 'setup-1', 'enabled': true});
    expect(find.byKey(selector), findsNothing);
    expect(agentUsesOwnLogin('setup-1'), isTrue);
    expect(agentUsesOwnLogin('claude-code-acp'), isFalse);

    await tester.tap(find.byKey(const Key('agent-config-shared-provider')));
    await tester.pumpAndSettle();
    expect(find.byKey(selector), findsOneWidget);
    expect(agentUsesOwnLogin('setup-1'), isFalse);
  });

  testWidgets('a setup opens its own harness config editor', (tester) async {
    await pump(tester, const AgentConfigPage(agentId: 'setup-1'));
    final read = calls.singleWhere(
      (call) => call.method == 'agent/config/read',
    );
    expect((read.arguments as Map)['agentId'], 'setup-1');
    expect(find.textContaining('agent-setups/setup-1'), findsWidgets);
    expect(find.byKey(const Key('agent-config-rename')), findsOneWidget);
  });

  test(
    'setups share the brand of their harness and uninstall explains why',
    () {
      AcpAgentCatalog.fromMap({'agents': agents});
      expect(AgentBrandIcon.hasKnownBrand('setup-1'), isTrue);
      expect(AgentBrandIcon.hasKnownBrand('setup-unknown'), isFalse);
      expect(
        formatAgentRuntimeErrorForUser(
          PlatformException(
            code: 'agent_error',
            details: const {'failureKind': 'agent_uninstall_in_use'},
          ),
          english: true,
        ),
        contains('Delete those setups first'),
      );
    },
  );
}
