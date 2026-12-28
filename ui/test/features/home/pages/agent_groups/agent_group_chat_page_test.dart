import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/features/home/router_config.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/models/conversation_thread_target.dart';
import 'package:ui/services/agent_group_service.dart';
import 'package:ui/widgets/agent_brand_icon.dart';
import 'package:ui/widgets/omnibot_markdown_body.dart';

/// Stands in for the native ledger.
class _Ledger {
  String state = 'idle';
  Object? activeMemberId;
  List<Map<String, Object?>> members = [
    _member(1, 'claude-code', 'Builder'),
    _member(2, 'codex', 'Reviewer'),
    _member(3, 'codex', 'Tester'),
  ];
  List<Map<String, Object?>> messages = [];
  final failing = <String>{};
  String failureCode = 'db';
  final calls = <MethodCall>[];

  static Map<String, Object?> _member(int id, String agentId, String name) => {
    'id': id,
    'conversationId': 40 + id,
    'agentId': agentId,
    'displayName': name,
    'position': id,
  };

  void add(int seq, String text, {Object? author, String state = 'done'}) =>
      messages.add({
        'id': 100 + seq,
        'seq': seq,
        'authorMemberId': author,
        'text': text,
        'state': state,
      });

  Map<String, Object?> get group => {
    'id': 7,
    'title': 'Release crew',
    'maxTurns': 8,
    'turnsUsed': 2,
    'state': state,
    'activeMemberId': activeMemberId,
    'members': members,
  };

  Object? answer(MethodCall call) {
    calls.add(call);
    if (failing.contains(call.method))
      throw PlatformException(code: failureCode);
    final arguments = call.arguments as Map?;
    switch (call.method) {
      case 'listGroups':
        return [group];
      case 'getGroup':
        return group;
      case 'listMessages':
        final before = arguments!['beforeSeq'] as int?;
        final page = messages
            .where((m) => before == null || (m['seq']! as int) < before)
            .toList();
        final limit = arguments['limit']! as int;
        return page.sublist(page.length > limit ? page.length - limit : 0);
      default:
        return null;
    }
  }

  Iterable<Object?> argumentsOf(String method) =>
      calls.where((call) => call.method == method).map((c) => c.arguments);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _Ledger ledger;
  Object? openedChat;

  setUp(() {
    ledger = _Ledger();
    openedChat = null;
    messenger.setMockMethodCallHandler(
      AgentGroupService.channel,
      (call) async => ledger.answer(call),
    );
  });
  tearDown(
    () => messenger.setMockMethodCallHandler(AgentGroupService.channel, null),
  );

  Future<void> groupChanged(Object groupId) => messenger.handlePlatformMessage(
    AgentGroupService.channel.name,
    AgentGroupService.channel.codec.encodeMethodCall(
      MethodCall('groupChanged', {'groupId': groupId}),
    ),
    (_) {},
  );

  Future<void> open(
    WidgetTester tester, {
    String location = '/home/agent_groups/chat/7',
  }) async {
    final router = GoRouter(
      navigatorKey: GoRouterManager.rootNavigatorKey,
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/home/chat',
          builder: (context, state) {
            openedChat = state.extra;
            return const Scaffold(body: Text('member conversation'));
          },
        ),
        ...homeRoutes.where((route) => route.path != '/home/chat'),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMemberMenu(WidgetTester tester, String name) async {
    await tester.tap(find.widgetWithText(ActionChip, name));
    await tester.pumpAndSettle();
  }

  testWidgets('a list row opens its chat with the original id', (tester) async {
    await open(tester, location: '/home/agent_groups');
    await tester.tap(find.text('Release crew'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    expect(ledger.argumentsOf('getGroup'), [
      {'groupId': 7},
    ]);
  });

  testWidgets('messages show their author, agent icon and markdown', (
    tester,
  ) async {
    ledger
      ..add(1, 'please review')
      ..add(2, 'looks **good**', author: 2)
      ..add(3, '', author: 1, state: 'passed')
      ..add(4, '', author: 1, state: 'failed')
      ..add(5, 'gone', author: 99);
    await open(tester);

    expect(find.text('You'), findsOneWidget);
    expect(find.text('please review'), findsOneWidget);
    final tile = find.byKey(const ValueKey<Object>(102));
    expect(
      find.descendant(of: tile, matching: find.text('Reviewer')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<AgentBrandIcon>(
            find.descendant(of: tile, matching: find.byType(AgentBrandIcon)),
          )
          .agentId,
      'codex',
    );
    expect(
      find.descendant(of: tile, matching: find.byType(OmnibotMarkdownBody)),
      findsOneWidget,
    );
    expect(find.text('Builder had nothing to add'), findsOneWidget);
    expect(find.text('This message failed.'), findsOneWidget);
    expect(find.text('Former member'), findsOneWidget);
  });

  testWidgets('@ suggests unmuted members and the mention is sent', (
    tester,
  ) async {
    ledger.members[2]['muted'] = true;
    await open(tester);

    await tester.enterText(find.byType(TextField), 'ask @');
    await tester.pump();
    expect(find.byKey(const ValueKey('mention-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('mention-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('mention-3')), findsNothing);

    await tester.enterText(find.byType(TextField), 'ask @rev');
    await tester.pump();
    expect(find.byKey(const ValueKey('mention-1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('mention-2')));
    await tester.pump();
    expect(find.byKey(const ValueKey('mention-2')), findsNothing);

    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(ledger.argumentsOf('sendMessage'), [
      {'groupId': 7, 'text': 'ask @Reviewer'},
    ]);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('a refused message stays in the composer', (tester) async {
    ledger.failing.add('sendMessage');
    await open(tester);
    await tester.enterText(find.byType(TextField), 'hello');
    await tester.tap(find.byTooltip('Send'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text('hello'), findsOneWidget);
  });

  testWidgets('a running group names the member and can be stopped', (
    tester,
  ) async {
    ledger
      ..state = 'running'
      ..activeMemberId = 1;
    await open(tester);

    expect(find.text('Builder is answering'), findsOneWidget);
    expect(find.text('2 of 8 turns'), findsOneWidget);
    expect(find.text('Resume'), findsNothing);
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(ledger.argumentsOf('stop'), [
      {'groupId': 7},
    ]);
  });

  testWidgets('a paused group can be resumed and then shows as running', (
    tester,
  ) async {
    ledger.state = 'paused';
    await open(tester);
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('Stop'), findsNothing);

    ledger.state = 'running';
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(ledger.argumentsOf('resume'), hasLength(1));
    expect(find.text('Resume'), findsNothing);
    expect(find.text('Stop'), findsOneWidget);
  });

  testWidgets('a pause for personal data names the reason beside Resume', (
    tester,
  ) async {
    ledger
      ..state = 'waiting_consent'
      ..activeMemberId = 2;
    await open(tester);
    expect(find.textContaining('Reviewer, a different agent'), findsOneWidget);
    expect(find.textContaining('personal data'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(ledger.argumentsOf('resume'), hasLength(1));
  });

  testWidgets('a message to muted members only explains the refusal', (
    tester,
  ) async {
    ledger
      ..failing.add('sendMessage')
      ..failureCode = 'NOBODY_ANSWERS';
    await open(tester);
    await tester.enterText(find.byType(TextField), '@Tester go');
    await tester.tap(find.byTooltip('Send'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('is muted'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('the approval banner opens the member conversation', (
    tester,
  ) async {
    ledger
      ..state = 'waiting_approval'
      ..activeMemberId = 2;
    await open(tester);

    expect(find.text('Reviewer waits for your approval'), findsOneWidget);
    await tester.tap(find.text('Open conversation'));
    await tester.pumpAndSettle();
    expect(find.text('member conversation'), findsOneWidget);
    expect(
      openedChat,
      const ConversationThreadTarget.existing(
        conversationId: 42,
        agentId: 'codex',
      ),
    );
  });

  testWidgets('scrolling up pages older messages in and keeps them', (
    tester,
  ) async {
    for (var seq = 1; seq <= 40; seq++) {
      ledger.add(seq, 'message $seq');
    }
    await open(tester);
    expect(ledger.argumentsOf('listMessages'), [
      {'groupId': 7, 'limit': 30},
    ]);

    await tester.scrollUntilVisible(
      find.text('message 1'),
      400,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 100,
    );
    await tester.pumpAndSettle();
    expect(ledger.argumentsOf('listMessages').skip(1), [
      {'groupId': 7, 'beforeSeq': 11, 'limit': 30},
    ]);

    ledger.add(41, 'message 41');
    await groupChanged(7);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('message 1'), findsOneWidget);
  });

  testWidgets('a burst of changes causes one new read', (tester) async {
    await open(tester);
    expect(ledger.argumentsOf('getGroup'), hasLength(1));

    ledger.add(1, 'fresh', author: 1);
    for (var i = 0; i < 5; i++) {
      await groupChanged(7);
    }
    await groupChanged(8);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(ledger.argumentsOf('getGroup'), hasLength(2));
    expect(find.text('fresh', findRichText: true), findsWidgets);

    await groupChanged(8);
    await tester.pump(const Duration(milliseconds: 200));
    expect(ledger.argumentsOf('getGroup'), hasLength(2));
  });

  testWidgets('the member menu mutes, renames and removes', (tester) async {
    await open(tester);
    await openMemberMenu(tester, 'Builder');
    await tester.tap(find.text('Mute'));
    await tester.pumpAndSettle();

    await openMemberMenu(tester, 'Builder');
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Maker');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(ledger.argumentsOf('updateMember'), [
      {'memberId': 1, 'muted': true},
      {'memberId': 1, 'displayName': 'Maker'},
    ]);

    await openMemberMenu(tester, 'Tester');
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.textContaining('conversation is archived'), findsOneWidget);
    expect(ledger.argumentsOf('removeMember'), isEmpty);
    await tester.tap(find.text('Remove').last);
    await tester.pumpAndSettle();
    expect(ledger.argumentsOf('removeMember'), [
      {'memberId': 3},
    ]);
  });

  testWidgets('the edit button opens the group form', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Edit group'));
    await tester.pumpAndSettle();
    expect(find.text('Edit group'), findsOneWidget);
  });

  testWidgets('deleting asks first, then returns to the list', (tester) async {
    await open(tester, location: '/home/agent_groups');
    await tester.tap(find.text('Release crew'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete group'));
    await tester.pumpAndSettle();
    expect(find.textContaining('conversations are archived'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(ledger.argumentsOf('deleteGroup'), isEmpty);

    await tester.tap(find.byTooltip('Delete group'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete group').last);
    await tester.pumpAndSettle();
    expect(ledger.argumentsOf('deleteGroup'), hasLength(1));
    expect(find.text('Group chats'), findsOneWidget);
    expect(ledger.argumentsOf('listGroups'), hasLength(2));
  });
}
