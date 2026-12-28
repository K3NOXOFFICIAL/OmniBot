import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/chat/utils/chat_turn_entries.dart';
import 'package:ui/models/chat_message_model.dart';

void main() {
  ChatMessageModel user(String id) => ChatMessageModel.userMessage(id, id: id);
  ChatMessageModel reply(String id, {String? run}) => ChatMessageModel(
    id: id,
    type: 1,
    user: 2,
    content: {'id': id, 'text': id},
    streamMeta: run == null ? null : {'parentTaskId': run, 'runId': run},
  );

  // Newest first, as in the chat.
  final messages = [
    reply('a3'),
    user('u3'),
    reply('a2'),
    reply('tool2'),
    user('u2'),
    reply('a1'),
    user('u1'),
  ];

  test('a user message takes its whole turn, also in the middle', () {
    final turn = chatTurnEntries(
      messages,
      messageId: 'u2',
      includeUserMessages: true,
    );
    expect(turn.messageIds, ['a2', 'tool2', 'u2']);
    expect(turn.startLoaded, isTrue);
  });

  test('a reply takes every entry of its turn but the user message', () {
    for (final id in ['a2', 'tool2']) {
      final turn = chatTurnEntries(
        messages,
        messageId: id,
        includeUserMessages: false,
      );
      expect(turn.messageIds, ['a2', 'tool2']);
    }
  });

  test('a turn without its user message may continue on an older page', () {
    final turn = chatTurnEntries(
      [reply('a2'), user('u2'), reply('a1')],
      messageId: 'a1',
      includeUserMessages: false,
    );
    expect(turn.messageIds, ['a1']);
    expect(turn.startLoaded, isFalse);
  });

  test('a message sent into a running turn does not split it', () {
    final steered = [
      reply('answer', run: 'run-2'),
      user('steer'),
      reply('tool', run: 'run-2'),
      user('u2'),
      reply('a1', run: 'run-1'),
      user('u1'),
    ];
    expect(
      chatTurnEntries(
        steered,
        messageId: 'answer',
        includeUserMessages: false,
      ).messageIds,
      ['answer', 'tool'],
    );
    expect(
      chatTurnEntries(
        steered,
        messageId: 'u2',
        includeUserMessages: true,
      ).messageIds,
      ['answer', 'steer', 'tool', 'u2'],
    );
  });

  test('an unknown message removes nothing', () {
    expect(
      chatTurnEntries(
        messages,
        messageId: 'gone',
        includeUserMessages: true,
      ).messageIds,
      isEmpty,
    );
  });
}
