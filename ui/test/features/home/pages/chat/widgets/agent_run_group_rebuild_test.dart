import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/pages/chat/chat_page_models.dart';
import 'package:ui/features/home/pages/chat/widgets/chat_widgets.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/message_bubble.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/models/chat_message_model.dart';
import 'package:ui/theme/app_theme.dart';

void main() {
  testWidgets('a streamed chunk rebuilds only its own bubble in a run', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const segments = 8;
    const chunks = 10;
    ChatMessageModel prose(int index, String text) => ChatMessageModel(
      id: 'turn-1-text-$index',
      type: 1,
      user: 2,
      content: {'id': 'turn-1-text-$index', 'text': text},
      createAt: DateTime(2026, 1, 1, 0, 0, index),
      streamMeta: const {'parentTaskId': 'turn-1', 'kind': 'text_snapshot'},
    );
    // Newest first, as the runtime stores them.
    final messages = ObservableChatMessageList()
      ..replaceAllMessages([
        for (var i = segments - 1; i >= 0; i--) prose(i, 'Segment $i'),
      ]);
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);
    addTearDown(messages.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ChatMessageList(
            messages: messages,
            scrollController: scrollController,
            activeAgentTurnIds: const {'turn-1'},
            onBeforeTaskExecute: () async {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MessageBubble), findsNWidgets(segments));

    var builds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is MessageBubble) builds++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    var text = 'Segment ${segments - 1}';
    for (var i = 0; i < chunks; i++) {
      text += ' chunk$i';
      messages[0] = prose(segments - 1, text);
      await tester.pump(const Duration(milliseconds: 100));
    }
    debugOnRebuildDirtyWidget = null;
    debugPrint('MessageBubble builds for $chunks chunks: $builds');

    expect(builds, chunks);
    await tester.pump(const Duration(seconds: 2));
    expect(find.textContaining('chunk9', findRichText: true), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
}
