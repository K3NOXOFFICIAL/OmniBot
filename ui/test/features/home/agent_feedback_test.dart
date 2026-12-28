import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/message_bubble.dart';
import 'package:ui/features/home/pages/settings/agent_feedback_section.dart';
import 'package:ui/features/home/router_config.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/models/chat_message_model.dart';
import 'package:ui/services/agent_feedback_service.dart';
import 'package:ui/theme/app_theme.dart';
import 'package:go_router/go_router.dart';

void main() {
  const channel = MethodChannel('cn.com.omnimind.bot/AssistCoreEvent');
  late List<dynamic> stored;
  late bool failSave;

  setUp(() {
    stored = [];
    failSave = false;
    AgentFeedbackService.debugReset();
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (!call.method.endsWith('AgentPersonalization')) return null;
          if (call.method == 'saveAgentPersonalization') {
            if (failSave) throw PlatformException(code: 'FAILED');
            // The profile is not part of the call, so it cannot be overwritten.
            expect((call.arguments as Map).keys, ['feedback']);
            stored = jsonDecode(call.arguments['feedback'] as String) as List;
          }
          return {
            'content': jsonEncode({'feedback': stored}),
          };
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
    await tester.pumpAndSettle();
  }

  ChatMessageModel answer({int user = 2, bool finished = true}) =>
      ChatMessageModel(
        id: 'm1',
        type: 1,
        user: user,
        content: const {'text': 'Answer', 'agentId': 'codex-acp'},
        turnUsage: {
          'in': 1,
          if (finished) ...{'endedAt': 1000, 'durationMs': 10},
        },
      );
  Finder key(String value) => find.byKey(ValueKey(value));
  Map<String, dynamic> note(String id, {String text = '', String agent = ''}) =>
      {'id': id, 'rating': 'down', 'text': text, 'agentId': agent};

  testWidgets('only a finished answer can be rated', (tester) async {
    await pump(tester, MessageBubble(message: answer(finished: false)));
    expect(key('answer-feedback-up-m1'), findsNothing);
    await pump(tester, MessageBubble(message: answer(user: 1)));
    expect(key('answer-feedback-up-m1'), findsNothing);
    await pump(tester, MessageBubble(message: answer()));
    expect(key('answer-feedback-up-m1'), findsOneWidget);
    expect(key('answer-feedback-down-m1'), findsOneWidget);
  });

  testWidgets('a rating is stored once per message', (tester) async {
    await pump(tester, MessageBubble(message: answer()));
    await tester.tap(key('answer-feedback-down-m1'));
    await tester.pumpAndSettle();
    expect(stored, isEmpty);
    await tester.enterText(key('agent-feedback-text'), 'Too long');
    await tester.tap(key('agent-feedback-only-agent'));
    await tester.pumpAndSettle();
    await tester.tap(key('agent-feedback-save'));
    await tester.pumpAndSettle();
    expect(stored.single, containsPair('rating', 'down'));
    expect(stored.single, containsPair('text', 'Too long'));
    expect(stored.single, containsPair('agentId', 'codex-acp'));
    expect(key('agent-feedback-text'), findsNothing);

    await tester.tap(key('answer-feedback-up-m1'));
    await tester.pumpAndSettle();
    await tester.tap(key('agent-feedback-save'));
    await tester.pumpAndSettle();
    expect(stored.single, containsPair('rating', 'up'));
    expect(stored.single, containsPair('text', 'Too long'));
  });

  testWidgets('a failed save keeps the sheet and its text', (tester) async {
    failSave = true;
    await pump(tester, MessageBubble(message: answer()));
    await tester.tap(key('answer-feedback-up-m1'));
    await tester.pumpAndSettle();
    await tester.enterText(key('agent-feedback-text'), 'Keep me');
    await tester.tap(key('agent-feedback-save'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Keep me'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('the list edits, switches and deletes notes', (tester) async {
    stored = [note('a', text: 'First', agent: 'pi-acp'), note('b')];
    await pump(tester, const AgentFeedbackSection());
    expect(find.text('First'), findsOneWidget);
    expect(find.textContaining('not sent to agents'), findsOneWidget);

    await tester.tap(key('agent-feedback-switch-a'));
    await tester.pumpAndSettle();
    expect(stored.firstWhere((n) => n['id'] == 'a')['enabled'], isFalse);

    await tester.tap(find.text('First'));
    await tester.pumpAndSettle();
    await tester.enterText(key('agent-feedback-text'), 'Changed');
    await tester.tap(key('agent-feedback-save'));
    await tester.pumpAndSettle();
    final edited = stored.firstWhere((n) => n['id'] == 'a');
    expect(edited, containsPair('text', 'Changed'));
    expect(edited, containsPair('enabled', false));
    expect(edited, containsPair('agentId', 'pi-acp'));

    await tester.tap(find.text('Changed'));
    await tester.pumpAndSettle();
    await tester.tap(key('agent-feedback-delete'));
    await tester.pumpAndSettle();
    expect(stored.map((n) => n['id']), ['b']);
    expect(find.text('Changed'), findsNothing);
  });

  test('quick edits do not lose each other', () async {
    stored = [note('a'), note('b'), note('c')];
    await Future.wait([
      AgentFeedbackService.delete('a'),
      AgentFeedbackService.delete('b'),
    ]);
    expect(stored.map((n) => n['id']), ['c']);
  });

  test('the feedback list has a route', () {
    expect(
      homeRoutes.whereType<GoRoute>().map((route) => route.path),
      contains('/home/agent_feedback'),
    );
  });
}
