import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/features/home/widgets/agent_feedback_sheet.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/agent_feedback_service.dart';

/// Thumbs up and down for one finished answer.
class AnswerFeedbackActions extends StatefulWidget {
  const AnswerFeedbackActions({
    super.key,
    required this.messageId,
    required this.agentId,
    required this.color,
  });

  final String messageId;
  final String agentId;
  final Color color;

  @override
  State<AnswerFeedbackActions> createState() => _AnswerFeedbackActionsState();
}

class _AnswerFeedbackActionsState extends State<AnswerFeedbackActions> {
  @override
  void initState() {
    super.initState();
    unawaited(AgentFeedbackService.ensureLoaded());
  }

  void _rate(bool positive) {
    final earlier = AgentFeedbackService.find(widget.messageId);
    unawaited(
      showAgentFeedbackSheet(
        context,
        note: AgentFeedbackNote(
          id: widget.messageId,
          isPositive: positive,
          createdAt: DateTime.now().millisecondsSinceEpoch,
          text: earlier?.text ?? '',
          agentId: earlier?.agentId ?? '',
          enabled: earlier?.enabled ?? true,
        ),
        agentId: widget.agentId.isNotEmpty
            ? widget.agentId
            : earlier?.agentId ?? '',
      ),
    );
  }

  Widget _thumb(bool positive, bool selected) {
    final l10n = context.l10n;
    return Semantics(
      selected: selected,
      child: IconButton(
        key: ValueKey(
          'answer-feedback-${positive ? 'up' : 'down'}-${widget.messageId}',
        ),
        tooltip: positive ? l10n.agentFeedbackGood : l10n.agentFeedbackBad,
        onPressed: () => _rate(positive),
        style: IconButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(32, 28),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: Icon(
          positive ? LucideIcons.thumbsUp : LucideIcons.thumbsDown,
          size: 14,
          color: selected
              ? Theme.of(context).colorScheme.primary
              : widget.color,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: AgentFeedbackService.notes,
    builder: (context, _, _) {
      final rating = AgentFeedbackService.find(widget.messageId)?.isPositive;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _thumb(true, rating == true),
          _thumb(false, rating == false),
        ],
      );
    },
  );
}
