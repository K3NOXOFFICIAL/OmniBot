part of 'chat_conversation_runtime_coordinator.dart';

const String _kXiaowanQueueAgentId = 'xiaowan-acp';
const String _kNaCloudQueueAgentId = 'na-cloud';
const String _kRemoteCodexQueueAgentId = 'codex-remote';

/// How long an Agent may still answer a steering request after its turn ended.
/// While the turn runs there is no limit: the answer may follow a long tool.
const Duration _kSteeringAnswerGrace = Duration(seconds: 10);

/// A frozen composer submission. This is not an ACP turn until dispatched.
@immutable
class ChatQueuedPrompt {
  ChatQueuedPrompt({
    required this.id,
    required this.sessionId,
    required this.agentId,
    required this.text,
    required this.conversationMode,
    List<Map<String, dynamic>> attachments = const [],
    this.model,
    this.effort,
    this.collaborationMode,
    this.approvalPolicy,
    this.approvalsReviewer,
    Map<String, dynamic>? sandboxPolicy,
    Map<String, String>? terminalEnvironment,
  }) : attachments = List.unmodifiable(
         attachments.map(
           (item) => Map<String, dynamic>.unmodifiable(
             jsonDecode(jsonEncode(item)) as Map<String, dynamic>,
           ),
         ),
       ),
       sandboxPolicy = sandboxPolicy == null
           ? null
           : Map<String, dynamic>.unmodifiable(
               jsonDecode(jsonEncode(sandboxPolicy)) as Map<String, dynamic>,
             ),
       terminalEnvironment = terminalEnvironment == null
           ? null
           : Map.unmodifiable(terminalEnvironment);

  final String id;
  final String sessionId;
  final String agentId;
  final String text;
  final String conversationMode;
  final List<Map<String, dynamic>> attachments;
  final String? model;
  final String? effort;
  final String? collaborationMode;
  final String? approvalPolicy;
  final String? approvalsReviewer;
  final Map<String, dynamic>? sandboxPolicy;
  final Map<String, String>? terminalEnvironment;

  ChatQueuedPrompt withText(String value) =>
      ChatQueuedPrompt.fromMap({...toMap(), 'text': value});

  Map<String, dynamic> toMap() => {
    'id': id,
    'sessionId': sessionId,
    'agentId': agentId,
    'text': text,
    'conversationMode': conversationMode,
    'attachments': attachments,
    'model': model,
    'effort': effort,
    'collaborationMode': collaborationMode,
    'approvalPolicy': approvalPolicy,
    'approvalsReviewer': approvalsReviewer,
    'sandboxPolicy': sandboxPolicy,
    'terminalEnvironment': terminalEnvironment,
  };

  factory ChatQueuedPrompt.fromMap(Map<String, dynamic> value) =>
      ChatQueuedPrompt(
        id: value['id'] as String,
        sessionId: value['sessionId'] as String,
        agentId: value['agentId'] as String,
        text: value['text'] as String,
        conversationMode: value['conversationMode'] as String,
        attachments: (value['attachments'] as List? ?? [])
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList(growable: false),
        model: value['model'] as String?,
        effort: value['effort'] as String?,
        collaborationMode: value['collaborationMode'] as String?,
        approvalPolicy: value['approvalPolicy'] as String?,
        approvalsReviewer: value['approvalsReviewer'] as String?,
        sandboxPolicy: (value['sandboxPolicy'] as Map?)
            ?.cast<String, dynamic>(),
        terminalEnvironment: (value['terminalEnvironment'] as Map?)
            ?.cast<String, String>(),
      );
}

extension ChatRuntimePromptInputSupport on ChatConversationRuntimeCoordinator {
  String _promptQueueStorageKey(ChatConversationRuntimeState runtime) =>
      'chat.pending_prompts.v1.${runtime.conversationId}.${runtime.mode}';

  void _restorePromptQueue(ChatConversationRuntimeState runtime) {
    try {
      final raw = StorageService.getString(_promptQueueStorageKey(runtime));
      final stored = raw == null
          ? <dynamic>[]
          : jsonDecode(raw) as List<dynamic>;
      for (final item in stored) {
        try {
          final prompt = ChatQueuedPrompt.fromMap(
            Map<String, dynamic>.from(item as Map),
          );
          if (prompt.agentId.isNotEmpty &&
              prompt.id.isNotEmpty &&
              prompt.sessionId.isNotEmpty) {
            runtime.pendingPrompts.add(prompt);
          }
        } catch (_) {
          /* Malformed drafts are never executable. */
        }
      }
      final receiptRaw = StorageService.getString(
        '${_promptQueueStorageKey(runtime)}.steering',
      );
      if (receiptRaw != null) {
        final receipt = jsonDecode(receiptRaw) as Map;
        // A receipt whose message already returned to the queue is spent.
        if (!runtime.pendingPrompts.any((item) => item.id == receipt['id'])) {
          runtime._unconfirmedSteeringInput = (
            id: receipt['id'] as String,
            text: receipt['text'] as String,
            sessionId: receipt['sessionId'] as String,
            turnId: receipt['turnId'] as String,
          );
        }
      }
    } catch (_) {
      /* Startup without initialized storage has no executable drafts. */
    }
    runtime.promptQueuePaused =
        runtime.pendingPrompts.isNotEmpty ||
        runtime._unconfirmedSteeringInput != null;
  }

  Future<void> _writePromptInputStorage(String key, Object? value) {
    final previous = _promptQueuePersistenceTails[key];
    Future<void> write() async {
      final saved = value == null
          ? await StorageService.remove(key)
          : await StorageService.setJson(key, value);
      if (!saved) throw StateError('Unable to save pending input.');
    }

    late final Future<void> next;
    next = (previous == null
            ? write()
            : previous.catchError((Object _) {}).then((_) => write()))
        .whenComplete(() {
          if (identical(_promptQueuePersistenceTails[key], next)) {
            _promptQueuePersistenceTails.remove(key);
          }
        });
    _promptQueuePersistenceTails[key] = next;
    return next;
  }

  Future<void> _persistPromptQueue(ChatConversationRuntimeState runtime) =>
      _writePromptInputStorage(
        _promptQueueStorageKey(runtime),
        runtime.pendingPrompts
            .map((item) => item.toMap())
            .toList(growable: false),
      );

  Future<void> _persistSteeringReceipt(ChatConversationRuntimeState runtime) {
    final receipt = runtime._unconfirmedSteeringInput;
    return _writePromptInputStorage(
      '${_promptQueueStorageKey(runtime)}.steering',
      receipt == null
          ? null
          : {
              'id': receipt.id,
              'text': receipt.text,
              'sessionId': receipt.sessionId,
              'turnId': receipt.turnId,
            },
    );
  }

  Future<void> dismissUnconfirmedSteering({
    required int conversationId,
    required String mode,
  }) async {
    final runtime = runtimeFor(conversationId: conversationId, mode: mode);
    if (runtime == null || runtime.isSteeringInputPending) return;
    await _writePromptInputStorage(
      '${_promptQueueStorageKey(runtime)}.steering',
      null,
    );
    runtime._unconfirmedSteeringInput = null;
    _notifyRuntimeListeners();
  }

  Future<void> clearPromptInputsForConversation(int conversationId) async {
    for (final runtime in _runtimes.values.where(
      (item) => item.conversationId == conversationId,
    )) {
      runtime._promptInputGeneration += 1;
      runtime.pendingPrompts.clear();
      runtime._sendAfterStop = null;
      runtime.promptQueuePaused = true;
      runtime._unconfirmedSteeringInput = null;
    }
    _notifyRuntimeListeners();
    for (final mode in [
      kChatRuntimeModeNormal,
      kChatRuntimeModeAgent,
      kChatRuntimeModeOpenClaw,
    ]) {
      final key = 'chat.pending_prompts.v1.$conversationId.$mode';
      await _writePromptInputStorage(key, null);
      await _writePromptInputStorage('$key.steering', null);
    }
  }

  void pausePromptQueue({required int conversationId, required String mode}) {
    final runtime = runtimeFor(conversationId: conversationId, mode: mode);
    if (runtime == null) return;
    // A plain stop also withdraws an earlier "stop and send now".
    runtime._sendAfterStop = null;
    runtime.promptQueuePaused = true;
    _notifyRuntimeListeners();
  }

  bool _hasSteeringEcho(
    ChatConversationRuntimeState runtime,
    String requestId,
  ) => runtime.messages.any(
    (message) => message.streamMeta?['steeringRequestId'] == requestId,
  );

  bool _isSteeredTurnRunning(
    ChatConversationRuntimeState runtime,
    String turnId,
  ) =>
      identical(
        runtimeFor(conversationId: runtime.conversationId, mode: runtime.mode),
        runtime,
      ) &&
      runtime.hasInFlightTask &&
      runtime.activeAcpTurnId == turnId;

  /// Waits for the Agent's answer as long as the steered turn runs, and for
  /// [_kSteeringAnswerGrace] after it ended.
  Future<Map<String, dynamic>> _awaitSteeringAnswer(
    ChatConversationRuntimeState runtime,
    String turnId,
    Future<Map<String, dynamic>> answer,
  ) async {
    final settled = Completer<Map<String, dynamic>>();
    Timer? grace;
    void observe() {
      if (grace != null || _isSteeredTurnRunning(runtime, turnId)) return;
      grace = Timer(_kSteeringAnswerGrace, () {
        if (!settled.isCompleted) settled.complete(const {});
      });
    }

    answer.then(
      (value) {
        if (!settled.isCompleted) settled.complete(value);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!settled.isCompleted) settled.completeError(error, stackTrace);
      },
    );
    addListener(observe);
    try {
      observe();
      return await settled.future;
    } finally {
      removeListener(observe);
      grace?.cancel();
    }
  }

  /// The Agent dropped the input without using it. The platform boundary keeps
  /// only the message of the JSON-RPC error, not its -32000 code.
  bool _isSteeringDiscarded(Object error) =>
      '$error'.toLowerCase().contains('the message was discarded');

  Future<void> _commitSteeringEcho(
    ChatConversationRuntimeState runtime,
    String requestId,
  ) async {
    final receipt = runtime._unconfirmedSteeringInput;
    if (receipt != null && !_hasSteeringEcho(runtime, requestId)) {
      final settled = Completer<void>();
      void observe() {
        if (!settled.isCompleted &&
            (_hasSteeringEcho(runtime, requestId) ||
                !_isSteeredTurnRunning(runtime, receipt.turnId))) {
          settled.complete();
        }
      }

      addListener(observe);
      try {
        observe();
        await settled.future;
      } finally {
        removeListener(observe);
      }
      if (!_hasSteeringEcho(runtime, requestId)) {
        // The Agent took the input, but events of an ended turn are fenced off.
        final messageId = '$requestId-user';
        runtime.messages.insert(
          0,
          ChatMessageModel(
            id: messageId,
            type: 1,
            user: 1,
            content: {'id': messageId, 'text': receipt.text},
            streamMeta: {
              'sessionId': receipt.sessionId,
              'turnId': receipt.turnId,
              'messageId': messageId,
              'kind': 'user_message',
              'steeringRequestId': requestId,
            },
          ),
        );
      }
    }
    await persistRuntimeConversation(
      conversationId: runtime.conversationId,
      mode: runtime.mode,
      persistMessages: true,
    );
    // History must be durable before the draft receipt or composer is cleared.
    await _writePromptInputStorage(
      '${_promptQueueStorageKey(runtime)}.steering',
      null,
    );
    if (runtime._unconfirmedSteeringInput?.id == requestId)
      runtime._unconfirmedSteeringInput = null;
  }

  /// With [sendAfterStop] the draft goes to the front and is sent as soon as
  /// the running turn ends; [stopForQueuedPrompt] then ends that turn. With
  /// [atFront] it only goes ahead of the drafts that wait for the turn end.
  Future<void> enqueuePrompt({
    required int conversationId,
    required String mode,
    required ChatQueuedPrompt prompt,
    bool sendAfterStop = false,
    bool atFront = false,
  }) {
    final runtime = runtimeFor(conversationId: conversationId, mode: mode);
    if (runtime == null ||
        !runtime.knownAcpSessionIds.contains(prompt.sessionId)) {
      return Future<void>.error(
        StateError('The conversation session is not ready.'),
      );
    }
    final sessionOwner = runtime.acpSessionAgentIds[prompt.sessionId];
    if ((sessionOwner != null && sessionOwner != prompt.agentId) ||
        _queuedAgentWasReplaced(runtime, prompt)) {
      return Future<void>.error(
        StateError('The conversation Agent has changed.'),
      );
    }
    final generation = runtime._promptInputGeneration;
    final runId = runtime.currentDispatchTurnId;
    final previous = runtime._promptAdmissionTail ?? Future<void>.value();
    final operation = previous.catchError((Object _) {}).then((_) async {
      if (runtime._promptInputGeneration != generation ||
          !identical(
            runtimeFor(conversationId: conversationId, mode: mode),
            runtime,
          )) {
        throw StateError(
          'The conversation has changed. Your draft is preserved.',
        );
      }
      if (runtime.pendingPrompts.any((item) => item.id == prompt.id)) return;
      // The visible draft has not been admitted until its durable write
      // succeeds. A simultaneous PromptResponse must not drain it early.
      runtime._pendingPromptAdmissions.add(prompt.id);
      if (sendAfterStop || atFront) {
        // A second request waits right behind the one already stopping the run.
        final waiting = runtime._sendAfterStop;
        runtime.pendingPrompts.insert(
          waiting == null
              ? 0
              : 1 +
                    runtime.pendingPrompts.indexWhere(
                      (item) => item.id == waiting.promptId,
                    ),
          prompt,
        );
        if (sendAfterStop) {
          runtime._sendAfterStop ??= (promptId: prompt.id, runId: runId);
        }
      } else {
        runtime.pendingPrompts.add(prompt);
      }
      _notifyRuntimeListeners();
      try {
        await _persistPromptQueue(runtime);
      } catch (_) {
        runtime.pendingPrompts.removeWhere((item) => item.id == prompt.id);
        _withdrawSendAfterStop(runtime, prompt.id);
        // Ordered cleanup also removes this rejected draft from snapshots
        // that another already-admitted prompt may have captured meanwhile.
        try {
          await _persistPromptQueue(runtime);
        } catch (_) {}
        rethrow;
      } finally {
        runtime._pendingPromptAdmissions.remove(prompt.id);
        _notifyRuntimeListeners();
      }
      unawaited(_drainQueuedPrompts(runtime));
    });
    runtime._promptAdmissionTail = operation;
    return operation;
  }

  void removeQueuedPrompt({
    required int conversationId,
    required String mode,
    required String promptId,
  }) {
    final runtime = runtimeFor(conversationId: conversationId, mode: mode);
    if (runtime == null) return;
    runtime.pendingPrompts.removeWhere((item) => item.id == promptId);
    _withdrawSendAfterStop(runtime, promptId);
    unawaited(
      _persistPromptQueue(runtime).catchError((Object error) {
        debugPrint('Unable to persist prompt queue removal: $error');
      }),
    );
    _notifyRuntimeListeners();
  }

  /// Moves a waiting draft to the front and sends it as soon as no turn runs,
  /// also from a paused queue. [stopForQueuedPrompt] then ends a running turn.
  /// Returns false once the draft was dispatched, or while it is being edited,
  /// and throws when its Agent no longer owns the conversation.
  bool prioritizeQueuedPrompt({
    required int conversationId,
    required String mode,
    required String promptId,
  }) {
    final runtime = runtimeFor(conversationId: conversationId, mode: mode);
    if (runtime == null) return false;
    final index = runtime.pendingPrompts.indexWhere(
      (item) => item.id == promptId,
    );
    if (index == -1 || runtime._pendingPromptAdmissions.contains(promptId)) {
      return false;
    }
    if (_queuedAgentWasReplaced(runtime, runtime.pendingPrompts[index])) {
      throw StateError('The conversation Agent has changed.');
    }
    final waiting = runtime._sendAfterStop;
    if (waiting?.promptId == promptId) return true;
    final prompt = runtime.pendingPrompts.removeAt(index);
    // A second request waits right behind the one already stopping the run.
    runtime.pendingPrompts.insert(
      waiting == null
          ? 0
          : 1 +
                runtime.pendingPrompts.indexWhere(
                  (item) => item.id == waiting.promptId,
                ),
      prompt,
    );
    runtime._sendAfterStop ??= (
      promptId: promptId,
      runId: runtime.currentDispatchTurnId,
    );
    unawaited(
      _persistPromptQueue(runtime).catchError((Object error) {
        debugPrint('Unable to persist prompt queue order: $error');
      }),
    );
    _notifyRuntimeListeners();
    unawaited(_drainQueuedPrompts(runtime));
    return true;
  }

  void _withdrawSendAfterStop(
    ChatConversationRuntimeState runtime,
    String promptId,
  ) {
    if (runtime._sendAfterStop?.promptId == promptId) {
      runtime._sendAfterStop = null;
    }
  }

  /// Requests the official cancel for the run that a draft admitted with
  /// `sendAfterStop` waits for. The draft is sent by the end of that run, never
  /// here. Returns false when the cancel failed; the draft then stays queued
  /// like any other.
  Future<bool> stopForQueuedPrompt({
    required int conversationId,
    required String mode,
    required String promptId,
  }) async {
    final runtime = runtimeFor(conversationId: conversationId, mode: mode);
    final request = runtime?._sendAfterStop;
    if (runtime == null ||
        request == null ||
        request.promptId != promptId ||
        !runtime.hasInFlightTask ||
        runtime.currentDispatchTurnId != request.runId) {
      // The run already ended, or an earlier request is stopping it.
      return true;
    }
    final prompt = runtime.pendingPrompts.firstWhere(
      (item) => item.id == promptId,
    );
    final identity = runtime.activeRunIdentity;
    try {
      await AgentRuntimeService.cancelPrompt(
        agentId: prompt.agentId,
        conversationId: prompt.agentId == _kRemoteCodexQueueAgentId
            ? null
            : conversationId,
        sessionId: identity?.normalizedSessionId ?? prompt.sessionId,
        promptId: identity?.normalizedTurnId,
      );
      return true;
    } catch (error) {
      debugPrint('ACP cancellation failed: $error');
      // The run may have ended before the cancel reported its failure.
      if (runtime._sendAfterStop?.promptId != promptId) return true;
      runtime._sendAfterStop = null;
      _notifyRuntimeListeners();
      return false;
    }
  }

  /// Holds a queued draft while the user edits it, so a turn that ends
  /// meanwhile cannot send the old text. Returns false once it was dispatched.
  bool beginQueuedPromptEdit({
    required int conversationId,
    required String mode,
    required String promptId,
  }) {
    final runtime = runtimeFor(conversationId: conversationId, mode: mode);
    if (runtime == null ||
        !runtime.pendingPrompts.any((item) => item.id == promptId)) {
      return false;
    }
    return runtime._pendingPromptAdmissions.add(promptId);
  }

  /// Releases the hold, applying [text] in place when the edit was saved.
  Future<void> endQueuedPromptEdit({
    required int conversationId,
    required String mode,
    required String promptId,
    String? text,
  }) async {
    final runtime = runtimeFor(conversationId: conversationId, mode: mode);
    if (runtime == null) return;
    final index = runtime.pendingPrompts.indexWhere(
      (item) => item.id == promptId,
    );
    try {
      if (index != -1 && text != null) {
        final previous = runtime.pendingPrompts[index];
        if (text.trim().isNotEmpty || previous.attachments.isNotEmpty) {
          runtime.pendingPrompts[index] = previous.withText(text.trim());
          _notifyRuntimeListeners();
          await _persistPromptQueue(runtime);
        }
      }
    } finally {
      runtime._pendingPromptAdmissions.remove(promptId);
      _notifyRuntimeListeners();
      unawaited(_drainQueuedPrompts(runtime));
    }
  }

  void resumePromptQueue({required int conversationId, required String mode}) {
    final runtime = runtimeFor(conversationId: conversationId, mode: mode);
    if (runtime == null) return;
    runtime.promptQueuePaused = false;
    _notifyRuntimeListeners();
    unawaited(_drainQueuedPrompts(runtime));
  }

  /// Adds [text] to the running turn and returns whether the Agent took it.
  /// The answer can take as long as the turn. When the Agent did not take the
  /// input, [fallback] has been queued by the time this returns false.
  Future<bool> steerActivePrompt({
    required int conversationId,
    required String mode,
    required String agentId,
    required String text,
    required String requestId,
    ChatQueuedPrompt? fallback,
  }) async {
    final runtime = runtimeFor(conversationId: conversationId, mode: mode);
    Future<bool> queueInstead() async {
      if (fallback != null) {
        await enqueuePrompt(
          conversationId: conversationId,
          mode: mode,
          prompt: fallback,
        );
      }
      return false;
    }

    if (runtime == null || runtime.isSteeringInputPending) {
      return queueInstead();
    }
    final sessionId = runtime.activeAcpSessionId;
    final turnId = runtime.activeAcpTurnId;
    final prior = runtime._unconfirmedSteeringInput;
    final retrying = prior != null && prior.text == text;
    if (prior != null && !retrying) {
      throw StateError(
        _isEnglish
            ? 'Review the unconfirmed follow-up before adding another.'
            : '请先查看待确认的补充，再添加新要求。',
      );
    }
    if (retrying && _hasSteeringEcho(runtime, prior.id)) {
      await _commitSteeringEcho(runtime, prior.id);
      return true;
    }
    if (retrying && (sessionId != prior.sessionId || turnId != prior.turnId)) {
      throw StateError(
        'The previous input has not been confirmed. Check the conversation before sending it again.',
      );
    }
    if (!runtime.hasInFlightTask || sessionId == null || turnId == null) {
      return queueInstead();
    }
    final generation = runtime._promptInputGeneration;
    runtime.isSteeringInputPending = true;
    final effectiveRequestId = retrying ? prior.id : requestId;
    runtime._unconfirmedSteeringInput = (
      id: effectiveRequestId,
      text: text,
      sessionId: sessionId,
      turnId: turnId,
    );
    _notifyRuntimeListeners();
    try {
      var uncertain = false;
      try {
        // Preserve the exact input before the RPC can consume it. Recovery only
        // offers this as an unconfirmed draft, never as an automatic new prompt.
        await _persistSteeringReceipt(runtime);
        // A message steered out of the queue must not stay executable there: a
        // restart would drop the receipt and send it a second time.
        if (runtime.pendingPrompts.any((item) => item.id == requestId)) {
          runtime.pendingPrompts.removeWhere((item) => item.id == requestId);
          _notifyRuntimeListeners();
          await _persistPromptQueue(runtime);
        }
        final result = await _awaitSteeringAnswer(
          runtime,
          turnId,
          AgentRuntimeService.steerSession(
            conversationId: conversationId,
            sessionId: sessionId,
            expectedTurnId: turnId,
            requestId: effectiveRequestId,
            agentId: agentId,
            text: text,
          ),
        );
        if (result['outcome'] == 'injected') {
          await _commitSteeringEcho(runtime, effectiveRequestId);
          return true;
        }
        if (result['outcome'] != 'promptRequired' || retrying) {
          throw StateError(
            'The active input was not acknowledged. Your draft is preserved.',
          );
        }
      } catch (error) {
        if (_hasSteeringEcho(runtime, effectiveRequestId)) {
          await _commitSteeringEcho(runtime, effectiveRequestId);
          return true;
        }
        uncertain = !_isSteeringDiscarded(error);
        // An earlier attempt may have reached the Agent, and a running turn can
        // still take the input: only the user can decide about those.
        if (retrying ||
            (uncertain &&
                (fallback == null || _isSteeredTurnRunning(runtime, turnId)))) {
          rethrow;
        }
      }
      // A deleted conversation has withdrawn its inputs.
      if (runtime._promptInputGeneration == generation) {
        await _returnSteeringToQueue(runtime, fallback, hold: uncertain);
      }
      return false;
    } finally {
      runtime.isSteeringInputPending = false;
      _notifyRuntimeListeners();
      unawaited(_drainQueuedPrompts(runtime));
    }
  }

  /// The queue entry is durable before the receipt goes, so a crash in between
  /// leaves both and [_restorePromptQueue] keeps one. With [hold] nobody knows
  /// whether the Agent used the input, so it waits for an explicit resume.
  Future<void> _returnSteeringToQueue(
    ChatConversationRuntimeState runtime,
    ChatQueuedPrompt? prompt, {
    required bool hold,
  }) async {
    final receipt = runtime._unconfirmedSteeringInput;
    runtime._unconfirmedSteeringInput = null;
    if (hold) runtime.promptQueuePaused = true;
    if (prompt != null) {
      try {
        await enqueuePrompt(
          conversationId: runtime.conversationId,
          mode: runtime.mode,
          prompt: prompt,
          atFront: true,
        );
      } catch (_) {
        runtime._unconfirmedSteeringInput = receipt;
        rethrow;
      }
    }
    await _persistSteeringReceipt(runtime);
  }

  void _settleQueuedPrompts(
    ChatConversationRuntimeState runtime, {
    String? sessionId,
    String? stopReason,
    String? error,
  }) {
    final successful =
        (runtime.pendingPrompts.isEmpty ||
            runtime.pendingPrompts.first.sessionId == sessionId) &&
        (error == null || error.trim().isEmpty) &&
        const {
          'end_turn',
          'completed',
          'complete',
          'success',
        }.contains(stopReason?.trim().toLowerCase());
    if (!successful && runtime._sendAfterStop == null) {
      runtime.promptQueuePaused = true;
      return;
    }
    // Do not revive a queue that the user already stopped or that previously
    // failed. Explicit Resume is the only way out of its paused state.
    unawaited(_drainQueuedPrompts(runtime));
  }

  /// A Harness switch rebinds the Conversation to another Agent. Drafts of the
  /// previous Agent stay visible and paused instead of being sent anywhere.
  bool _queuedAgentWasReplaced(
    ChatConversationRuntimeState runtime,
    ChatQueuedPrompt prompt,
  ) {
    if (runtime.mode != kChatRuntimeModeAgent) return false;
    final owner = runtime.conversation?.agentId?.trim() ?? '';
    return owner.isNotEmpty && owner != prompt.agentId;
  }

  /// Restores a session this process has not opened yet, for example when a
  /// persisted queue is resumed after an app restart.
  Future<void> _reopenQueuedSession(ChatQueuedPrompt prompt) async {
    final loaded = await AgentRuntimeService.readSession(
      sessionId: prompt.sessionId,
      agentId: prompt.agentId,
      includeHistory: false,
      conversationMode: prompt.conversationMode,
    );
    final sessionId = (loaded['sessionId'] ?? loaded['threadId'])?.toString();
    if (sessionId != prompt.sessionId) {
      throw StateError('The queued ACP session could not be restored');
    }
  }

  Future<void> _drainQueuedPrompts(ChatConversationRuntimeState runtime) async {
    // An explicit "stop and send now" also leaves a paused queue.
    bool isHeld(String promptId) =>
        runtime.promptQueuePaused &&
        runtime._sendAfterStop?.promptId != promptId;
    bool hasPromptReservation() => _taskBindings.values.any(
      (binding) =>
          binding.conversationId == runtime.conversationId &&
          binding.mode == runtime.mode,
    );
    // A pending steer settles first: its message may return to the front.
    if (runtime._drainingPromptQueue ||
        runtime.isSteeringInputPending ||
        runtime.hasInFlightTask ||
        hasPromptReservation() ||
        runtime.pendingPrompts.isEmpty ||
        isHeld(runtime.pendingPrompts.first.id) ||
        runtime._pendingPromptAdmissions.contains(
          runtime.pendingPrompts.first.id,
        ))
      return;
    runtime._drainingPromptQueue = true;
    try {
      while (!runtime.isSteeringInputPending &&
          !runtime.hasInFlightTask &&
          !hasPromptReservation() &&
          runtime.pendingPrompts.isNotEmpty &&
          !isHeld(runtime.pendingPrompts.first.id) &&
          !runtime._pendingPromptAdmissions.contains(
            runtime.pendingPrompts.first.id,
          ) &&
          identical(
            runtimeFor(
              conversationId: runtime.conversationId,
              mode: runtime.mode,
            ),
            runtime,
          )) {
        if (_queuedAgentWasReplaced(runtime, runtime.pendingPrompts.first)) {
          runtime._sendAfterStop = null;
          runtime.promptQueuePaused = true;
          return;
        }
        // Settings chosen during the reply come first. The queue can change
        // meanwhile, so every condition above is checked again.
        final pendingConfig = settleSessionConfig(runtime);
        if (pendingConfig != null) {
          await pendingConfig;
          continue;
        }
        final prompt = runtime.pendingPrompts.removeAt(0);
        final needsReopen =
            prompt.agentId != _kXiaowanQueueAgentId &&
            !runtime.knownAcpSessionIds.contains(prompt.sessionId);
        final inputGeneration = runtime._promptInputGeneration;
        final taskId = '${prompt.id}-ai';
        final userId = '${prompt.id}-user';
        // Reserve synchronously, before persistence, so a second drain or
        // composer send cannot claim this session during an await.
        beginAcpTurn(
          taskId: taskId,
          conversationId: runtime.conversationId,
          mode: runtime.mode,
        );
        bindAcpSession(
          taskId: taskId,
          conversationId: runtime.conversationId,
          mode: runtime.mode,
          sessionId: prompt.sessionId,
          agentId: prompt.agentId,
        );
        if (!runtime.messages.any((message) => message.id == userId)) {
          runtime.messages.insert(
            0,
            ChatMessageModel(
              id: userId,
              type: 1,
              user: 1,
              content: {
                'id': userId,
                'text': prompt.text,
                if (prompt.attachments.isNotEmpty)
                  'attachments': prompt.attachments,
              },
            ),
          );
        }
        _notifyRuntimeListeners();
        try {
          // Remote Codex owns its own history, as for a direct send.
          if (prompt.agentId != _kRemoteCodexQueueAgentId) {
            await persistRuntimeConversation(
              conversationId: runtime.conversationId,
              mode: runtime.mode,
              persistMessages: true,
            );
          }
          // Commit the host user item before removing the draft from durable
          // storage; a crash then leaves recoverable history, never an
          // automatically replayed request.
          await _persistPromptQueue(runtime);
          if (needsReopen &&
              !isHeld(prompt.id) &&
              runtime._promptInputGeneration == inputGeneration) {
            await _reopenQueuedSession(prompt);
          }
          if (!isTaskActive(
            taskId: taskId,
            conversationId: runtime.conversationId,
            mode: runtime.mode,
          ))
            return;
          if (runtime._promptInputGeneration != inputGeneration ||
              !identical(
                runtimeFor(
                  conversationId: runtime.conversationId,
                  mode: runtime.mode,
                ),
                runtime,
              )) {
            unregisterTask(
              taskId,
              conversationId: runtime.conversationId,
              mode: runtime.mode,
            );
            return;
          }
          if (isHeld(prompt.id)) {
            // Stop won while the host was persisting preparation. No ACP
            // request exists yet: release only that local reservation and
            // preserve the stable draft/user id for an explicit resume.
            runtime.pendingPrompts.insert(0, prompt);
            unregisterTask(
              taskId,
              conversationId: runtime.conversationId,
              mode: runtime.mode,
            );
            await _persistPromptQueue(runtime);
            return;
          }
          _withdrawSendAfterStop(runtime, prompt.id);
          final result = await AgentRuntimeService.promptSession(
            conversationId: runtime.conversationId,
            sessionId: prompt.sessionId,
            requestId: taskId,
            userMessageId:
                prompt.agentId == _kXiaowanQueueAgentId ||
                    prompt.agentId == _kNaCloudQueueAgentId
                ? userId
                : null,
            agentId: prompt.agentId,
            text: prompt.text,
            attachments: prompt.attachments,
            conversationMode: prompt.conversationMode,
            model: prompt.model,
            effort: prompt.effort,
            collaborationMode: prompt.collaborationMode,
            approvalPolicy: prompt.approvalPolicy,
            approvalsReviewer: prompt.approvalsReviewer,
            sandboxPolicy: prompt.sandboxPolicy,
            terminalEnvironment: prompt.terminalEnvironment,
          );
          applyAcpPromptResponse(
            taskId: taskId,
            conversationId: runtime.conversationId,
            mode: runtime.mode,
            sessionId: result['sessionId']?.toString() ?? prompt.sessionId,
            turnId: (result['turnId'] ?? result['promptId'])?.toString(),
            stopReason: (result['stopReason'] ?? result['status'])?.toString(),
            error: result['error']?.toString(),
          );
        } catch (error) {
          _withdrawSendAfterStop(runtime, prompt.id);
          applyAcpPromptResponse(
            taskId: taskId,
            conversationId: runtime.conversationId,
            mode: runtime.mode,
            sessionId: prompt.sessionId,
            stopReason: 'error',
            error: formatAgentRuntimeErrorForUser(error),
          );
        }
      }
    } finally {
      runtime._drainingPromptQueue = false;
      _notifyRuntimeListeners();
    }
  }
}
