import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/mcp/remote_mcp_servers_page.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/models/remote_mcp_preset.dart';
import 'package:ui/theme/app_theme.dart';

const _remote = MethodChannel('cn.com.omnimind.bot/RemoteMcpConfig');

Widget _app() => MaterialApp(
  locale: const Locale('en'),
  theme: AppTheme.lightTheme,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: const RemoteMcpServersPage(),
);

Finder _add(String name) => find.byKey(ValueKey('mcp-preset-$name'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<Map<dynamic, dynamic>> stored;
  late List<Map<dynamic, dynamic>> upserts;

  setUp(() {
    stored = [];
    upserts = [];
    messenger.setMockMethodCallHandler(_remote, (call) async {
      switch (call.method) {
        case 'listServers':
          return stored;
        case 'upsertServer':
          final raw = Map<dynamic, dynamic>.from(call.arguments as Map);
          upserts.add(raw);
          return {...raw, 'id': raw['id'] == '' ? 'new-id' : raw['id']};
      }
      fail('unexpected call ${call.method}');
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(_remote, null));

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    // The test font is wider than the real one, so use a wide surface.
    tester.view.physicalSize = const Size(600, 1400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
  }

  testWidgets('presets are offered without saving anything', (tester) async {
    await pumpPage(tester);

    for (final preset in remoteMcpPresets) {
      expect(_add(preset.name), findsOneWidget);
    }
    expect(upserts, isEmpty);
  });

  testWidgets('one tap adds a preset disabled and stops offering it', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(_add('DeepWiki'));
    await tester.tap(_add('DeepWiki'));
    await tester.pumpAndSettle();

    expect(upserts, hasLength(1));
    expect(upserts.single['endpointUrl'], 'https://mcp.deepwiki.com/mcp');
    expect(upserts.single['transport'], 'http');
    expect(upserts.single['enabled'], isFalse);
    expect(upserts.single['bearerToken'], isEmpty);
    expect(_add('DeepWiki'), findsNothing);
    expect(find.text('https://mcp.deepwiki.com/mcp'), findsOneWidget);
    expect(_add('Context7'), findsOneWidget);
  });

  testWidgets('a service the user already configured is not offered', (
    tester,
  ) async {
    stored = [
      {
        'id': 'mine',
        'name': 'My docs',
        'endpointUrl': 'https://MCP.context7.com/mcp/',
        'enabled': true,
      },
    ];
    await pumpPage(tester);

    expect(_add('Context7'), findsNothing);
    expect(_add('GitMCP'), findsOneWidget);
  });

  testWidgets('the editor saves custom headers and the transport', (
    tester,
  ) async {
    stored = [
      {
        'id': 'mine',
        'name': 'My docs',
        'endpointUrl': 'https://example.com/events',
        'headers': {'X-Tenant': 'demo'},
        'transport': 'auto',
        'enabled': true,
      },
    ];
    await pumpPage(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('X-Tenant: demo'), findsOneWidget);

    final headers = find.byKey(const ValueKey('mcp-headers-field'));
    await tester.enterText(headers, 'X-Tenant: demo\nbroken');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Line 2 cannot be used as a header'), findsOneWidget);
    expect(upserts, isEmpty);

    await tester.enterText(headers, 'X-Api-Key: abc');
    await tester.tap(find.byKey(const ValueKey('mcp-transport-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SSE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(upserts.single['id'], 'mine');
    expect(upserts.single['headers'], {'X-Api-Key': 'abc'});
    expect(upserts.single['transport'], 'sse');
  });

  testWidgets('the editor hides a key and keeps it unless it is replaced', (
    tester,
  ) async {
    stored = [
      {
        'id': 'mine',
        'name': 'Mine',
        'endpointUrl': 'https://example.com/mcp',
        'headers': {'X-API-Key': 'demo-key-123', 'X-Tenant': 'demo'},
        'enabled': true,
      },
    ];
    await pumpPage(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.textContaining('demo-key-123'), findsNothing);
    expect(find.textContaining('X-Tenant: demo'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(upserts.single['headers'], {
      'X-API-Key': 'demo-key-123',
      'X-Tenant': 'demo',
    });
  });
}
