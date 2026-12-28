part of 'chat_page.dart';

extension _ChatPagePromptInput on _ChatPageStateBase {
  bool get _canSteerActivePrompt => _canAcceptActivePromptInput;

  bool get _canAcceptActivePromptInput =>
      (_activeAcpAgentId?.trim().isNotEmpty ?? false) &&
      _activeMode != ChatPageMode.openclaw &&
      _isAiResponding &&
      _editingUserMessageId == null &&
      !_hasPendingAgentUserInputRequest &&
      _activeRuntime?.activeAcpSessionId != null;

  ChatBusySendBehavior get _busySendBehavior =>
      ChatSendBehaviorSettings.resolve(_activeAcpAgentId);

  /// Applies a send to the running turn. A second tap on the same composer
  /// draft is ignored; an explicit [text] is a message of its own.
  Future<void> _sendComposerWhileBusy(
    ChatBusySendBehavior behavior, {
    String? text,
  }) async {
    if (text != null) {
      await _submitActivePromptInput(behavior: behavior, text: text);
      return;
    }
    if (_isSubmittingActiveComposer) return;
    _isSubmittingActiveComposer = true;
    try {
      await _submitActivePromptInput(behavior: behavior);
    } finally {
      _isSubmittingActiveComposer = false;
    }
  }

  /// Queues a message that cannot start because another turn is running. If
  /// that turn accepts no queue entries, the text returns to an empty composer.
  Future<void> _queueBlockedUserMessage(
    String text, {
    required List<Map<String, dynamic>> attachments,
    required bool clearComposer,
  }) async {
    final target = _conversationTargetRequestId;
    final canQueue = _canAcceptActivePromptInput;
    if (canQueue &&
        await _submitActivePromptInput(
          text: text,
          attachments: attachments,
          clearComposer: clearComposer,
        )) {
      return;
    }
    if (!mounted || target != _conversationTargetRequestId) return;
    if (!canQueue) {
      showToast(context.l10n.chatQueueUnavailable, type: ToastType.warning);
    }
    _returnTextToEmptyComposer(text);
  }

  void _returnTextToEmptyComposer(String text) {
    if (_messageController.text.isNotEmpty) return;
    _messageController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _modeState(_activeMode).draftMessage = text;
  }

  /// Returns whether the input was queued or handed to the running turn. The
  /// latter shows as waiting until the Agent answers, which can take minutes.
  Future<bool> _submitActivePromptInput({
    ChatBusySendBehavior behavior = ChatBusySendBehavior.queue,
    String? text,
    List<Map<String, dynamic>>? attachments,
    bool clearComposer = true,
  }) async {
    final runtime = _activeRuntime;
    final sessionId = runtime?.activeAcpSessionId;
    final agentId = _activeAcpAgentId;
    if (runtime == null || sessionId == null || agentId == null) return false;
    final inputValue = _messageController.value;
    final submittedText = (text ?? inputValue.text).trim();
    final submittedAttachments =
        attachments ??
        _pendingAttachments.map((item) => item.toMap()).toList(growable: false);
    if (submittedText.isEmpty && submittedAttachments.isEmpty) return false;
    final steer = behavior == ChatBusySendBehavior.steer;
    // Steering carries text only, and only where the harness declares it. One
    // message at a time can wait for the Agent; the next one is queued.
    final unconfirmed = runtime.unconfirmedSteeringText;
    final canSteer =
        steer &&
        !runtime.isSteeringInputPending &&
        (unconfirmed == null || unconfirmed == submittedText) &&
        submittedAttachments.isEmpty &&
        _canSteerActivePrompt &&
        _agentRuntimeStatus.acpCapabilities.steering;
    final stopAndSend = behavior == ChatBusySendBehavior.stopAndSend;
    final targetGeneration = _conversationTargetRequestId;
    final draftMode = _modeState(_activeMode);
    final requestId = 'input-${DateTime.now().microsecondsSinceEpoch}';
    final queued = ChatQueuedPrompt(
      id: requestId,
      sessionId: sessionId,
      agentId: agentId,
      text: submittedText,
      attachments: submittedAttachments,
      conversationMode: activeConversationModeValue.storageValue,
      model: _activeMode == ChatPageMode.agent
          ? selectAgentRequestModel(
              overrideModel: null,
              activeModel: _activeAgentModelId,
              activeModelSourceMatches:
                  _loadedAgentModelSourceKey == _activeAgentModelSourceKey,
            )
          : _activeDispatchSceneSelection?.modelId,
      effort: _activeMode == ChatPageMode.agent
          ? _activeAgentReasoningEffort
          : _activeConversationReasoningEffort,
      collaborationMode: _activeMode == ChatPageMode.agent
          ? _activeAgentCollaborationMode
          : null,
      approvalPolicy: _agentPermissionMode.approvalPolicy,
      approvalsReviewer: _agentPermissionMode.approvalsReviewer,
      sandboxPolicy: _agentPermissionMode.sandboxPolicy,
      terminalEnvironment: _buildAgentTerminalEnvironmentPayload(),
    );
    try {
      if (canSteer) {
        unawaited(_steerActivePrompt(runtime, queued, targetGeneration));
      } else {
        await _runtimeCoordinator.enqueuePrompt(
          conversationId: runtime.conversationId,
          mode: runtime.mode,
          prompt: queued,
          sendAfterStop: stopAndSend,
        );
      }
      if (stopAndSend) {
        unawaited(_stopForQueuedPrompt(runtime, requestId));
      }
      // Keep edits made during queue admission, and never clear another
      // conversation's composer after the page has switched targets.
      if (!mounted || targetGeneration != _conversationTargetRequestId) {
        return true;
      }
      setState(() {
        draftMode.consumeMessageAttachments(queued.attachments);
        if (clearComposer && _messageController.value == inputValue) {
          _messageController.clear();
          draftMode.draftMessage = '';
        }
      });
      if (steer && !canSteer) {
        showToast(context.l10n.chatSteerQueuedInstead);
      }
      return true;
    } catch (error) {
      if (mounted && targetGeneration == _conversationTargetRequestId) {
        showToast(formatAgentRuntimeErrorForUser(error), type: ToastType.error);
      }
      return false;
    }
  }

  /// Reports the outcome of a steer that outlives the send that started it.
  Future<void> _steerActivePrompt(
    ChatConversationRuntimeState runtime,
    ChatQueuedPrompt prompt,
    int targetGeneration,
  ) async {
    bool isCurrent() =>
        mounted && targetGeneration == _conversationTargetRequestId;
    try {
      final injected = await _runtimeCoordinator.steerActivePrompt(
        conversationId: runtime.conversationId,
        mode: runtime.mode,
        agentId: prompt.agentId,
        text: prompt.text,
        requestId: prompt.id,
        fallback: prompt,
      );
      if (!injected && isCurrent()) {
        showToast(context.l10n.chatSteerQueuedInstead);
      }
    } catch (error) {
      if (!isCurrent()) return;
      // An unconfirmed message stays visible above the composer.
      if (runtime.unconfirmedSteeringText != prompt.text) {
        _returnTextToEmptyComposer(prompt.text);
      }
      showToast(formatAgentRuntimeErrorForUser(error), type: ToastType.error);
    }
  }

  Future<void> _stopForQueuedPrompt(
    ChatConversationRuntimeState runtime,
    String promptId,
  ) async {
    final stopped = await _runtimeCoordinator.stopForQueuedPrompt(
      conversationId: runtime.conversationId,
      mode: runtime.mode,
      promptId: promptId,
    );
    if (!stopped && mounted) {
      showToast(context.l10n.chatStopFailedQueued, type: ToastType.error);
    }
  }

  Future<void> _editQueuedPrompt(
    ChatConversationRuntimeState runtime,
    ChatQueuedPrompt prompt,
  ) async {
    if (!_runtimeCoordinator.beginQueuedPromptEdit(
      conversationId: runtime.conversationId,
      mode: runtime.mode,
      promptId: prompt.id,
    )) {
      if (!runtime.pendingPrompts.any((item) => item.id == prompt.id)) {
        showToast(context.l10n.chatQueueAlreadySent);
      }
      return;
    }
    String? edited;
    try {
      var draft = prompt.text;
      edited = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(dialogContext.l10n.chatQueueEdit),
          content: TextFormField(
            key: const ValueKey('queued-prompt-editor'),
            initialValue: prompt.text,
            autofocus: true,
            minLines: 1,
            maxLines: 6,
            onChanged: (value) => draft = value,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(dialogContext.l10n.dialogCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(draft),
              child: Text(dialogContext.l10n.dialogSave),
            ),
          ],
        ),
      );
    } finally {
      try {
        await _runtimeCoordinator.endQueuedPromptEdit(
          conversationId: runtime.conversationId,
          mode: runtime.mode,
          promptId: prompt.id,
          text: edited,
        );
      } catch (error) {
        if (mounted) {
          showToast(
            formatAgentRuntimeErrorForUser(error),
            type: ToastType.error,
          );
        }
      }
    }
  }

  Widget? _buildPendingPromptQueue() {
    final runtime = _activeRuntime;
    if (runtime == null) return null;
    final unconfirmed = runtime.unconfirmedSteeringText;
    final waiting = runtime.isSteeringInputPending;
    if (runtime.pendingPrompts.isEmpty && unconfirmed == null) return null;
    final l10n = context.l10n;
    final palette = context.omniPalette;
    return Padding(
      key: const ValueKey('chat-prompt-queue'),
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (unconfirmed != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    waiting
                        ? l10n.chatSteeringWaiting
                        : l10n.chatSteeringUnconfirmed,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
                if (!waiting)
                  TextButton(
                    key: const ValueKey('chat-steering-receipt-dismiss'),
                    onPressed: () async {
                      try {
                        await _runtimeCoordinator.dismissUnconfirmedSteering(
                          conversationId: runtime.conversationId,
                          mode: runtime.mode,
                        );
                      } catch (error) {
                        if (mounted)
                          showToast(
                            formatAgentRuntimeErrorForUser(error),
                            type: ToastType.error,
                          );
                      }
                    },
                    child: Text(l10n.chatSteeringReviewed),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                unconfirmed,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: palette.textPrimary),
              ),
            ),
            if (!waiting)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.chatSteeringCheck,
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
              ),
          ],
          if (runtime.pendingPrompts.isNotEmpty)
            Row(
              children: [
                Icon(
                  LucideIcons.listOrdered,
                  size: 14,
                  color: palette.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    runtime.promptQueuePaused
                        ? l10n.chatQueuePaused
                        : l10n.chatQueueCount(runtime.pendingPrompts.length),
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
                if (runtime.promptQueuePaused && !runtime.hasInFlightTask)
                  TextButton(
                    key: const ValueKey('chat-prompt-queue-resume'),
                    onPressed: () => _runtimeCoordinator.resumePromptQueue(
                      conversationId: runtime.conversationId,
                      mode: runtime.mode,
                    ),
                    child: Text(l10n.chatQueueSendNow),
                  ),
              ],
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 100),
            child: ListView.builder(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              itemCount: runtime.pendingPrompts.length,
              itemBuilder: (context, index) {
                final prompt = runtime.pendingPrompts[index];
                return Row(
                  key: ValueKey('queued-prompt-${prompt.id}'),
                  children: [
                    Expanded(
                      child: Text(
                        prompt.text.isNotEmpty
                            ? prompt.text
                            : l10n.chatQueueAttachment,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      key: ValueKey('queued-prompt-edit-${prompt.id}'),
                      visualDensity: VisualDensity.compact,
                      tooltip: l10n.chatQueueEdit,
                      icon: const Icon(LucideIcons.pencil, size: 15),
                      onPressed: () =>
                          unawaited(_editQueuedPrompt(runtime, prompt)),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: l10n.chatQueueRemove,
                      icon: const Icon(LucideIcons.x, size: 15),
                      onPressed: () => _runtimeCoordinator.removeQueuedPrompt(
                        conversationId: runtime.conversationId,
                        mode: runtime.mode,
                        promptId: prompt.id,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
