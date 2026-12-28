part of 'chat_conversation_runtime_coordinator.dart';

/// The runtime can still hold the turn for a moment after its result arrived,
/// for example after Stop. A busy answer at that point is not a failure yet.
const Duration _kPendingConfigBusyRetryDelay = Duration(milliseconds: 200);
const int _kPendingConfigBusyRetries = 10;

/// A prompt waits this long for open choices. A hung Agent must not block it.
const Duration kSessionConfigSettleTimeout = Duration(seconds: 5);

/// The Agent keeps its settings until the running reply ends.
bool isAcpSessionBusyError(Object error) {
  final message = error is PlatformException ? error.message : '$error';
  return message?.trimLeft().startsWith('acp_session_busy:') ?? false;
}

enum ChatConfigChoiceRole { model, effort, other }

/// One option the user picked for one session of a Conversation.
@immutable
class ChatConfigChoice {
  const ChatConfigChoice({
    required this.sessionId,
    required this.agentId,
    required this.configId,
    required this.value,
    this.role = ChatConfigChoiceRole.other,
    this.providerProfileId,
    this.updatesSession = true,
    this.onSettled,
  });

  final String sessionId;
  final String? agentId;
  final String configId;
  final Object value;
  final ChatConfigChoiceRole role;

  /// Provider of a shared model. The conversation keeps it with the choice.
  final String? providerProfileId;

  /// False for a model of another provider: only the stored choice changes,
  /// and the next prompt of the conversation takes it.
  final bool updatesSession;

  /// Called once when a kept choice was applied (null) or failed (the error),
  /// before the next prompt is sent. A dropped choice is not reported.
  final void Function(Object? error)? onSettled;
}

/// Choices the Agent could not take during a reply. They wait in the runtime
/// of their Conversation and are applied once, when the reply ends.
extension ChatRuntimePendingConfigSupport
    on ChatConversationRuntimeCoordinator {
  /// Sends [choice] now. Returns null when the Agent is busy and the choice is
  /// kept for the end of the reply, or when a newer choice already replaced it.
  Future<Map<String, dynamic>?> chooseSessionConfig({
    required ChatConversationRuntimeState? runtime,
    required ChatConfigChoice choice,
    int? conversationId,
  }) {
    if (runtime == null) {
      return _sendConfigChoice(choice, conversationId, accept: () => true);
    }
    final serial = _nextConfigChoiceSerial(runtime, choice.configId);
    // Senders wait for this same future. The caller listens to it first, so it
    // has stored the accepted value before a waiting sender reads it.
    final request = _chooseRuntimeConfig(
      runtime,
      choice,
      conversationId,
      serial,
    );
    runtime._inFlightConfigChoices[request] = (choice.configId, serial);
    request.whenComplete(() {
      runtime._inFlightConfigChoices.remove(request);
      // A kept choice waited for this answer.
      applyPendingSessionConfig(runtime);
    }).ignore();
    return request;
  }

  Future<Map<String, dynamic>?> _chooseRuntimeConfig(
    ChatConversationRuntimeState runtime,
    ChatConfigChoice choice,
    int? conversationId,
    int serial,
  ) async {
    bool isLatest() =>
        _isCurrentRuntime(runtime) &&
        runtime._configChoiceSerials[choice.configId] == serial;
    try {
      final response = await _sendConfigChoice(
        choice,
        conversationId,
        accept: () {
          final accepted = runtime._acceptedConfigSerials[choice.configId] ?? 0;
          if (accepted > serial) return false;
          runtime._acceptedConfigSerials[choice.configId] = serial;
          return true;
        },
      );
      if (isLatest()) {
        runtime._pendingConfigChoices.remove(choice.configId);
        await _updateQueuedPromptConfig(runtime, choice);
        _notifyRuntimeListeners();
      }
      return response;
    } catch (error) {
      if (!isAcpSessionBusyError(error)) rethrow;
      if (isLatest()) _keepConfigChoice(runtime, choice);
      return null;
    }
  }

  /// Keeps [choice] for the end of the reply without asking the Agent.
  void deferSessionConfig({
    required ChatConversationRuntimeState runtime,
    required ChatConfigChoice choice,
  }) {
    _nextConfigChoiceSerial(runtime, choice.configId);
    _keepConfigChoice(runtime, choice);
  }

  /// Forgets a kept choice, because the user went back to the current value.
  void dropPendingSessionConfig({
    required ChatConversationRuntimeState runtime,
    required String configId,
  }) {
    runtime._acceptedConfigSerials[configId] = _nextConfigChoiceSerial(
      runtime,
      configId,
    );
    if (runtime._pendingConfigChoices.remove(configId) != null) {
      _notifyRuntimeListeners();
    }
  }

  /// Every sender awaits this before it reads model and effort. Returns null
  /// when no choice is open. After [kSessionConfigSettleTimeout] the open
  /// choices no longer hold back a prompt.
  Future<void>? settleSessionConfig(ChatConversationRuntimeState runtime) {
    if (runtime._inFlightConfigChoices.isEmpty &&
        applyPendingSessionConfig(runtime) == null) {
      return null;
    }
    return _settleOpenConfig(runtime).timeout(
      kSessionConfigSettleTimeout,
      onTimeout: () => _abandonOpenConfig(runtime),
    );
  }

  Future<void> _settleOpenConfig(ChatConversationRuntimeState runtime) async {
    while (runtime._inFlightConfigChoices.isNotEmpty) {
      await Future.wait([
        for (final request in runtime._inFlightConfigChoices.keys)
          // The caller of the choice reports its error.
          request.then<void>((_) {}, onError: (_) {}),
      ]);
    }
    // A refused choice is kept and still has to be applied.
    await applyPendingSessionConfig(runtime);
  }

  void _abandonOpenConfig(ChatConversationRuntimeState runtime) {
    // A late answer still counts for the prompts after this one, so an older
    // kept choice must not follow it.
    runtime._pendingConfigChoices.removeWhere(
      (configId, _) => _isNewestChoiceInFlight(runtime, configId),
    );
    runtime._inFlightConfigChoices.clear();
    if (runtime._pendingConfigApplication == null) {
      _notifyRuntimeListeners();
      return;
    }
    runtime._pendingConfigApplication = null;
    final choices = runtime._pendingConfigChoices.values.toList();
    runtime._pendingConfigChoices.clear();
    for (final choice in choices) {
      choice.onSettled?.call(
        TimeoutException(
          'The Agent did not answer',
          kSessionConfigSettleTimeout,
        ),
      );
    }
    _notifyRuntimeListeners();
  }

  /// Applies kept choices when no reply runs. Returns null when nothing waits,
  /// otherwise the one running application.
  Future<void>? applyPendingSessionConfig(
    ChatConversationRuntimeState runtime,
  ) {
    final running = runtime._pendingConfigApplication;
    if (running != null) return running;
    if (_nextPendingChoice(runtime) == null || runtime.hasInFlightTask) {
      return null;
    }
    return runtime._pendingConfigApplication = _runPendingConfig(runtime);
  }

  bool _isNewestChoiceInFlight(
    ChatConversationRuntimeState runtime,
    String configId,
  ) => runtime._inFlightConfigChoices.containsValue((
    configId,
    runtime._configChoiceSerials[configId] ?? 0,
  ));

  /// A kept choice waits for the answer to a newer one of the same option.
  ChatConfigChoice? _nextPendingChoice(ChatConversationRuntimeState runtime) =>
      runtime._pendingConfigChoices.values
          .where((choice) => !_isNewestChoiceInFlight(runtime, choice.configId))
          .firstOrNull;

  int _nextConfigChoiceSerial(
    ChatConversationRuntimeState runtime,
    String configId,
  ) => runtime._configChoiceSerials.update(
    configId,
    (value) => value + 1,
    ifAbsent: () => 1,
  );

  bool _isCurrentRuntime(ChatConversationRuntimeState runtime) => identical(
    runtimeFor(conversationId: runtime.conversationId, mode: runtime.mode),
    runtime,
  );

  void _keepConfigChoice(
    ChatConversationRuntimeState runtime,
    ChatConfigChoice choice,
  ) {
    runtime._pendingConfigChoices[choice.configId] = choice;
    _notifyRuntimeListeners();
    // The reply can end while the refusal is on its way.
    applyPendingSessionConfig(runtime);
  }

  /// Asks [accept] once the Agent took [choice]. Returns null, and leaves the
  /// stored choice alone, when the choice is outdated by then. The default for
  /// other conversations is never changed here.
  Future<Map<String, dynamic>?> _sendConfigChoice(
    ChatConfigChoice choice,
    int? conversationId, {
    required bool Function() accept,
  }) async {
    final response = choice.updatesSession
        ? await AgentRuntimeService.setSessionConfigOption(
            sessionId: choice.sessionId,
            conversationId: conversationId,
            agentId: choice.agentId,
            configId: choice.configId,
            value: choice.value,
          )
        : <String, dynamic>{'sessionId': choice.sessionId};
    if (!accept()) return null;
    final providerProfileId = choice.providerProfileId;
    if (providerProfileId != null && conversationId != null) {
      await ConversationModelOverrideService.saveOverride(
        ConversationModelOverride(
          conversationId: conversationId,
          providerProfileId: providerProfileId,
          modelId: choice.value.toString(),
        ),
      );
    }
    return response;
  }

  Future<void> _runPendingConfig(ChatConversationRuntimeState runtime) async {
    // Let the caller store this future before it can complete.
    await Future<void>.value();
    final application = runtime._pendingConfigApplication;
    // False after a sender gave up on this application.
    bool isActive() =>
        identical(runtime._pendingConfigApplication, application);
    var busyRetries = 0;
    try {
      while (isActive() &&
          _isCurrentRuntime(runtime) &&
          !runtime.hasInFlightTask) {
        final choice = _nextPendingChoice(runtime);
        if (choice == null) break;
        bool isNewest() =>
            identical(runtime._pendingConfigChoices[choice.configId], choice) &&
            !_isNewestChoiceInFlight(runtime, choice.configId);
        final owner = runtime.conversation?.agentId?.trim() ?? '';
        if (runtime.mode == kChatRuntimeModeAgent &&
            owner.isNotEmpty &&
            choice.agentId != null &&
            owner != choice.agentId) {
          runtime._pendingConfigChoices.remove(choice.configId);
          continue;
        }
        Object? failure;
        try {
          await _sendConfigChoice(
            choice,
            runtime.conversationId,
            accept: () {
              if (!isNewest()) return false;
              runtime._acceptedConfigSerials[choice.configId] =
                  runtime._configChoiceSerials[choice.configId]!;
              return true;
            },
          );
        } catch (error) {
          failure = error;
        }
        // A newer choice, a drop or a new session won during the call.
        if (!isNewest()) continue;
        if (failure != null &&
            isAcpSessionBusyError(failure) &&
            busyRetries++ < _kPendingConfigBusyRetries) {
          await Future<void>.delayed(_kPendingConfigBusyRetryDelay);
          continue;
        }
        runtime._pendingConfigChoices.remove(choice.configId);
        if (failure == null) await _updateQueuedPromptConfig(runtime, choice);
        choice.onSettled?.call(failure);
      }
    } finally {
      if (isActive()) {
        runtime._pendingConfigApplication = null;
        _notifyRuntimeListeners();
      }
    }
  }

  /// A queued prompt carries the model and effort of the moment it was queued.
  /// Sending the old value would undo the newer choice.
  Future<void> _updateQueuedPromptConfig(
    ChatConversationRuntimeState runtime,
    ChatConfigChoice choice,
  ) async {
    if (choice.role == ChatConfigChoiceRole.other) return;
    final key = choice.role == ChatConfigChoiceRole.model ? 'model' : 'effort';
    var changed = false;
    for (var i = 0; i < runtime.pendingPrompts.length; i++) {
      final prompt = runtime.pendingPrompts[i];
      if (prompt.sessionId != choice.sessionId) continue;
      runtime.pendingPrompts[i] = ChatQueuedPrompt.fromMap({
        ...prompt.toMap(),
        key: choice.value.toString(),
      });
      changed = true;
    }
    if (!changed) return;
    try {
      await _persistPromptQueue(runtime);
    } catch (error) {
      // The Agent already has the choice; only the stored draft is older.
      debugPrint('Queued prompt settings were not stored: $error');
    }
  }
}
