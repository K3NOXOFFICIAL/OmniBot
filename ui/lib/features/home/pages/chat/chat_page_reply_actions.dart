part of 'chat_page.dart';

const int _kReplyQuoteLength = 300;

extension _ChatPageReplyActions on _ChatPageStateBase {
  /// Delete and Branch change the stored local history. Sessions that keep
  /// their own history on another side would bring the deleted part back.
  /// A temporary chat has no stored history that a new session could start from.
  bool get _canEditHistory =>
      !_isAiResponding &&
      !isEphemeralConversation(
        _currentConversationId ?? 0,
        activeConversationModeValue,
      ) &&
      _activeMode != ChatPageMode.openclaw &&
      !_isOpenClawSurface &&
      (_activeMode != ChatPageMode.agent ||
          (!_activeAgentTargetIsRemote &&
              !_isRemoteCodexRuntimeActiveForMode(ChatPageMode.agent) &&
              _activeAcpAgentId != 'na-cloud'));

  ChatMessageModel? get _latestUserMessage =>
      _messages.where((message) => message.user == 1).firstOrNull;

  ChatReplyCapabilities? _replyCapabilitiesFor(
    ChatMessageModel message,
    bool isLatest,
  ) {
    final idle = !_isAiResponding;
    // This turn is still being written.
    if (isLatest && !idle) return null;
    final hasText = !message.isHistoryPayloadOffloaded;
    final prompt = isLatest ? _latestUserMessage : null;
    final capabilities = (
      copy: hasText,
      regenerate: prompt != null && _canRetryUserMessage(prompt),
      // The latest reply needs no quote.
      restyle: idle && (hasText || isLatest),
      branch: _canEditHistory && _currentConversationId != null,
      delete: _canEditHistory,
    );
    return capabilities.copy || capabilities.restyle || capabilities.delete
        ? capabilities
        : null;
  }

  Future<void> _handleReplyAction(
    ChatMessageModel message,
    ChatReplyAction action,
  ) async {
    // Another chat or a new turn can replace this reply while its menu is open.
    if (!_messages.any((item) => item.id == message.id) ||
        (action == ChatReplyAction.regenerate && !_isInLatestTurn(message))) {
      return;
    }
    switch (action) {
      case ChatReplyAction.copy:
        await _copyUserMessageText((message.text ?? '').trim());
      case ChatReplyAction.regenerate:
        await _runMessageAction(() async {
          final prompt = _latestUserMessage;
          if (prompt != null) await _retryUserMessage(prompt, copyText: false);
        });
      case ChatReplyAction.branch:
        await _runMessageAction(() => _branchFromReply(message));
      case ChatReplyAction.delete:
        await _deleteMessage(message);
      case ChatReplyAction.shorter ||
          ChatReplyAction.easier ||
          ChatReplyAction.detailed ||
          ChatReplyAction.bullets ||
          ChatReplyAction.steps ||
          ChatReplyAction.friendly ||
          ChatReplyAction.formal:
        await _runMessageAction(
          () => _retryUserMessageText(_stylePrompt(message, action)),
        );
    }
  }

  /// A second tap must not repeat an action that is still running here.
  Future<void> _runMessageAction(Future<void> Function() action) async {
    final target = _conversationTargetRequestId;
    if (_isAiResponding || !_messageActionInFlightTargetIds.add(target)) return;
    try {
      await action();
    } finally {
      _messageActionInFlightTargetIds.remove(target);
    }
  }

  bool _isInLatestTurn(ChatMessageModel message) => _messages
      .takeWhile((item) => item.id != message.id)
      .every((item) => item.user != 1);

  String _stylePrompt(ChatMessageModel message, ChatReplyAction action) {
    final l10n = context.l10n;
    final style = switch (action) {
      ChatReplyAction.shorter => l10n.chatStyleShorter,
      ChatReplyAction.easier => l10n.chatStyleEasier,
      ChatReplyAction.detailed => l10n.chatStyleDetailed,
      ChatReplyAction.bullets => l10n.chatStyleBullets,
      ChatReplyAction.steps => l10n.chatStyleSteps,
      ChatReplyAction.friendly => l10n.chatStyleFriendly,
      _ => l10n.chatStyleFormal,
    };
    if (_isInLatestTurn(message)) return l10n.chatStylePromptLast(style);
    final text = (message.text ?? '').trim().characters;
    final quote = text.length > _kReplyQuoteLength
        ? '${text.take(_kReplyQuoteLength)}…'
        : '$text';
    return '${l10n.chatStylePromptEarlier(style)}\n\n'
        '${quote.split('\n').map((line) => '> $line').join('\n')}';
  }

  Future<void> _deleteMessage(ChatMessageModel message) => _runMessageAction(
    () async {
      final l10n = context.l10n;
      final wholeTurn = message.user == 1;
      final target = _conversationTargetRequestId;
      final confirmed = await AppDialog.confirm(
        context,
        title: wholeTurn ? l10n.chatDeleteTurnTitle : l10n.chatDeleteReplyTitle,
        content: wholeTurn ? l10n.chatDeleteTurnBody : l10n.chatDeleteReplyBody,
        confirmText: l10n.chatMessageDelete,
        confirmButtonColor: Theme.of(context).colorScheme.error,
      );
      if (confirmed != true || !_isConversationTargetRequestCurrent(target)) {
        return;
      }
      final messageIds = await _loadTurnEntries(
        message.id,
        includeUserMessages: wholeTurn,
      );
      if (!_isConversationTargetRequestCurrent(target)) return;
      if (messageIds == null) {
        showToast(
          l10n.chatDeleteFailed(l10n.chatDeleteHistoryUnavailable),
          type: ToastType.error,
        );
        return;
      }
      // The state can change while the dialog is open or a page loads.
      if (messageIds.isEmpty || !_canEditHistory) return;
      await _removeMessages(
        messageIds,
        forgetAgentContext: true,
        failureText: (error) =>
            l10n.chatDeleteFailed(_messageActionErrorText(error)),
      );
    },
  );

  /// Loads older pages until the whole turn is known; null if a page failed.
  Future<List<String>?> _loadTurnEntries(
    String messageId, {
    required bool includeUserMessages,
  }) async {
    final target = _conversationTargetRequestId;
    while (_isConversationTargetRequestCurrent(target)) {
      final turn = chatTurnEntries(
        _messages,
        messageId: messageId,
        includeUserMessages: includeUserMessages,
      );
      if (turn.startLoaded || !hasMoreMessages) return turn.messageIds;
      if (isLoadingMore) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        continue;
      }
      final offset = messageOffset;
      await loadMoreMessages();
      if (hasMoreMessages && messageOffset == offset) return null;
    }
    return null;
  }

  /// Agent, folder and model of the chat stay; only the session is gone.
  void _dropCachedAgentSession(ChatPageMode mode) {
    if (mode == ChatPageMode.agent) {
      _activeAgentThreadId = null;
      _activeAgentTurnId = null;
    } else {
      _normalAcpSessionId = null;
      _normalAcpSessionConversationId = null;
      _normalAcpTurnId = null;
    }
    unawaited(_persistVisibleThreadTargetIfNeeded());
  }

  Future<void> _branchFromReply(ChatMessageModel message) async {
    final conversationId = _currentConversationId;
    if (conversationId == null || !_canEditHistory) return;
    final l10n = context.l10n;
    final target = _conversationTargetRequestId;
    final agentPreferences = _agentPreferencesOf(conversationId);
    try {
      final branch = await ConversationService.branchConversation(
        conversationId: conversationId,
        mode: activeConversationModeValue,
        // Also the tool cards after the last text, so no tool step is cut.
        throughMessageId: chatTurnEntries(
          _messages,
          messageId: message.id,
          includeUserMessages: true,
        ).messageIds.first,
      );
      try {
        await _copyChatSettings(conversationId, branch.id, agentPreferences);
      } catch (error) {
        // The branch exists. A second try would only create another one.
        debugPrint('Branch settings were not copied: $error');
      }
      if (!_isConversationTargetRequestCurrent(target)) return;
      await _applyConversationThreadTarget(
        ConversationThreadTarget.existing(
          conversationId: branch.id,
          mode: branch.mode,
          agentId: branch.agentId,
        ),
      );
      if (mounted && _currentConversationId == branch.id) {
        showToast(l10n.chatBranchOpened, type: ToastType.success);
      }
    } catch (error) {
      if (!mounted) return;
      showToast(
        l10n.chatBranchFailed(_messageActionErrorText(error)),
        type: ToastType.error,
      );
    }
  }

  Future<void> _copyChatSettings(
    int sourceId,
    int branchId,
    Map<String, String> agentPreferences,
  ) async {
    final model = ConversationModelOverrideService.peekOverride(sourceId);
    if (model != null) {
      await ConversationModelOverrideService.saveOverride(
        ConversationModelOverride(
          conversationId: branchId,
          providerProfileId: model.providerProfileId,
          modelId: model.modelId,
        ),
      );
    }
    final effort = await ConversationReasoningEffortService.getEffort(sourceId);
    if (effort != null) {
      await ConversationReasoningEffortService.saveEffort(branchId, effort);
    }
    for (final MapEntry(:key, :value) in agentPreferences.entries) {
      await StorageService.setString('$key$branchId', value);
    }
  }

  String _messageActionErrorText(Object error) => switch (error) {
    PlatformException(:final message, :final code) => message ?? code,
    StateError(:final message) => message,
    _ => '$error',
  };
}
