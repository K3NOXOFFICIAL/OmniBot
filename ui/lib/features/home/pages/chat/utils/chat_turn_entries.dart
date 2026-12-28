import 'package:ui/features/home/pages/chat/utils/agent_run_timeline.dart';
import 'package:ui/models/chat_message_model.dart';

/// The entries of the turn that owns [messageId], newest first.
///
/// A turn is a user message and everything after it up to the next one. A user
/// message that was sent into a running turn belongs to that turn. A deleted
/// reply leaves the user messages of its turn in place.
///
/// [startLoaded] is false while the turn may continue on an older page.
({List<String> messageIds, bool startLoaded}) chatTurnEntries(
  List<ChatMessageModel> messages, {
  required String messageId,
  required bool includeUserMessages,
}) {
  final target = messages.indexWhere((message) => message.id == messageId);
  if (target < 0) return (messageIds: const [], startLoaded: true);

  bool startsTurn(int index) {
    if (messages[index].user != 1) return false;
    final older = messages.skip(index + 1).where((item) => item.user != 1);
    final newer = messages
        .take(index)
        .toList()
        .reversed
        .where((item) => item.user != 1);
    if (older.isEmpty || newer.isEmpty) return true;
    final runId = agentRunId(older.first);
    return runId == null || runId != agentRunId(newer.first);
  }

  var oldest = target;
  while (oldest < messages.length && !startsTurn(oldest)) {
    oldest++;
  }
  var newest = target;
  while (newest > 0 && !startsTurn(newest - 1)) {
    newest--;
  }
  return (
    messageIds: [
      for (final message in messages.take(oldest + 1).skip(newest))
        if (includeUserMessages || message.user != 1) message.id,
    ],
    // Only an older reply shows that the user message was not sent into it.
    startLoaded:
        oldest < messages.length &&
        messages.skip(oldest + 1).any((message) => message.user != 1),
  );
}
