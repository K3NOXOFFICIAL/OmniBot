import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/services/chat_send_behavior.dart';
import 'package:ui/services/storage_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  test('send queues by default and for unknown stored values', () async {
    expect(ChatSendBehaviorSettings.resolve(null), ChatBusySendBehavior.queue);
    await StorageService.setString('chat.busy_send_behavior', 'later');
    expect(ChatSendBehaviorSettings.resolve('a'), ChatBusySendBehavior.queue);
  });

  test('the default and one agent override survive a restart', () async {
    await ChatSendBehaviorSettings.setDefaultBehavior(
      ChatBusySendBehavior.steer,
    );
    await ChatSendBehaviorSettings.setOverride(
      'codex',
      ChatBusySendBehavior.stopAndSend,
    );
    await StorageService.init();
    expect(
      ChatSendBehaviorSettings.resolve('codex'),
      ChatBusySendBehavior.stopAndSend,
    );
    expect(
      ChatSendBehaviorSettings.resolve('xiaowan-acp'),
      ChatBusySendBehavior.steer,
    );
    await ChatSendBehaviorSettings.setOverride('codex', null);
    expect(
      ChatSendBehaviorSettings.resolve('codex'),
      ChatBusySendBehavior.steer,
    );
  });

  test('set as default changes the value that governs the agent', () async {
    const queue = ChatBusySendBehavior.queue;
    const steer = ChatBusySendBehavior.steer;
    const stop = ChatBusySendBehavior.stopAndSend;
    await ChatSendBehaviorSettings.setDefaultBehavior(queue);
    await ChatSendBehaviorSettings.setOverride('codex', null);
    await ChatSendBehaviorSettings.setDefaultFor('codex', steer);
    expect(ChatSendBehaviorSettings.defaultBehavior, steer);
    expect(ChatSendBehaviorSettings.overrideFor('codex'), isNull);

    await ChatSendBehaviorSettings.setOverride('codex', queue);
    await ChatSendBehaviorSettings.setDefaultFor('codex', stop);
    expect(ChatSendBehaviorSettings.resolve('codex'), stop);
    expect(ChatSendBehaviorSettings.defaultBehavior, steer);
  });
}
