import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ui/features/home/router_config.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/models/agent_group.dart';
import 'package:ui/services/agent_group_service.dart';

Map<String, Object?> _group({
  Object id = 7,
  String title = 'Release crew',
  String state = 'idle',
}) => {
  'id': id,
  'title': title,
  'turnPolicy': 'round_robin',
  'maxTurns': 8,
  'state': state,
  'turnsUsed': 2,
  'members': [
    {'id': 2, 'agentId': 'codex', 'displayName': 'Reviewer', 'position': 1},
    {
      'id': 1,
      'conversationId': 41,
      'agentId': 'claude-code',
      'displayName': 'Builder',
      'position': 0,
    },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  void answer(Object? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(AgentGroupService.channel, (call) async {
      calls.add(call);
      return handler(call);
    });
  }

  Future<void> groupChanged(Object groupId) => messenger.handlePlatformMessage(
    AgentGroupService.channel.name,
    AgentGroupService.channel.codec.encodeMethodCall(
      MethodCall('groupChanged', {'groupId': groupId}),
    ),
    (_) {},
  );

  Future<void> openList(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: GoRouter(
          initialLocation: '/home/agent_groups',
          routes: homeRoutes,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  setUp(calls.clear);
  tearDown(
    () => messenger.setMockMethodCallHandler(AgentGroupService.channel, null),
  );

  test('parsing keeps usable records and drops those without an id', () async {
    answer(
      (_) => [
        _group(),
        {'title': 'no id'},
        'garbage',
        {'id': 'g2', 'state': 'new_state', 'members': 'garbage'},
      ],
    );

    final groups = await AgentGroupService.listGroups();

    expect(groups.map((group) => group.id), [7, 'g2']);
    expect(groups.first.turnPolicy, AgentGroupTurnPolicy.roundRobin);
    expect(groups.first.members.map((member) => member.displayName), [
      'Builder',
      'Reviewer',
    ]);
    expect(groups.first.members.first.conversationId, 41);
    expect(groups.last.state, AgentGroupState.idle);
    expect(groups.last.maxTurns, kAgentGroupDefaultMaxTurns);
    expect(groups.last.members, isEmpty);
  });

  test('messages keep a null author for the user', () async {
    answer(
      (_) => [
        {'id': 1, 'seq': 1, 'authorMemberId': null, 'text': 'hi'},
        {'id': 2, 'seq': 2, 'authorMemberId': 1, 'state': 'failed'},
        {'id': 3, 'text': 'no seq'},
      ],
    );

    final messages = await AgentGroupService.listMessages(
      7,
      beforeSeq: 9,
      limit: 30,
    );

    expect(calls.single.arguments, {'groupId': 7, 'beforeSeq': 9, 'limit': 30});
    expect(messages.map((message) => message.authorMemberId), [null, 1]);
    expect(messages.last.state, AgentGroupMessageState.failed);
  });

  test('createGroup sends the contract and omits an unset budget', () async {
    answer((_) => _group());

    await AgentGroupService.createGroup(
      title: 'Release crew',
      turnPolicy: AgentGroupTurnPolicy.roundRobin,
      maxTurns: 8,
      members: const [
        AgentGroupMemberDraft(agentId: 'codex', displayName: 'A'),
        AgentGroupMemberDraft(agentId: 'codex', displayName: 'B', role: 'r'),
      ],
    );

    expect(calls.single.arguments, {
      'title': 'Release crew',
      'turnPolicy': 'round_robin',
      'maxTurns': 8,
      'members': [
        {'agentId': 'codex', 'displayName': 'A', 'role': ''},
        {'agentId': 'codex', 'displayName': 'B', 'role': 'r'},
      ],
    });
  });

  testWidgets('lists groups with their members and state', (tester) async {
    answer((_) => [_group(state: 'waiting_approval')]);
    await openList(tester);

    expect(find.text('Group chats'), findsOneWidget);
    expect(find.text('Release crew'), findsOneWidget);
    expect(find.text('Builder, Reviewer'), findsOneWidget);
    expect(find.text('Needs approval'), findsOneWidget);
  });

  testWidgets('a burst of changes causes one new read', (tester) async {
    var title = 'Before';
    answer((_) => [_group(title: title)]);
    await openList(tester);
    expect(calls, hasLength(1));

    title = 'After';
    for (var i = 0; i < 5; i++) {
      await groupChanged(7);
    }
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();

    expect(calls, hasLength(2));
    expect(find.text('After'), findsOneWidget);
  });

  testWidgets('says so when this build has no group support', (tester) async {
    // An empty platform reply is what a channel without a handler sends.
    messenger.setMockMessageHandler(
      AgentGroupService.channel.name,
      (_) async => null,
    );
    await openList(tester);

    expect(
      find.text('Group chats are not available in this version of the app.'),
      findsOneWidget,
    );
  });

  testWidgets('a failed read can be retried', (tester) async {
    var fail = true;
    answer((_) => fail ? throw PlatformException(code: 'db') : [_group()]);
    await openList(tester);
    expect(find.text('Could not load group chats.'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Release crew'), findsOneWidget);
  });
}
