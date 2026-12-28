import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/pages/chat/widgets/chat_widgets.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/chat_reply_actions.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/models/chat_message_model.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/app_theme.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  ChatMessageModel user(String id) => ChatMessageModel.userMessage(id, id: id);
  ChatMessageModel reply(String id, {String? run}) => ChatMessageModel(
    id: id,
    type: 1,
    user: 2,
    content: {'id': id, 'text': 'text of $id'},
    streamMeta: run == null ? null : {'parentTaskId': run, 'runId': run},
  );

  ChatReplyCapabilities all(ChatMessageModel _, bool isLatest) => (
    copy: true,
    regenerate: isLatest,
    restyle: true,
    branch: true,
    delete: true,
  );

  final selected = <(String, ChatReplyAction)>[];

  Future<void> pumpList(
    WidgetTester tester,
    List<ChatMessageModel> messages, {
    ChatReplyCapabilities? Function(ChatMessageModel, bool)? capabilities,
    Set<String> active = const {},
    bool wired = true,
  }) async {
    selected.clear();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ChatMessageList(
            messages: messages,
            scrollController: scroll,
            useAcpPresentation: true,
            activeAgentTurnIds: active,
            onBeforeTaskExecute: () async {},
            replyCapabilitiesFor: wired ? capabilities ?? all : null,
            onReplyAction: wired
                ? (message, action) => selected.add((message.id, action))
                : null,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
  }

  Finder button(String name, String id) =>
      find.byKey(ValueKey('reply-$name-$id'));
  Finder item(String name) => find.byKey(ValueKey('reply-action-$name'));

  // No usage data anywhere: the actions must not depend on it.
  final chat = [
    reply('a2', run: 'run-2'),
    reply('note2', run: 'run-2'),
    user('u2'),
    reply('a1'),
    reply('note1'),
    user('u1'),
  ];

  testWidgets('only the last text of a turn carries the actions', (
    tester,
  ) async {
    await pumpList(tester, chat);
    expect(button('more', 'a2'), findsOneWidget);
    expect(button('more', 'a1'), findsOneWidget);
    expect(find.byType(ChatReplyActionsBar), findsNWidgets(2));
    // Only the latest reply can be generated again.
    expect(button('regenerate', 'a2'), findsOneWidget);
    expect(button('regenerate', 'a1'), findsNothing);
    await tester.tap(button('regenerate', 'a2'));
    expect(selected, [('a2', ChatReplyAction.regenerate)]);
    expect(
      tester.getSize(button('more', 'a2')),
      tester.getSize(button('regenerate', 'a2')),
    );
  });

  testWidgets('the menu of the latest reply is complete and in English', (
    tester,
  ) async {
    await pumpList(tester, chat);
    // Two quick taps open one menu.
    await tester.tap(button('more', 'a2'));
    await tester.tap(button('more', 'a2'), warnIfMissed: false);
    await tester.pumpAndSettle();
    for (final label in [
      'Copy',
      'Regenerate',
      'Shorter',
      'Easier to understand',
      'Change style',
      'Branch from here',
      'Delete',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.tap(item('style'));
    await tester.pumpAndSettle();
    for (final label in [
      'More detailed',
      'Bullet points',
      'Step by step',
      'Friendly',
      'Formal',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.tap(item('bullets'));
    await tester.pumpAndSettle();
    expect(selected, [('a2', ChatReplyAction.bullets)]);
  });

  testWidgets('an older reply offers everything but regenerate', (
    tester,
  ) async {
    await pumpList(tester, chat);
    await tester.tap(button('more', 'a1'));
    await tester.pumpAndSettle();
    expect(item('regenerate'), findsNothing);
    expect(item('shorter'), findsOneWidget);
    await tester.tap(item('delete'));
    await tester.pumpAndSettle();
    expect(selected, [('a1', ChatReplyAction.delete)]);
  });

  testWidgets('a running reply has no actions and older ones can be copied', (
    tester,
  ) async {
    await pumpList(
      tester,
      chat,
      active: {'run-2'},
      capabilities: (_, isLatest) => isLatest
          ? null
          : (
              copy: true,
              regenerate: false,
              restyle: false,
              branch: false,
              delete: false,
            ),
    );
    expect(button('more', 'a2'), findsNothing);
    await tester.tap(button('more', 'a1'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(item('copy'), findsOneWidget);
    for (final name in ['shorter', 'easier', 'style', 'branch', 'delete']) {
      expect(item(name), findsNothing, reason: name);
    }
  });

  testWidgets('a list without the callbacks shows no actions', (tester) async {
    await pumpList(tester, chat, wired: false);
    expect(find.byType(ChatReplyActionsBar), findsNothing);
  });

  testWidgets('a turn that ends with a card keeps its actions', (tester) async {
    await pumpList(tester, [
      ChatMessageModel(
        id: 'card',
        type: 2,
        user: 3,
        content: {
          'id': 'card',
          'cardData': {
            'type': 'agent_request',
            'status': 'cancelled',
            'title': 'Allow?',
          },
        },
        streamMeta: const {'parentTaskId': 'run-2', 'runId': 'run-2'},
      ),
      ...chat,
    ]);
    expect(button('more', 'a2'), findsOneWidget);
  });
}
