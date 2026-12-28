import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:ui/features/home/pages/chat/services/chat_conversation_runtime_coordinator.dart';
import 'package:ui/models/chat_message_model.dart';
import 'package:ui/models/conversation_model.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/services/conversation_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final coordinator = ChatConversationRuntimeCoordinator.instance;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const agentChannel = MethodChannel('cn.com.omnimind.bot/AgentRuntime');
  final calls = <MethodCall>[];
  final replies = <Completer<Map<String, dynamic>>>[];

  ChatConversationRuntimeState start(int id) {
    final turn = 'original-$id-ai';
    final runtime = coordinator.ensureEphemeralRuntime(
      conversationId: id,
      mode: kChatRuntimeModeNormal,
    );
    coordinator.beginAcpTurn(
      taskId: turn,
      conversationId: id,
      mode: kChatRuntimeModeNormal,
    );
    coordinator.bindAcpSession(
      taskId: turn,
      conversationId: id,
      mode: kChatRuntimeModeNormal,
      sessionId: 'session-$id',
    );
    runtime.activeAcpTurnId = turn;
    return runtime;
  }

  Future<void> enqueue(int id, String name) => coordinator.enqueuePrompt(
    conversationId: id,
    mode: kChatRuntimeModeNormal,
    prompt: ChatQueuedPrompt(
      id: name,
      sessionId: 'session-$id',
      agentId: 'xiaowan-acp',
      text: name,
      conversationMode: 'normal',
    ),
  );

  void finish(int id, String reason) => coordinator.applyAcpPromptResponse(
    taskId: 'original-$id-ai',
    conversationId: id,
    mode: kChatRuntimeModeNormal,
    sessionId: 'session-$id',
    turnId: 'original-$id-ai',
    stopReason: reason,
  );

  Future<void> flush() async {
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  void echoSteering(int id, String requestId, String text) {
    coordinator.applyAgentEvent(
      conversationId: id,
      mode: kChatRuntimeModeNormal,
      event: {
        'conversationId': id,
        'sessionId': 'session-$id',
        'turnId': 'original-$id-ai',
        'method': 'session/update',
        'params': {
          'sessionId': 'session-$id',
          'update': {
            'sessionUpdate': 'user_message_chunk',
            'messageId': '$requestId-user',
            'content': {'type': 'text', 'text': text},
            '_meta': {'steering': true, 'requestId': requestId},
          },
        },
      },
    );
  }

  setUp(() async {
    coordinator.resetForTest();
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    calls.clear();
    replies.clear();
    for (final name in [
      'cn.com.omnimind.bot/AgentRuntimeEvents',
      'cn.com.omnimind.bot/AssistCoreEvent',
      'cn.com.omnimind.bot/VoicePlayback',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => null,
      );
    }
    messenger.setMockMethodCallHandler(agentChannel, (call) async {
      if (call.method != 'session/prompt' && call.method != '_session/steering')
        return <String, dynamic>{};
      calls.add(call);
      final reply = Completer<Map<String, dynamic>>();
      replies.add(reply);
      return reply.future;
    });
  });

  tearDown(() async {
    for (final reply in replies) {
      if (!reply.isCompleted) reply.complete({'stopReason': 'cancelled'});
    }
    await flush();
    coordinator.resetForTest();
    messenger.setMockMethodCallHandler(agentChannel, null);
  });

  test(
    'queued prompts wait for official response and stay with their session',
    () async {
      final first = start(6101);
      final other = start(6102);
      await enqueue(6101, 'follow-up-a');
      await enqueue(6101, 'follow-up-b');
      await enqueue(6102, 'other-conversation');
      expect(calls, isEmpty);
      expect(first.messages, isEmpty);
      expect(first.activeAcpTurnId, 'original-6101-ai');
      finish(6101, 'end_turn');
      await flush();
      expect(calls, hasLength(1));
      expect(calls.single.method, 'session/prompt');
      expect((calls.single.arguments as Map)['sessionId'], 'session-6101');
      expect((calls.single.arguments as Map)['text'], 'follow-up-a');
      expect(first.pendingPrompts.single.text, 'follow-up-b');
      expect(other.pendingPrompts.single.text, 'other-conversation');
      replies.first.complete({
        'sessionId': 'session-6101',
        'stopReason': 'end_turn',
      });
      await flush();
      expect(calls, hasLength(2));
      expect((calls[1].arguments as Map)['text'], 'follow-up-b');
      expect(
        first.messages
            .where((message) => message.user == 1)
            .map((message) => message.text),
        ['follow-up-b', 'follow-up-a'],
      );
      expect(other.activeAcpTurnId, 'original-6102-ai');
    },
  );

  for (final reason in ['cancelled', 'error', 'max_tokens', 'refusal']) {
    test('$reason keeps queued drafts paused until explicit resume', () async {
      final runtime = start(6103);
      await enqueue(6103, 'keep this task');
      finish(6103, reason);
      await flush();
      expect(calls, isEmpty);
      expect(runtime.promptQueuePaused, isTrue);
      expect(runtime.pendingPrompts.single.text, 'keep this task');
      coordinator.resumePromptQueue(
        conversationId: 6103,
        mode: kChatRuntimeModeNormal,
      );
      await flush();
      expect(calls, hasLength(1));
    });
  }

  test(
    'restored queue is paused, removable and never automatically replayed',
    () async {
      start(6104);
      await enqueue(6104, 'durable draft');
      coordinator.resetForTest();
      final runtime = coordinator.ensureEphemeralRuntime(
        conversationId: 6104,
        mode: kChatRuntimeModeNormal,
      );
      await flush();
      expect(runtime.pendingPrompts.single.text, 'durable draft');
      expect(runtime.promptQueuePaused, isTrue);
      expect(calls, isEmpty);
      coordinator.removeQueuedPrompt(
        conversationId: 6104,
        mode: kChatRuntimeModeNormal,
        promptId: 'durable draft',
      );
      await flush();
      coordinator.resetForTest();
      final reloaded = coordinator.ensureEphemeralRuntime(
        conversationId: 6104,
        mode: kChatRuntimeModeNormal,
      );
      expect(reloaded.pendingPrompts, isEmpty);
    },
  );

  test('a draft being edited is held at turn end and sent once with new text', () async {
    final runtime = start(6120);
    await enqueue(6120, 'old text');
    bool beginEdit() => coordinator.beginQueuedPromptEdit(
      conversationId: 6120,
      mode: kChatRuntimeModeNormal,
      promptId: 'old text',
    );
    expect(beginEdit(), isTrue);
    expect(beginEdit(), isFalse);
    finish(6120, 'end_turn');
    await flush();
    expect(calls, isEmpty);
    await coordinator.endQueuedPromptEdit(
      conversationId: 6120,
      mode: kChatRuntimeModeNormal,
      promptId: 'old text',
      text: 'new text',
    );
    await flush();
    expect(calls, hasLength(1));
    expect((calls.single.arguments as Map)['text'], 'new text');
    expect(runtime.pendingPrompts, isEmpty);
    expect(beginEdit(), isFalse);
  });

  test('an edited draft keeps its attachments and survives a restart', () async {
    start(6121);
    await coordinator.enqueuePrompt(
      conversationId: 6121,
      mode: kChatRuntimeModeNormal,
      prompt: ChatQueuedPrompt(
        id: 'draft',
        sessionId: 'session-6121',
        agentId: 'xiaowan-acp',
        text: 'before',
        conversationMode: 'normal',
        attachments: const [
          {'name': 'notes.txt'},
        ],
      ),
    );
    coordinator.beginQueuedPromptEdit(
      conversationId: 6121,
      mode: kChatRuntimeModeNormal,
      promptId: 'draft',
    );
    await coordinator.endQueuedPromptEdit(
      conversationId: 6121,
      mode: kChatRuntimeModeNormal,
      promptId: 'draft',
      text: 'after',
    );
    coordinator.resetForTest();
    final restored = coordinator.ensureEphemeralRuntime(
      conversationId: 6121,
      mode: kChatRuntimeModeNormal,
    );
    expect(restored.pendingPrompts.single.text, 'after');
    expect(restored.pendingPrompts.single.attachments, [
      {'name': 'notes.txt'},
    ]);
  });

  test(
    'steering preserves the active turn and distinct user item exactly once',
    () async {
      final runtime = start(6105);
      runtime.messages.add(
        ChatMessageModel(
          id: 'original-6105-user',
          type: 1,
          user: 1,
          content: {'text': 'Original task'},
        ),
      );
      final steering = coordinator.steerActivePrompt(
        conversationId: 6105,
        mode: kChatRuntimeModeNormal,
        agentId: 'xiaowan-acp',
        text: 'New constraint',
        requestId: 'steer-one',
      );
      await flush();
      expect(calls.single.method, '_session/steering');
      expect((calls.single.arguments as Map)['_meta'], {
        'requestId': 'steer-one',
        'expectedTurnId': 'original-6105-ai',
        'steering': {'idleBehavior': 'promptRequired'},
      });
      final echo = <String, dynamic>{
        'conversationId': 6105,
        'sessionId': 'session-6105',
        'turnId': 'original-6105-ai',
        'method': 'session/update',
        'params': {
          'sessionId': 'session-6105',
          'update': {
            'sessionUpdate': 'user_message_chunk',
            'messageId': 'steer-one-user',
            'content': {'type': 'text', 'text': 'New constraint'},
            '_meta': {'steering': true, 'requestId': 'steer-one'},
          },
        },
      };
      coordinator.applyAgentEvent(
        conversationId: 6105,
        mode: kChatRuntimeModeNormal,
        event: echo,
      );
      coordinator.applyAgentEvent(
        conversationId: 6105,
        mode: kChatRuntimeModeNormal,
        event: echo,
      );
      replies.single.complete({'outcome': 'injected'});
      expect(await steering, isTrue);
      expect(
        runtime.messages
            .where((message) => message.user == 1)
            .map((message) => message.text),
        ['New constraint', 'Original task'],
      );
      expect(runtime.activeAcpTurnId, 'original-6105-ai');
      expect(runtime.hasInFlightTask, isTrue);
      expect(runtime.pendingPrompts, isEmpty);
    },
  );

  test('uncertain steering retries keep request identity without queuing a second turn', () async {
    final runtime = start(6106);
    final first = coordinator.steerActivePrompt(
      conversationId: 6106,
      mode: kChatRuntimeModeNormal,
      agentId: 'xiaowan-acp',
      text: 'Same requirement',
      requestId: 'stable-input',
    );
    final firstFailure = expectLater(first, throwsA(isA<PlatformException>()));
    await flush();
    replies[0].completeError(PlatformException(code: 'TRANSPORT_TIMEOUT'));
    await firstFailure;
    expect(runtime.pendingPrompts, isEmpty);
    expect(runtime.activeAcpTurnId, 'original-6106-ai');
    final retry = coordinator.steerActivePrompt(
      conversationId: 6106,
      mode: kChatRuntimeModeNormal,
      agentId: 'xiaowan-acp',
      text: 'Same requirement',
      requestId: 'new-ui-attempt',
    );
    await flush();
    expect(
      ((calls[1].arguments as Map)['_meta'] as Map)['requestId'],
      'stable-input',
    );
    expect(calls.map((call) => call.method), [
      '_session/steering',
      '_session/steering',
    ]);
    echoSteering(6106, 'stable-input', 'Same requirement');
    replies[1].complete({'outcome': 'injected'});
    expect(await retry, isTrue);
    expect(runtime.hasInFlightTask, isTrue);
  });

  test(
    'a steering error after its official user echo is already accepted',
    () async {
      final runtime = start(6107);
      final request = coordinator.steerActivePrompt(
        conversationId: 6107,
        mode: kChatRuntimeModeNormal,
        agentId: 'xiaowan-acp',
        text: 'New requirement',
        requestId: 'echo-receipt',
      );
      await flush();
      runtime.messages.add(
        ChatMessageModel(
          id: 'echo-item',
          type: 1,
          user: 1,
          content: {'text': 'New requirement'},
          streamMeta: {'steeringRequestId': 'echo-receipt'},
        ),
      );
      replies.single.completeError(
        PlatformException(code: 'TRANSPORT_TIMEOUT'),
      );
      expect(await request, isTrue);
      expect(runtime.pendingPrompts, isEmpty);
      expect(calls, hasLength(1));
      expect(runtime.activeAcpTurnId, 'original-6107-ai');
    },
  );

  test('steering persists receipt before RPC and waits for official echo before acknowledgement', () async {
    final runtime = start(6108);
    var accepted = false;
    final request = coordinator
        .steerActivePrompt(
          conversationId: 6108,
          mode: kChatRuntimeModeNormal,
          agentId: 'xiaowan-acp',
          text: 'Keep this exact input',
          requestId: 'durable-input',
        )
        .then((value) {
          accepted = value;
          return value;
        });
    await flush();
    expect(
      StorageService.getJson<Map<String, dynamic>>(
        'chat.pending_prompts.v1.6108.normal.steering',
      )?['id'],
      'durable-input',
    );
    replies.single.complete({'outcome': 'injected'});
    await flush();
    expect(accepted, isFalse);
    expect(runtime.isSteeringInputPending, isTrue);
    echoSteering(6108, 'durable-input', 'Keep this exact input');
    expect(await request, isTrue);
    expect(
      StorageService.getString('chat.pending_prompts.v1.6108.normal.steering'),
      isNull,
    );
  });

  test('unconfirmed steering survives restart without becoming an executable prompt', () async {
    start(6109);
    final request = coordinator.steerActivePrompt(
      conversationId: 6109,
      mode: kChatRuntimeModeNormal,
      agentId: 'xiaowan-acp',
      text: 'Unconfirmed requirement',
      requestId: 'uncertain-input',
    );
    final failure = expectLater(request, throwsA(isA<PlatformException>()));
    await flush();
    replies.single.completeError(PlatformException(code: 'TRANSPORT_TIMEOUT'));
    await failure;
    coordinator.resetForTest();
    final restored = coordinator.ensureEphemeralRuntime(
      conversationId: 6109,
      mode: kChatRuntimeModeNormal,
    );
    expect(restored.unconfirmedSteeringText, 'Unconfirmed requirement');
    expect(restored.promptQueuePaused, isTrue);
    expect(restored.pendingPrompts, isEmpty);
    await flush();
    expect(calls, hasLength(1));
  });

  test(
    'stop while steering is pending never restarts a late promptRequired input',
    () async {
      final runtime = start(6110);
      final request = coordinator.steerActivePrompt(
        conversationId: 6110,
        mode: kChatRuntimeModeNormal,
        agentId: 'xiaowan-acp',
        text: 'Late input',
        requestId: 'late-input',
      );
      await flush();
      coordinator.pausePromptQueue(
        conversationId: 6110,
        mode: kChatRuntimeModeNormal,
      );
      finish(6110, 'cancelled');
      replies.single.complete({
        'outcome': 'promptRequired',
        'reason': 'noRunningTurn',
      });
      expect(await request, isFalse);
      await enqueue(6110, 'Late input');
      await flush();
      expect(runtime.pendingPrompts.single.text, 'Late input');
      expect(runtime.promptQueuePaused, isTrue);
      expect(calls.map((call) => call.method), ['_session/steering']);
    },
  );

  test(
    'deleting a conversation removes queued drafts and uncertain receipts',
    () async {
      final runtime = start(6111);
      await enqueue(6111, 'Delete this draft');
      await StorageService.setJson(
        'chat.pending_prompts.v1.6111.normal.steering',
        {
          'id': 'receipt',
          'text': 'Old input',
          'sessionId': 'session-6111',
          'turnId': 'turn',
        },
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('cn.com.omnimind.bot/AssistCoreEvent'),
        (call) async => call.method == 'manageConversation',
      );
      expect(await ConversationService.deleteConversation(6111), isTrue);
      expect(runtime.pendingPrompts, isEmpty);
      expect(
        StorageService.getString('chat.pending_prompts.v1.6111.normal'),
        isNull,
      );
      expect(
        StorageService.getString(
          'chat.pending_prompts.v1.6111.normal.steering',
        ),
        isNull,
      );
      coordinator.resetForTest();
      final restored = coordinator.ensureEphemeralRuntime(
        conversationId: 6111,
        mode: kChatRuntimeModeNormal,
      );
      expect(restored.pendingPrompts, isEmpty);
      expect(restored.unconfirmedSteeringText, isNull);
    },
  );

  test('steering acknowledgement and receipt removal wait for native history commit', () async {
    const id = 6112;
    final runtime = coordinator.ensureRuntime(
      conversationId: id,
      mode: kChatRuntimeModeNormal,
    );
    coordinator.beginAcpTurn(
      taskId: 'original-$id-ai',
      conversationId: id,
      mode: kChatRuntimeModeNormal,
    );
    coordinator.bindAcpSession(
      taskId: 'original-$id-ai',
      conversationId: id,
      mode: kChatRuntimeModeNormal,
      sessionId: 'session-$id',
    );
    runtime.activeAcpTurnId = 'original-$id-ai';
    final writing = Completer<void>();
    final release = Completer<void>();
    messenger.setMockMethodCallHandler(
      const MethodChannel('cn.com.omnimind.bot/AssistCoreEvent'),
      (call) async {
        if (call.method == 'replaceConversationMessages') {
          if (!writing.isCompleted) writing.complete();
          await release.future;
        }
        return 'SUCCESS';
      },
    );
    var accepted = false;
    final request = coordinator
        .steerActivePrompt(
          conversationId: id,
          mode: kChatRuntimeModeNormal,
          agentId: 'xiaowan-acp',
          text: 'Persist before clearing',
          requestId: 'await-commit',
        )
        .then((value) {
          accepted = value;
          return value;
        });
    await flush();
    replies.single.complete({'outcome': 'injected'});
    echoSteering(id, 'await-commit', 'Persist before clearing');
    await writing.future;
    expect(accepted, isFalse);
    expect(
      StorageService.getString('chat.pending_prompts.v1.$id.normal.steering'),
      isNotNull,
    );
    release.complete();
    expect(await request, isTrue);
    expect(
      StorageService.getString('chat.pending_prompts.v1.$id.normal.steering'),
      isNull,
    );
  });

  test('failed queue admission cannot execute when the active prompt completes during storage', () async {
    final runtime = start(6113);
    final store = _BlockingFirstQueueWrite(
      'chat.pending_prompts.v1.6113.normal',
    );
    SharedPreferencesStorePlatform.instance = store;
    final admission = enqueue(6113, 'must not execute');
    final rejected = expectLater(admission, throwsStateError);
    await store.entered.future;
    finish(6113, 'end_turn');
    await flush();
    expect(calls, isEmpty);
    expect(runtime.hasInFlightTask, isFalse);
    store.release.complete(false);
    await rejected;
    await flush();
    expect(calls, isEmpty);
    expect(runtime.pendingPrompts, isEmpty);
    expect(
      StorageService.getJson<List<dynamic>>(
        'chat.pending_prompts.v1.6113.normal',
      ),
      isEmpty,
    );
  });

  test('stop during queued preparation releases the unsent reservation and preserves one draft', () async {
    const id = 6114;
    final runtime = coordinator.ensureRuntime(
      conversationId: id,
      mode: kChatRuntimeModeNormal,
    );
    coordinator.beginAcpTurn(
      taskId: 'original-$id-ai',
      conversationId: id,
      mode: kChatRuntimeModeNormal,
    );
    coordinator.bindAcpSession(
      taskId: 'original-$id-ai',
      conversationId: id,
      mode: kChatRuntimeModeNormal,
      sessionId: 'session-$id',
    );
    runtime.activeAcpTurnId = 'original-$id-ai';
    await enqueue(id, 'prepared draft');
    final writing = Completer<void>();
    final release = Completer<void>();
    messenger.setMockMethodCallHandler(
      const MethodChannel('cn.com.omnimind.bot/AssistCoreEvent'),
      (call) async {
        if (call.method == 'replaceConversationMessages') {
          if (!writing.isCompleted) writing.complete();
          await release.future;
        }
        return 'SUCCESS';
      },
    );
    finish(id, 'end_turn');
    await writing.future;
    coordinator.pausePromptQueue(
      conversationId: id,
      mode: kChatRuntimeModeNormal,
    );
    release.complete();
    await flush();
    expect(calls, isEmpty);
    expect(runtime.hasInFlightTask, isFalse);
    expect(runtime.promptQueuePaused, isTrue);
    expect(runtime.pendingPrompts.single.text, 'prepared draft');
    expect(
      runtime.messages.where((message) => message.user == 1),
      hasLength(1),
    );
    coordinator.resumePromptQueue(
      conversationId: id,
      mode: kChatRuntimeModeNormal,
    );
    await flush();
    expect(calls, hasLength(1));
    expect((calls.single.arguments as Map)['text'], 'prepared draft');
    expect(
      runtime.messages.where((message) => message.user == 1),
      hasLength(1),
    );
  });

  test(
    'a different steering draft cannot replace an unconfirmed receipt',
    () async {
      final runtime = start(6115);
      final original = coordinator.steerActivePrompt(
        conversationId: 6115,
        mode: kChatRuntimeModeNormal,
        agentId: 'xiaowan-acp',
        text: 'Original uncertain input',
        requestId: 'original-receipt',
      );
      final rejected = expectLater(original, throwsA(isA<PlatformException>()));
      await flush();
      replies.single.completeError(
        PlatformException(code: 'TRANSPORT_TIMEOUT'),
      );
      await rejected;
      await expectLater(
        coordinator.steerActivePrompt(
          conversationId: 6115,
          mode: kChatRuntimeModeNormal,
          agentId: 'xiaowan-acp',
          text: 'Different input',
          requestId: 'replacement',
        ),
        throwsStateError,
      );
      expect(calls, hasLength(1));
      expect(runtime.unconfirmedSteeringText, 'Original uncertain input');
      expect(
        StorageService.getJson<Map<String, dynamic>>(
          'chat.pending_prompts.v1.6115.normal.steering',
        )?['text'],
        'Original uncertain input',
      );
    },
  );

  group('stop and send now', () {
    late Completer<Map<String, dynamic>> cancelReply;

    setUp(() {
      cancelReply = Completer<Map<String, dynamic>>();
      messenger.setMockMethodCallHandler(agentChannel, (call) async {
        calls.add(call);
        if (call.method == 'session/cancel') return cancelReply.future;
        final reply = Completer<Map<String, dynamic>>();
        replies.add(reply);
        return reply.future;
      });
    });

    Future<void> admit(int id, String name) => coordinator.enqueuePrompt(
      conversationId: id,
      mode: kChatRuntimeModeNormal,
      sendAfterStop: true,
      prompt: ChatQueuedPrompt(
        id: name,
        sessionId: 'session-$id',
        agentId: 'xiaowan-acp',
        text: name,
        conversationMode: 'normal',
      ),
    );
    Future<bool> stop(int id, String name) => coordinator.stopForQueuedPrompt(
      conversationId: id,
      mode: kChatRuntimeModeNormal,
      promptId: name,
    );
    List<Object?> sent() => calls
        .where((call) => call.method == 'session/prompt')
        .map((call) => (call.arguments as Map)['text'])
        .toList();
    int cancels() =>
        calls.where((call) => call.method == 'session/cancel').length;

    test('waits for the real end of the turn and sends once', () async {
      final runtime = start(6301);
      await enqueue(6301, 'earlier');
      await admit(6301, 'urgent');
      final stopped = stop(6301, 'urgent');
      await flush();
      expect(cancels(), 1);
      expect((calls.single.arguments as Map)['sessionId'], 'session-6301');
      expect((calls.single.arguments as Map)['promptId'], 'original-6301-ai');

      cancelReply.complete({'ok': true});
      expect(await stopped, isTrue);
      await flush();
      expect(sent(), isEmpty);

      finish(6301, 'cancelled');
      finish(6301, 'cancelled');
      await flush();
      expect(sent(), ['urgent']);
      expect(runtime.pendingPrompts.single.text, 'earlier');

      replies.single.complete({
        'sessionId': 'session-6301',
        'stopReason': 'end_turn',
      });
      await flush();
      expect(sent(), ['urgent', 'earlier']);
    });

    test('a failed cancel leaves the message queued for the turn end', () async {
      final runtime = start(6302);
      await admit(6302, 'urgent');
      final stopped = stop(6302, 'urgent');
      cancelReply.completeError(PlatformException(code: 'CANCEL_FAILED'));
      expect(await stopped, isFalse);
      await flush();
      expect(sent(), isEmpty);
      expect(runtime.pendingPrompts.single.text, 'urgent');
      expect(runtime.promptQueuePaused, isFalse);

      finish(6302, 'end_turn');
      await flush();
      expect(sent(), ['urgent']);
    });

    test('a turn that ended first is not cancelled again', () async {
      start(6303);
      final admitted = admit(6303, 'urgent');
      finish(6303, 'end_turn');
      await admitted;
      await flush();
      expect(await stop(6303, 'urgent'), isTrue);
      expect(cancels(), 0);
      expect(sent(), ['urgent']);
    });

    test('leaves a paused queue paused behind the message', () async {
      final runtime = start(6304);
      await enqueue(6304, 'held');
      coordinator.pausePromptQueue(
        conversationId: 6304,
        mode: kChatRuntimeModeNormal,
      );
      await admit(6304, 'urgent');
      cancelReply.complete({'ok': true});
      await stop(6304, 'urgent');
      finish(6304, 'cancelled');
      await flush();
      expect(sent(), ['urgent']);
      replies.single.complete({
        'sessionId': 'session-6304',
        'stopReason': 'end_turn',
      });
      await flush();
      expect(sent(), ['urgent']);
      expect(runtime.promptQueuePaused, isTrue);
      expect(runtime.pendingPrompts.single.text, 'held');
    });

    test('a plain stop withdraws the send and keeps the message', () async {
      final runtime = start(6305);
      await admit(6305, 'urgent');
      coordinator.pausePromptQueue(
        conversationId: 6305,
        mode: kChatRuntimeModeNormal,
      );
      finish(6305, 'cancelled');
      await flush();
      expect(sent(), isEmpty);
      expect(runtime.promptQueuePaused, isTrue);
      expect(runtime.pendingPrompts.single.text, 'urgent');
    });

    test('two requests stop one turn and keep their order', () async {
      final runtime = start(6306);
      await admit(6306, 'first');
      await admit(6306, 'second');
      cancelReply.complete({'ok': true});
      await stop(6306, 'first');
      await stop(6306, 'second');
      expect(cancels(), 1);
      finish(6306, 'cancelled');
      await flush();
      expect(sent(), ['first']);
      expect(runtime.pendingPrompts.single.text, 'second');
    });
  });

  group('steering for every agent', () {
    const agentId = 'claude-code';

    /// Returns the outcomes: one entry once the steer has settled.
    List<Object> steer(int id) {
      final outcomes = <Object>[];
      coordinator
          .steerActivePrompt(
            conversationId: id,
            mode: kChatRuntimeModeNormal,
            agentId: agentId,
            text: 'steered',
            requestId: 'steer-$id',
            fallback: ChatQueuedPrompt(
              id: 'steer-$id',
              sessionId: 'session-$id',
              agentId: agentId,
              text: 'steered',
              conversationMode: 'normal',
            ),
          )
          .then<void>(outcomes.add, onError: outcomes.add);
      return outcomes;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 1));
      }
    }

    List<String> queued(ChatConversationRuntimeState runtime) =>
        runtime.pendingPrompts.map((item) => item.id).toList();

    String? receipt(int id) =>
        StorageService.getString('chat.pending_prompts.v1.$id.normal.steering');

    Iterable<MethodCall> prompts() =>
        calls.where((call) => call.method == 'session/prompt');

    Future<void> endTest(WidgetTester tester) async {
      coordinator.resetForTest();
      await tester.pump(const Duration(minutes: 1));
    }

    testWidgets('waits five minutes for the answer of a running turn', (
      tester,
    ) async {
      final runtime = start(6300);
      final outcomes = steer(6300);
      await settle(tester);
      expect((calls.single.arguments as Map)['agentId'], agentId);
      await tester.pump(const Duration(minutes: 5));
      expect(outcomes, isEmpty);
      expect(runtime.isSteeringInputPending, isTrue);
      expect(runtime.unconfirmedSteeringText, 'steered');

      replies.single.complete({'outcome': 'injected'});
      await tester.pump(const Duration(minutes: 1));
      expect(outcomes, isEmpty, reason: 'the echo has not arrived');
      echoSteering(6300, 'steer-6300', 'steered');
      await settle(tester);
      expect(outcomes, [true]);
      expect(runtime.unconfirmedSteeringText, isNull);
      expect(runtime.pendingPrompts, isEmpty);
      expect(receipt(6300), isNull);
      await endTest(tester);
    });

    final refusals = <String, void Function(Completer<Map<String, dynamic>>)>{
      'promptRequired': (reply) =>
          reply.complete({'outcome': 'promptRequired'}),
      'a discarded message': (reply) => reply.completeError(
        PlatformException(
          code: 'runtime_error',
          message:
              'The turn ended before the next step; '
              'the message was discarded',
        ),
      ),
    };
    for (final (index, refusal) in refusals.entries.indexed) {
      testWidgets('${refusal.key} returns to the front of the queue once', (
        tester,
      ) async {
        final id = 6310 + index;
        final runtime = start(id);
        final waiting = enqueue(id, 'earlier');
        await settle(tester);
        await waiting;
        final outcomes = steer(id);
        await settle(tester);
        refusal.value(replies.single);
        await settle(tester);
        expect(outcomes, [false]);
        expect(queued(runtime), ['steer-$id', 'earlier']);
        expect(runtime.unconfirmedSteeringText, isNull);
        expect(runtime.promptQueuePaused, isFalse);
        expect(receipt(id), isNull);

        finish(id, 'end_turn');
        await settle(tester);
        expect(prompts(), hasLength(1));
        expect(queued(runtime), ['earlier']);
        await endTest(tester);
      });
    }

    testWidgets('a turn that ends without an answer holds the message', (
      tester,
    ) async {
      final runtime = start(6320);
      final waiting = enqueue(6320, 'earlier');
      await settle(tester);
      await waiting;
      final outcomes = steer(6320);
      await settle(tester);
      finish(6320, 'end_turn');
      await tester.pump(const Duration(seconds: 9));
      expect(outcomes, isEmpty);
      expect(prompts(), isEmpty, reason: 'nothing may overtake the steer');
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      expect(outcomes, [false]);
      expect(queued(runtime), ['steer-6320', 'earlier']);
      expect(runtime.promptQueuePaused, isTrue);

      // A late answer changes nothing.
      replies.single.complete({'outcome': 'promptRequired'});
      await settle(tester);
      expect(queued(runtime), ['steer-6320', 'earlier']);
      expect(prompts(), isEmpty);
      await endTest(tester);
    });

    testWidgets('a stop during a steer keeps the discarded message', (
      tester,
    ) async {
      final runtime = start(6321);
      final outcomes = steer(6321);
      await settle(tester);
      coordinator.pausePromptQueue(
        conversationId: 6321,
        mode: kChatRuntimeModeNormal,
      );
      finish(6321, 'cancelled');
      refusals['a discarded message']!(replies.single);
      await settle(tester);
      expect(outcomes, [false]);
      expect(queued(runtime), ['steer-6321']);
      expect(prompts(), isEmpty);
      await endTest(tester);
    });

    testWidgets('an injected message without echo is shown at turn end', (
      tester,
    ) async {
      final runtime = start(6322);
      final outcomes = steer(6322);
      await settle(tester);
      replies.single.complete({'outcome': 'injected'});
      await settle(tester);
      finish(6322, 'end_turn');
      await settle(tester);
      expect(outcomes, [true]);
      expect(runtime.pendingPrompts, isEmpty);
      expect(prompts(), isEmpty);
      // The echo that arrives after all must not add a second bubble.
      echoSteering(6322, 'steer-6322', 'steered');
      await settle(tester);
      expect(
        runtime.messages.where((message) => message.text == 'steered'),
        hasLength(1),
      );
      await endTest(tester);
    });

    test('a crash between queue and receipt restores one message', () async {
      final runtime = start(6323);
      await enqueue(6323, 'returned');
      await StorageService.setJson(
        'chat.pending_prompts.v1.6323.normal.steering',
        {
          'id': 'returned',
          'text': 'returned',
          'sessionId': 'session-6323',
          'turnId': 'original-6323-ai',
        },
      );
      expect(queued(runtime), ['returned']);
      coordinator.resetForTest();
      final restored = coordinator.ensureEphemeralRuntime(
        conversationId: 6323,
        mode: kChatRuntimeModeNormal,
      );
      expect(queued(restored), ['returned']);
      expect(restored.unconfirmedSteeringText, isNull);
    });
  });

  group('queue for other agents', () {
    const mode = kChatRuntimeModeAgent;

    ChatConversationRuntimeState startAgent(int id, String agentId) {
      final runtime = coordinator.ensureEphemeralRuntime(
        conversationId: id,
        mode: mode,
      );
      coordinator.beginAcpTurn(
        taskId: 'original-$id-ai',
        conversationId: id,
        mode: mode,
      );
      coordinator.bindAcpSession(
        taskId: 'original-$id-ai',
        conversationId: id,
        mode: mode,
        sessionId: 'session-$id',
        agentId: agentId,
      );
      return runtime;
    }

    Future<void> enqueueFor(int id, String agentId) =>
        coordinator.enqueuePrompt(
          conversationId: id,
          mode: mode,
          prompt: ChatQueuedPrompt(
            id: 'draft-$id',
            sessionId: 'session-$id',
            agentId: agentId,
            text: 'next',
            conversationMode: 'agent',
            collaborationMode: 'plan',
          ),
        );

    void finishAgent(int id) => coordinator.applyAcpPromptResponse(
      taskId: 'original-$id-ai',
      conversationId: id,
      mode: mode,
      sessionId: 'session-$id',
      stopReason: 'end_turn',
    );

    ConversationModel owned(int id, String agentId) => ConversationModel(
      id: id,
      title: 't',
      status: 0,
      messageCount: 0,
      createdAt: 0,
      updatedAt: 0,
      agentId: agentId,
    );

    for (final (index, agentId) in [
      'claude-code',
      'codex-remote',
      'na-cloud',
    ].indexed) {
      test('$agentId gets its own prompt at turn end', () async {
        final id = 6200 + index;
        startAgent(id, agentId);
        await enqueueFor(id, agentId);
        expect(calls, isEmpty);
        finishAgent(id);
        await flush();
        expect(calls, hasLength(1));
        final args = calls.single.arguments as Map;
        expect(args['agentId'], agentId);
        expect(args['sessionId'], 'session-$id');
        expect(args['collaborationMode'], 'plan');
        expect(
          args['userMessageId'],
          agentId == 'na-cloud' ? 'draft-$id-user' : isNull,
        );
      });
    }

    test('a restored queue reopens its session before the prompt', () async {
      const id = 6210;
      startAgent(id, 'claude-code');
      await enqueueFor(id, 'claude-code');
      coordinator.resetForTest();
      final methods = <String>[];
      messenger.setMockMethodCallHandler(agentChannel, (call) async {
        final args = call.arguments as Map?;
        if (args?['sessionId'] == 'session-$id') methods.add(call.method);
        return <String, dynamic>{
          'sessionId': 'session-$id',
          'stopReason': 'end_turn',
        };
      });
      final restored = coordinator.ensureEphemeralRuntime(
        conversationId: id,
        mode: mode,
      );
      expect(restored.pendingPrompts.single.agentId, 'claude-code');
      expect(restored.pendingPrompts.single.collaborationMode, 'plan');
      expect(restored.promptQueuePaused, isTrue);
      coordinator.resumePromptQueue(conversationId: id, mode: mode);
      await flush();
      expect(methods, hasLength(2));
      expect(methods.first, isNot('session/prompt'));
      expect(methods.last, 'session/prompt');
    });

    test('a draft is held when the conversation moves to another agent', () async {
      const id = 6211;
      final runtime = startAgent(id, 'claude-code');
      await enqueueFor(id, 'claude-code');
      runtime.conversation = owned(id, 'codex');
      finishAgent(id);
      await flush();
      expect(calls, isEmpty);
      expect(runtime.pendingPrompts, hasLength(1));
      expect(runtime.promptQueuePaused, isTrue);
    });

    test('a draft cannot join a session of another agent', () async {
      const id = 6212;
      final runtime = startAgent(id, 'claude-code');
      await expectLater(enqueueFor(id, 'codex'), throwsStateError);
      expect(runtime.pendingPrompts, isEmpty);
    });
  });
}

class _BlockingFirstQueueWrite extends InMemorySharedPreferencesStore {
  _BlockingFirstQueueWrite(this.queueKey) : super.empty();
  final String queueKey;
  final entered = Completer<void>();
  final release = Completer<bool>();
  bool blocked = false;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (!blocked && key.endsWith(queueKey)) {
      blocked = true;
      entered.complete();
      if (!await release.future) return false;
    }
    return super.setValue(valueType, key, value);
  }
}
