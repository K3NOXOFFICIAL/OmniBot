import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/features/home/widgets/agent_feedback_sheet.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/agent_feedback_service.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Lists the remembered feedback; a tap edits or deletes a note.
class AgentFeedbackSection extends StatefulWidget {
  const AgentFeedbackSection({super.key});

  @override
  State<AgentFeedbackSection> createState() => _AgentFeedbackSectionState();
}

class _AgentFeedbackSectionState extends State<AgentFeedbackSection> {
  @override
  void initState() {
    super.initState();
    unawaited(
      _run(
        AgentFeedbackService.load,
        () => context.l10n.agentFeedbackLoadFailed,
      ),
    );
  }

  Future<void> _run(
    Future<void> Function() action,
    String Function() failure,
  ) async {
    try {
      await action();
    } catch (error) {
      debugPrint('Feedback request failed: $error');
      if (mounted) showToast(failure(), type: ToastType.error);
    }
  }

  Widget _tile(AgentFeedbackNote note) {
    final l10n = context.l10n;
    return OmniSettingsTile(
      key: ValueKey('agent-feedback-${note.id}'),
      icon: note.isPositive ? LucideIcons.thumbsUp : LucideIcons.thumbsDown,
      title: note.text.isEmpty
          ? (note.isPositive ? l10n.agentFeedbackGood : l10n.agentFeedbackBad)
          : note.text,
      subtitle: [
        if (note.text.isEmpty) l10n.agentFeedbackNoNote,
        if (note.agentId.isNotEmpty) note.agentId,
      ].join(' · '),
      translateText: false,
      showChevron: false,
      onTap: () =>
          showAgentFeedbackSheet(context, note: note, agentId: note.agentId),
      trailing: OmniSettingsSwitch(
        key: ValueKey('agent-feedback-switch-${note.id}'),
        value: note.enabled,
        onToggle: (enabled) => _run(
          () => AgentFeedbackService.save(note.copyWith(enabled: enabled)),
          () => l10n.agentFeedbackSaveFailed,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ValueListenableBuilder(
      valueListenable: AgentFeedbackService.notes,
      builder: (context, notes, _) => OmniSettingsGroup(
        title: l10n.agentFeedbackTitle,
        subtitle: l10n.agentFeedbackDescription,
        translateTitle: false,
        children: notes.isEmpty
            ? [
                OmniSettingsTile(
                  icon: LucideIcons.thumbsUp,
                  title: l10n.agentFeedbackEmpty,
                  translateText: false,
                ),
              ]
            : [for (final note in notes) _tile(note)],
      ),
    );
  }
}
