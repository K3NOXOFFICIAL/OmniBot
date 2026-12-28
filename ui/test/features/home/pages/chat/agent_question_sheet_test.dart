import 'dart:async';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/chat/adapters/agent_question_form.dart';
import 'package:ui/features/home/pages/chat/services/agent_question_sheet_controller.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/cards/agent_request_card.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/theme/app_theme.dart';

const _channel = MethodChannel('cn.com.omnimind.bot/AgentRuntime');
final _sheet = find.byKey(const ValueKey('agent-question-sheet'));
final _primary = find.byKey(const ValueKey('agent-question-primary'));
final _answer = find.byKey(const ValueKey('agent-question-answer'));
Finder _option(int index) =>
    find.byKey(ValueKey('agent-question-option-$index'));
Finder _field(String name) => find.byKey(ValueKey('agent-question-text-$name'));

Map<String, dynamic> _choices(String key, List<String> values) => {
  key: [
    for (final value in values) {'const': value, 'title': value},
  ],
};

Map<String, dynamic> _single(String title, List<String> values) => {
  'type': 'string',
  'title': title,
  'description': 'Which $title?',
  ..._choices('oneOf', values),
};

Map<String, dynamic> _multi(String title, List<String> values) => {
  'type': 'array',
  'title': title,
  'description': 'Which $title?',
  'items': _choices('anyOf', values),
};

const _custom = {'type': 'string', 'title': 'Other'};

Map<String, dynamic> _card(
  Map<String, dynamic> properties, {
  List<String> required = const [],
  Object? meta,
}) => {
  'type': 'agent_request',
  'requestKind': 'user_input',
  'structuredElicitation': true,
  'requestId': 'request-1',
  'sessionId': 'session-1',
  'agentId': 'opencode-acp',
  'conversationId': 7,
  'status': 'pending',
  'title': 'Agent question',
  'rawParamsJson': jsonEncode({
    'requestedSchema': {
      'type': 'object',
      'properties': properties,
      'required': required,
    },
    if (meta != null) '_meta': {'omnibot/questions': meta},
  }),
};

Map<String, dynamic> _twoQuestions() => _card({
  'q0': _single('Color', ['Red (Recommended)', 'Blue']),
  'q0_custom': _custom,
  'q1': _multi('Sizes', ['S', 'M', 'L']),
  'q1_custom': _custom,
});

class _Chat extends StatefulWidget {
  const _Chat({super.key, required this.cards});
  final List<Map<String, dynamic>> cards;
  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  final Object scope = Object();
  late List<Map<String, dynamic>> cards = widget.cards;
  final settled = <String>[];
  late final controller = AgentQuestionSheetController(
    onSettled: (_, card, status, _) {
      settled.add(status);
      update([
        {...card, 'status': status},
      ]);
    },
  );

  void update(
    List<Map<String, dynamic>> next, {
    Set<String> live = const {},
    Object? as,
  }) {
    setState(() => cards = next);
    controller.sync(
      context,
      scope: as ?? scope,
      cards: next,
      liveRequestIds: live,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AgentQuestionScope(
      controller: controller,
      child: Column(
        children: [
          for (final card in cards) AgentRequestNotice(cardData: card),
        ],
      ),
    ),
  );
}

void main() {
  late List<Map<dynamic, dynamic>> replies;
  late bool failSend;
  Completer<void>? hold;

  setUp(() {
    replies = [];
    failSend = false;
    hold = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          final arguments = call.arguments;
          if (arguments is Map && arguments['response'] is Map) {
            replies.add(arguments['response'] as Map);
            await hold?.future;
            if (failSend) throw PlatformException(code: 'offline');
          }
          return <String, dynamic>{'ok': true};
        });
  });

  Future<_ChatState> pump(
    WidgetTester tester, {
    List<Map<String, dynamic>> cards = const [],
    ThemeData? theme,
    double textScale = 1,
  }) async {
    final key = GlobalKey<_ChatState>();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: _Chat(key: key, cards: cards),
      ),
    );
    key.currentState!.update(cards);
    await tester.pumpAndSettle();
    return key.currentState!;
  }

  Future<_ChatState> arrive(
    WidgetTester tester,
    Map<String, dynamic> card, {
    ThemeData? theme,
    double textScale = 1,
  }) async {
    final chat = await pump(tester, theme: theme, textScale: textScale);
    chat.update([card], live: {'request-1'});
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    return chat;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> swipeAway(WidgetTester tester) async {
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
  }

  testWidgets('two questions use tabs, advance and submit exact content', (
    tester,
  ) async {
    final chat = await arrive(tester, _twoQuestions());
    expect(find.byKey(const ValueKey('agent-question-tabs')), findsOneWidget);
    expect(find.text('Which Color?'), findsOneWidget);
    expect(find.text('Recommended'), findsOneWidget);
    expect(find.text('Red'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(tester.getSize(_option(0)).height, greaterThanOrEqualTo(48));

    await tap(tester, _option(0));
    expect(find.text('Which Sizes?'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('agent-question-tab-check-0')),
      findsOneWidget,
    );
    expect(find.text('Submit'), findsOneWidget);
    await tap(tester, _option(2));
    await tap(tester, _option(0));
    await tester.enterText(_field('q1'), ' XL ');
    await tester.pump();
    await tap(tester, _primary);

    expect(replies, [
      {
        'action': 'accept',
        'content': {
          'q0': 'Red (Recommended)',
          'q1': ['S', 'L'],
          'q1_custom': 'XL',
        },
      },
    ]);
    expect(chat.settled, ['submitted']);
    expect(_sheet, findsNothing);
    expect(_answer, findsNothing);
  });

  testWidgets('one question has no tabs; typed and picked answers exclude '
      'each other', (tester) async {
    await arrive(
      tester,
      _card({
        'q0': _single('Color', ['Red', 'Blue']),
        'q0_custom': _custom,
      }),
    );
    expect(find.byKey(const ValueKey('agent-question-tabs')), findsNothing);
    expect(tester.widget<FilledButton>(_primary).onPressed, isNull);

    await tester.enterText(_field('q0'), 'Green');
    await tester.pump();
    await tap(tester, _option(1));
    expect(tester.widget<TextField>(_field('q0')).controller!.text, isEmpty);
    await tester.enterText(_field('q0'), 'Green');
    await tester.pump();
    await tap(tester, _primary);
    expect(replies.single['content'], {'q0_custom': 'Green'});
  });

  testWidgets('required questions block Submit; skipped ones are omitted', (
    tester,
  ) async {
    await arrive(
      tester,
      _card(
        {
          'color': {
            'type': 'string',
            'enum': ['Red', 'Blue'],
          },
          'name': {'type': 'string', 'title': 'Name'},
        },
        required: ['name'],
      ),
    );
    await tap(tester, _option(0));
    expect(tester.widget<FilledButton>(_primary).onPressed, isNull);
    await tap(tester, find.byKey(const ValueKey('agent-question-tab-1')));
    await tester.enterText(_field('name'), 'Ada');
    await tester.pump();
    await tap(tester, _primary);
    expect(replies.single['content'], {'color': 'Red', 'name': 'Ada'});
  });

  testWidgets('opens once for a live request and keeps the draft on reopen', (
    tester,
  ) async {
    final card = _twoQuestions();
    final chat = await arrive(tester, card);
    await tap(tester, _option(1));
    await tester.enterText(_field('q1'), 'XL');
    await tester.pump();
    await swipeAway(tester);
    expect(replies, isEmpty);

    chat.update([card], live: {'request-1'});
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);

    await tap(tester, _answer);
    expect(_sheet, findsOneWidget);
    expect(tester.widget<TextField>(_field('q1')).controller!.text, 'XL');
    await tap(tester, _primary);
    expect(replies.single['content'], {'q0': 'Blue', 'q1_custom': 'XL'});
  });

  testWidgets('does not open for restored, finished or hidden requests', (
    tester,
  ) async {
    final card = _twoQuestions();
    final chat = await pump(tester, cards: [card]);
    expect(_sheet, findsNothing);
    expect(_answer, findsOneWidget);

    chat.update([
      {...card, 'requestId': 'request-2'},
    ]);
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);

    chat.update(
      [
        {...card, 'requestId': 'request-3', 'status': 'submitted'},
      ],
      live: {'request-3'},
    );
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(_answer, findsNothing);

    // Arrived live while another conversation was visible.
    chat.update(
      [
        {...card, 'requestId': 'request-4'},
      ],
      live: {'request-4'},
      as: Object(),
    );
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
  });

  testWidgets('closes itself when the request ends elsewhere', (tester) async {
    final card = _twoQuestions();
    final chat = await arrive(tester, card);
    chat.update([
      {...card, 'status': 'cancelled'},
    ]);
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(find.byType(_Chat), findsOneWidget);
    expect(replies, isEmpty);
  });

  testWidgets('a failed send keeps the answers and can be retried once', (
    tester,
  ) async {
    failSend = true;
    final chat = await arrive(
      tester,
      _card({
        'q0': _single('Color', ['Red', 'Blue']),
      }),
    );
    await tap(tester, _option(1));
    hold = Completer<void>();
    await tester.tap(_primary);
    await tester.tap(_primary, warnIfMissed: false);
    await tester.pump();
    await tester.tap(_primary, warnIfMissed: false);
    expect(replies, hasLength(1));
    hold!.complete();
    hold = null;
    await tester.pumpAndSettle();
    expect(replies, hasLength(1));
    expect(_sheet, findsOneWidget);
    expect(chat.settled, isEmpty);

    failSend = false;
    await tap(tester, _primary);
    expect(replies, hasLength(2));
    expect(replies.last['content'], {'q0': 'Blue'});
    expect(_sheet, findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Dismiss cancels the request', (tester) async {
    final chat = await arrive(tester, _twoQuestions());
    await tap(tester, find.byKey(const ValueKey('agent-question-dismiss')));
    expect(replies, [
      {'action': 'cancel'},
    ]);
    expect(chat.settled, ['ignored']);
    expect(_sheet, findsNothing);
  });

  for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
    testWidgets('fits 360 dp at text scale 1.3 with the keyboard open '
        '(${theme.brightness.name})', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 740);
      addTearDown(tester.view.reset);
      final long = List.filled(12, 'long text').join(' ');
      await arrive(
        tester,
        _card(
          {
            for (var i = 0; i < 4; i++) ...{
              'q$i': _single('Header number $i', [
                '$long (Recommended)',
                for (var o = 0; o < 6; o++) 'Option $o',
              ]),
              'q${i}_custom': _custom,
            },
          },
          meta: [
            {
              'qid': 'q0',
              'question': long,
              'choices': ['$long (Recommended)'],
              'descriptions': ['Why: $long'],
            },
          ],
        ),
        theme: theme,
        textScale: 1.3,
      );
      expect(find.text('Why: $long'), findsOneWidget);
      expect(tester.getSize(_sheet).height, lessThanOrEqualTo(740 * 0.85));

      await tester.ensureVisible(_field('q0'));
      await tester.pumpAndSettle();
      await tester.showKeyboard(_field('q0'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getBottomLeft(_field('q0')).dy, lessThanOrEqualTo(440));
      expect(tester.getBottomLeft(_primary).dy, lessThanOrEqualTo(440));
      expect(tester.getTopLeft(_sheet).dy, greaterThanOrEqualTo(740 * 0.15));
    });
  }

  test('forms with other field types keep the inline fallback', () {
    expect(
      AgentQuestionForm.fromCard(
        _card({
          'count': {'type': 'integer'},
        }),
      ),
      isNull,
    );
    expect(
      AgentQuestionForm.fromCard(
        _card({
          'tags': {
            'type': 'array',
            'items': {'type': 'string'},
          },
        }),
      ),
      isNull,
    );
  });
}
