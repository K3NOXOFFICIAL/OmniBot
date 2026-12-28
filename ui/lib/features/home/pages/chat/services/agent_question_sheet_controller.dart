import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ui/features/home/pages/chat/adapters/agent_question_form.dart';
import 'package:ui/features/home/pages/chat/widgets/agent_question_sheet.dart';
import 'package:ui/services/agent_message_kinds.dart';
import 'package:ui/services/agent_runtime_service.dart';

/// Answers typed so far for one request. It outlives the sheet, so closing and
/// reopening the sheet continues where the user stopped.
class AgentQuestionDraft extends ChangeNotifier {
  AgentQuestionDraft(this.form) {
    for (final question in form.questions) {
      if (question.isFreeText) {
        _typed[question.name] = question.defaults.join(', ');
        continue;
      }
      _picked[question.name] = {
        for (final option in question.options)
          if (question.defaults.contains(option.value)) option.value,
      };
    }
  }

  final AgentQuestionForm form;
  final Map<String, Set<String>> _picked = <String, Set<String>>{};
  final Map<String, String> _typed = <String, String>{};

  int _tab = 0;
  int get tab => _tab;
  set tab(int value) {
    if (value == _tab) return;
    _tab = value;
    notifyListeners();
  }

  bool _sending = false;

  /// True from the moment a reply leaves until it is refused. An accepted
  /// reply never resets it: the request is consumed.
  bool get sending => _sending;
  set _sendingState(bool value) {
    _sending = value;
    notifyListeners();
  }

  Set<String> picked(AgentQuestion question) =>
      _picked[question.name] ?? const <String>{};

  String typed(AgentQuestion question) => _typed[question.name] ?? '';

  bool isAnswered(AgentQuestion question) =>
      picked(question).isNotEmpty || typed(question).trim().isNotEmpty;

  bool get canSubmit =>
      !_sending &&
      form.questions.any(isAnswered) &&
      form.questions.every((q) => !q.required || isAnswered(q));

  void pick(AgentQuestion question, AgentQuestionOption option) {
    final current = picked(question);
    if (question.multiSelect) {
      _picked[question.name] = current.contains(option.value)
          ? current.difference({option.value})
          : {...current, option.value};
    } else {
      _picked[question.name] = {option.value};
      _typed[question.name] = '';
      _advanceFrom(question);
    }
    notifyListeners();
  }

  void type(AgentQuestion question, String value) {
    _typed[question.name] = value;
    if (!question.multiSelect && value.trim().isNotEmpty) {
      _picked[question.name] = const <String>{};
    }
    notifyListeners();
  }

  void _advanceFrom(AgentQuestion question) {
    final index = form.questions.indexOf(question);
    final next = form.questions.indexWhere((q) => !isAnswered(q), index + 1);
    if (next != -1) _tab = next;
  }

  /// ACP form values; unanswered fields are omitted.
  Map<String, dynamic> get content {
    final content = <String, dynamic>{};
    for (final question in form.questions) {
      final values = [
        for (final option in question.options)
          if (picked(question).contains(option.value)) option.value,
      ];
      if (values.isNotEmpty) {
        content[question.name] = question.multiSelect ? values : values.first;
      }
      final text = typed(question).trim();
      if (text.isNotEmpty) {
        content[question.customName ?? question.name] = text;
      }
    }
    return content;
  }

  List<String> get answerLabels => [
    for (final question in form.questions) ...[
      for (final option in question.options)
        if (picked(question).contains(option.value)) option.label,
      if (typed(question).trim().isNotEmpty) typed(question).trim(),
    ],
  ];
}

typedef AgentQuestionSettled = void Function(
  Object? scope,
  Map<String, dynamic> card,
  String status,
  List<String> answers,
);

/// Owns the question sheet of one chat page: when it opens by itself, the
/// drafts, the single in-flight reply and closing it with its request.
class AgentQuestionSheetController {
  AgentQuestionSheetController({required this.onSettled, this.onClosed});

  /// Called once after the agent acknowledged the reply, with the conversation
  /// the question belongs to: the user may look at another one by then.
  final AgentQuestionSettled onSettled;

  /// Called when a sheet is gone, so a question that waited can open.
  final VoidCallback? onClosed;

  final Map<String, AgentQuestionDraft> _drafts =
      <String, AgentQuestionDraft>{};
  final Set<String> _offered = <String>{};
  Object? _scope;
  ({String id, ValueNotifier<bool> ended})? _open;
  bool _disposed = false;

  static String identityOf(Map<String, dynamic> card) => [
    card['agentId'],
    card['sessionId'],
    card['requestId'],
  ].map((part) => part?.toString().trim() ?? '').join('|');

  static bool isAnswerable(Map<String, dynamic> card) =>
      isAgentRequestCardType(card['type']) &&
      card['requestKind']?.toString() == 'user_input' &&
      (card['status'] ?? 'pending').toString() == 'pending' &&
      card['interactionUnavailable'] != true &&
      (card['requestId']?.toString().trim() ?? '').isNotEmpty &&
      AgentQuestionForm.fromCard(card) != null;

  bool isSending(Map<String, dynamic> card) =>
      _drafts[identityOf(card)]?.sending ?? false;

  /// Reconciles the sheet with the visible conversation. [scope] identifies
  /// that conversation; [liveRequestIds] are the requests that arrived through
  /// its event stream, as opposed to restored history. Requests that are
  /// already there when a conversation becomes visible are not offered.
  void sync(
    BuildContext context, {
    required Object? scope,
    required Iterable<Map<String, dynamic>> cards,
    required Set<String> liveRequestIds,
  }) {
    if (_disposed) return;
    final live = {
      for (final card in cards)
        if (isAnswerable(card)) identityOf(card): card,
    };
    final open = _open;
    if (open != null && !live.containsKey(open.id)) open.ended.value = true;
    // Only a finished request drops its draft; switching conversations does not.
    for (final card in cards) {
      final id = identityOf(card);
      if (!live.containsKey(id) && id != open?.id) _drafts.remove(id);
    }

    if (!identical(scope, _scope)) {
      _scope = scope;
      _offered.addAll(live.keys);
      return;
    }
    if (_open != null || ModalRoute.of(context)?.isCurrent == false) return;
    for (final entry in live.entries) {
      if (!liveRequestIds.contains(entry.value['requestId'].toString()) ||
          !_offered.add(entry.key)) {
        continue;
      }
      // Runtime notifications can arrive while the tree is being built.
      scheduleMicrotask(() {
        if (context.mounted) unawaited(openSheet(context, entry.value));
      });
      return;
    }
  }

  Future<void> openSheet(
    BuildContext context,
    Map<String, dynamic> card,
  ) async {
    final form = AgentQuestionForm.fromCard(card);
    if (_disposed || _open != null || form == null || !isAnswerable(card)) {
      return;
    }
    final id = identityOf(card);
    _offered.add(id);
    final draft = _drafts.putIfAbsent(id, () => AgentQuestionDraft(form));
    final ended = ValueNotifier<bool>(false);
    final scope = _scope;
    _open = (id: id, ended: ended);
    try {
      await showAgentQuestionSheet(
        context,
        draft: draft,
        requestEnded: ended,
        onSubmit: () => _reply(
          scope,
          card,
          draft,
          'submitted',
          () => AgentRuntimeService.respondToElicitation(
            requestId: card['requestId'] as Object,
            content: draft.content,
            sessionId: card['sessionId']?.toString(),
            agentId: card['agentId']?.toString(),
            conversationId: _conversationId(card),
          ),
        ),
        onDismissRequest: () => _reply(
          scope,
          card,
          draft,
          'ignored',
          () => AgentRuntimeService.cancelElicitation(
            requestId: card['requestId'] as Object,
            sessionId: card['sessionId']?.toString(),
            agentId: card['agentId']?.toString(),
            conversationId: _conversationId(card),
          ),
        ),
      );
    } finally {
      _open = null;
      if (!_disposed) onClosed?.call();
    }
  }

  /// Returns false when the reply was not delivered and may be retried.
  Future<bool> _reply(
    Object? scope,
    Map<String, dynamic> card,
    AgentQuestionDraft draft,
    String status,
    Future<Map<String, dynamic>> Function() send,
  ) async {
    if (draft.sending) return true;
    final answers = status == 'submitted'
        ? draft.answerLabels
        : const <String>[];
    draft._sendingState = true;
    try {
      await send();
    } catch (_) {
      draft._sendingState = false;
      return false;
    }
    _drafts.remove(identityOf(card));
    if (!_disposed) onSettled(scope, card, status, answers);
    return true;
  }

  static int? _conversationId(Map<String, dynamic> card) {
    final value = card['conversationId'];
    return value is num ? value.toInt() : int.tryParse('${value ?? ''}');
  }

  void dispose() {
    _disposed = true;
    _open?.ended.value = true;
    _drafts.clear();
  }
}

/// Lets a request notice inside the message list reopen its question sheet.
class AgentQuestionScope extends InheritedWidget {
  const AgentQuestionScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final AgentQuestionSheetController controller;

  static AgentQuestionSheetController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<AgentQuestionScope>()
      ?.controller;

  @override
  bool updateShouldNotify(AgentQuestionScope oldWidget) =>
      controller != oldWidget.controller;
}
