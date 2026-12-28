import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ui/features/home/pages/agent_groups/agent_group_sheet.dart';
import 'package:ui/features/home/router_config.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/models/agent_group.dart';
import 'package:ui/services/agent_group_service.dart';

Map<String, Object?> _member(int id, String agentId, String name) => {
  'id': id,
  'agentId': agentId,
  'displayName': name,
  'role': '',
  'position': id,
};

Map<String, Object?> _group({List<Map<String, Object?>>? members}) => {
  'id': 7,
  'title': 'Release crew',
  'turnPolicy': 'mention',
  'maxTurns': 6,
  'tokenBudget': 5000,
  'state': 'idle',
  'members':
      members ??
      [_member(1, 'codex', 'Builder'), _member(2, 'claude', 'Reviewer')],
};

const _agents = [
  {'agentId': 'codex', 'name': 'Codex', 'eligible': true, 'reason': ''},
  {'agentId': 'claude', 'name': 'Claude', 'eligible': true, 'reason': ''},
  {
    'agentId': 'remote',
    'name': 'Remote',
    'eligible': false,
    'reason': 'Sign in first',
  },
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  Object? result;

  List<MethodCall> writes() => [
    for (final call in calls)
      if (!const {
        'listEligibleAgents',
        'listGroups',
        'getGroup',
      }.contains(call.method))
        call,
  ];

  void answer([Object? Function(MethodCall call)? handler]) {
    messenger.setMockMethodCallHandler(AgentGroupService.channel, (call) async {
      calls.add(call);
      final reply = handler?.call(call);
      if (reply != null) return reply;
      return switch (call.method) {
        'listEligibleAgents' => _agents,
        'listGroups' => [_group()],
        _ => _group(),
      };
    });
  }

  void useTallScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(500, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> openSheet(WidgetTester tester, {Object? group}) async {
    useTallScreen(tester);
    result = 'open';
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showAgentGroupSheet(
              context,
              group: AgentGroup.tryParse(group),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder agentRow(String id) => find.byKey(ValueKey('agent-group-agent-$id'));
  Finder nameField(String name) => find.widgetWithText(TextField, name);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) =>
      tap(tester, find.byKey(const ValueKey('agent-group-save')));

  Future<void> enterTitle(WidgetTester tester, String title) =>
      tester.enterText(find.byKey(const ValueKey('agent-group-title')), title);

  setUp(calls.clear);
  tearDown(
    () => messenger.setMockMethodCallHandler(AgentGroupService.channel, null),
  );

  testWidgets('creates a group with the same agent under two names', (
    tester,
  ) async {
    answer();
    await openSheet(tester);
    await enterTitle(tester, ' Crew ');
    await tap(tester, agentRow('codex'));
    await tap(tester, agentRow('codex'));
    await tester.enterText(nameField('Codex 2'), 'Reviewer');
    await tester.enterText(
      find.widgetWithText(TextField, 'Role (optional)').last,
      'checks the diff',
    );
    await tap(tester, find.text('In turn'));
    expect(find.text('The agents reply one after another.'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('agent-group-max-turns')));
    await tap(tester, find.text('3').last);
    await save(tester);

    expect(writes().single.method, 'createGroup');
    expect(writes().single.arguments, {
      'title': 'Crew',
      'turnPolicy': 'round_robin',
      'maxTurns': 3,
      'members': [
        {'agentId': 'codex', 'displayName': 'Codex', 'role': ''},
        {
          'agentId': 'codex',
          'displayName': 'Reviewer',
          'role': 'checks the diff',
        },
      ],
    });
    expect((result as AgentGroup).id, 7);
  });

  testWidgets('needs a title and two members, and says so inline', (
    tester,
  ) async {
    answer();
    await openSheet(tester);
    await tap(tester, agentRow('codex'));
    expect(find.text('Enter a group name.'), findsNothing);
    await save(tester);
    expect(find.text('Enter a group name.'), findsOneWidget);

    await enterTitle(tester, 'Crew');
    await tester.pump();
    expect(find.text('Enter a group name.'), findsNothing);
    await save(tester);
    final hint = tester.widget<Text>(find.textContaining('Pick 2 to 6'));
    final error = Theme.of(tester.element(find.textContaining('Pick 2 to 6')))
        .colorScheme
        .error;
    expect(hint.style?.color, error);
    expect(writes(), isEmpty);
    expect(result, 'open');
  });

  testWidgets('rejects empty and duplicate member names', (tester) async {
    answer();
    await openSheet(tester);
    await enterTitle(tester, 'Crew');
    await tap(tester, agentRow('codex'));
    await tap(tester, agentRow('claude'));
    await tester.enterText(nameField('Claude'), 'codex');
    await save(tester);
    expect(
      find.text('Another member already has this name.'),
      findsNWidgets(2),
    );

    await tester.enterText(nameField('codex'), ' ');
    await tester.pump();
    expect(find.text('Enter a name.'), findsOneWidget);
    await save(tester);
    expect(writes(), isEmpty);
  });

  testWidgets('stops at six members', (tester) async {
    answer();
    await openSheet(tester);
    for (var i = 0; i < 7; i++) {
      await tap(tester, agentRow('codex'));
    }
    expect(find.byTooltip('Remove member'), findsNWidgets(6));

    await tap(tester, find.byTooltip('Remove member').first);
    await tap(tester, agentRow('claude'));
    expect(find.byTooltip('Remove member'), findsNWidgets(6));
    expect(nameField('Claude'), findsOneWidget);
  });

  testWidgets('an ineligible agent shows its reason and cannot join', (
    tester,
  ) async {
    answer();
    await openSheet(tester);
    expect(find.text('Sign in first'), findsOneWidget);
    await tap(tester, agentRow('remote'));
    expect(find.byTooltip('Remove member'), findsNothing);
  });

  testWidgets('a failed agent list can be retried', (tester) async {
    var fail = true;
    answer((_) => fail ? throw PlatformException(code: 'db') : null);
    await openSheet(tester);
    expect(find.text('Could not load the agents.'), findsOneWidget);
    fail = false;
    await tap(tester, find.text('Retry'));
    expect(agentRow('codex'), findsOneWidget);
  });

  testWidgets('an edit sends only what changed', (tester) async {
    answer();
    await openSheet(tester, group: _group());
    await tester.enterText(nameField('Builder'), 'Maker');
    await tester.enterText(
      find.byKey(const ValueKey('agent-group-budget')),
      '',
    );
    await save(tester);

    expect(
      [for (final call in writes()) (call.method, call.arguments.toString())],
      [
        ('updateGroup', '{groupId: 7, tokenBudget: 0}'),
        ('updateMember', '{memberId: 1, displayName: Maker}'),
      ],
    );
    expect(result, isA<AgentGroup>());
  });

  testWidgets('an unchanged edit writes nothing', (tester) async {
    answer();
    await openSheet(tester, group: _group());
    await save(tester);
    expect(writes(), isEmpty);
    expect((result as AgentGroup).title, 'Release crew');
  });

  testWidgets('replacing a member keeps the group between 2 and 6', (
    tester,
  ) async {
    answer();
    await openSheet(tester, group: _group());
    await tap(tester, find.byTooltip('Remove member').first);
    await tap(tester, agentRow('claude'));
    await save(tester);
    expect(writes().map((call) => call.method), ['addMember', 'removeMember']);
    expect(writes().last.arguments, {'memberId': 1});

    calls.clear();
    final six = [for (var i = 1; i <= 6; i++) _member(i, 'codex', 'Member $i')];
    await openSheet(tester, group: _group(members: six));
    await tap(tester, find.byTooltip('Remove member').first);
    await tap(tester, agentRow('claude'));
    await save(tester);
    expect(writes().map((call) => call.method), ['removeMember', 'addMember']);
  });

  testWidgets('a failed create keeps the sheet and its input', (tester) async {
    var fail = true;
    answer(
      (call) => fail && call.method == 'createGroup'
          ? throw PlatformException(code: 'busy', message: 'Ledger is busy')
          : null,
    );
    await openSheet(tester);
    await enterTitle(tester, 'Crew');
    await tap(tester, agentRow('codex'));
    await tap(tester, agentRow('claude'));
    await save(tester);
    expect(find.textContaining('Ledger is busy'), findsOneWidget);
    expect(nameField('Crew'), findsOneWidget);
    expect(result, 'open');

    fail = false;
    await save(tester);
    expect(result, isA<AgentGroup>());
  });

  testWidgets('a retried edit does not repeat what native accepted', (
    tester,
  ) async {
    final ledger = [
      _member(1, 'codex', 'Builder'),
      _member(2, 'claude', 'Reviewer'),
    ];
    var fail = true;
    answer((call) {
      switch (call.method) {
        case 'addMember':
          ledger.add(_member(3, 'codex', 'Codex'));
        case 'removeMember' when fail:
          throw PlatformException(code: 'busy');
        case 'getGroup':
          return _group(members: ledger);
      }
      return null;
    });
    await openSheet(tester, group: _group());
    await tap(tester, find.byTooltip('Remove member').first);
    await tap(tester, agentRow('codex'));
    await save(tester);
    expect(find.text('Could not save the group chat.'), findsOneWidget);

    fail = false;
    calls.clear();
    await save(tester);
    expect(writes().single.method, 'removeMember');
    expect(writes().single.arguments, {'memberId': 1});
    expect(result, isA<AgentGroup>());
  });

  testWidgets('the list opens the sheet for a new and an existing group', (
    tester,
  ) async {
    useTallScreen(tester);
    answer();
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
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('New group'));
    expect(find.text('Create group'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tap(tester, find.byTooltip('Edit group'));
    expect(nameField('Builder'), findsOneWidget);
    calls.clear();
    await save(tester);
    expect(calls.map((call) => call.method), ['listGroups']);
  });
}
