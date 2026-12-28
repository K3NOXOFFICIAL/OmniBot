import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/features/home/pages/settings/advanced_diagnostics_block.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/performance_overlay_service.dart';
import 'package:ui/services/runtime_tunables_service.dart';

RuntimeTunable _tunable(String key, int value, {bool changed = true}) =>
    RuntimeTunable.fromMap({
      'key': key,
      'type': 'int',
      'group': 'g',
      'unit': '',
      'applies': 'live',
      'value': value,
      'default': 0,
      'min': 0,
      'max': 99,
      'changed': changed,
      'choices': <int>[],
    });

const _secrets = [
  'sk-SECRET-KEY',
  'https://private.example/hook',
  'Authorization: Bearer abc',
  'my-secret-command',
  '--token=hunter2',
  'HOME_API_TOKEN',
  'connect ECONNREFUSED 10.0.0.5',
  'Private Agent Name',
  'message: hello there',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  String? clipboard;

  setUp(() {
    clipboard = null;
    performanceOverlayNotifier.value = false;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(
      const MethodChannel('device_info'),
      (call) async => {
        'versionName': '1.2.3',
        'versionCode': 99,
        'secret': _secrets[0],
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('cn.com.omnimind.bot/AgentRuntime'),
      (call) async => {
        'agents': [
          {
            'id': 'codex',
            'name': 'Codex',
            'command': _secrets[3],
            'arguments': [_secrets[4]],
            'environment': {_secrets[5]: _secrets[0]},
            'description': _secrets[1],
            'builtIn': true,
            'lastCheckError': _secrets[6],
            'packageVersion': {
              'installedVersion': '0.9.1',
              'error': _secrets[6],
            },
          },
          {
            'id': 'custom-1',
            'name': _secrets[7],
            'command': _secrets[3],
            'arguments': [_secrets[4]],
            'description': _secrets[8],
            'lastCheckError': _secrets[6],
          },
        ],
      },
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    messenger.setMockMethodCallHandler(
      const MethodChannel('device_info'),
      null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('cn.com.omnimind.bot/AgentRuntime'),
      null,
    );
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: GoRouterManager.rootNavigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AdvancedDiagnosticsBlock(
            tunables: [
              _tunable('retries', 4),
              _tunable('start', 7, changed: false),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('copies only allowlisted fields and no secrets', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('diagnostics-copy')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));

    final text = clipboard!;
    expect(text, contains('App version: 1.2.3'));
    expect(text, contains('Build mode: debug'));
    expect(text, contains('- codex: 0.9.1'));
    expect(text, contains('Custom agents: 1'));
    expect(text, contains('- retries: 4'));
    expect(text, isNot(contains('start')));
    for (final secret in _secrets) {
      expect(text, isNot(contains(secret)));
    }
    expect(text, isNot(contains('99')));
    expect(find.text('Diagnostics copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('performance overlay switch turns the notifier on and off', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('diagnostics-overlay')));
    await tester.pumpAndSettle();
    expect(performanceOverlayNotifier.value, isTrue);
    await tester.tap(find.byKey(const ValueKey('diagnostics-overlay')));
    await tester.pumpAndSettle();
    expect(performanceOverlayNotifier.value, isFalse);
  });
}
