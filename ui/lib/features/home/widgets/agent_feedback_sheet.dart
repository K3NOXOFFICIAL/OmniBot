import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/agent_feedback_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/settings_detail_sheet.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Edits [note]; [agentId] is the agent that the note can be limited to.
Future<void> showAgentFeedbackSheet(
  BuildContext context, {
  required AgentFeedbackNote note,
  String agentId = '',
}) => showSettingsDetailSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _AgentFeedbackSheet(note: note, agentId: agentId),
);

class _AgentFeedbackSheet extends StatefulWidget {
  const _AgentFeedbackSheet({required this.note, required this.agentId});

  final AgentFeedbackNote note;
  final String agentId;

  @override
  State<_AgentFeedbackSheet> createState() => _AgentFeedbackSheetState();
}

class _AgentFeedbackSheetState extends State<_AgentFeedbackSheet> {
  late final _controller = TextEditingController(text: widget.note.text);
  late bool _isPositive = widget.note.isPositive;
  late bool _onlyThisAgent = widget.note.agentId.isNotEmpty;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      debugPrint('Saving feedback failed: $error');
      if (!mounted) return;
      setState(() => _busy = false);
      showToast(context.l10n.agentFeedbackSaveFailed, type: ToastType.error);
    }
  }

  void _save() => _run(
    () => AgentFeedbackService.save(
      AgentFeedbackNote(
        id: widget.note.id,
        isPositive: _isPositive,
        createdAt: widget.note.createdAt,
        text: _controller.text.trim(),
        agentId: _onlyThisAgent ? widget.agentId : '',
        enabled: widget.note.enabled,
      ),
    ),
  );

  Widget _ratingChip(bool positive) => ChoiceChip(
    key: ValueKey('agent-feedback-sheet-${positive ? 'up' : 'down'}'),
    showCheckmark: false,
    avatar: Icon(
      positive ? LucideIcons.thumbsUp : LucideIcons.thumbsDown,
      size: 16,
    ),
    label: Text(
      positive ? context.l10n.agentFeedbackGood : context.l10n.agentFeedbackBad,
    ),
    selected: _isPositive == positive,
    onSelected: (_) => setState(() => _isPositive = positive),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.omniPalette;
    return SettingsDetailSheet(
      title: l10n.agentFeedbackTitle,
      avoidKeyboard: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [_ratingChip(true), _ratingChip(false)],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('agent-feedback-text'),
            controller: _controller,
            maxLength: AgentFeedbackNote.maxTextLength,
            minLines: 2,
            maxLines: 4,
            style: TextStyle(color: palette.textPrimary),
            decoration: InputDecoration(hintText: l10n.agentFeedbackNoteHint),
          ),
          if (widget.agentId.isNotEmpty)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${l10n.agentFeedbackOnlyThisAgent} (${widget.agentId})',
                    style: TextStyle(color: palette.textPrimary),
                  ),
                ),
                OmniSettingsSwitch(
                  key: const ValueKey('agent-feedback-only-agent'),
                  value: _onlyThisAgent,
                  onToggle: (value) => setState(() => _onlyThisAgent = value),
                ),
              ],
            ),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('agent-feedback-save'),
          style: settingsDetailSheetActionStyle(context),
          onPressed: _busy ? null : _save,
          child: Text(l10n.agentFeedbackSave),
        ),
        if (AgentFeedbackService.find(widget.note.id) != null)
          TextButton(
            key: const ValueKey('agent-feedback-delete'),
            style: settingsDetailSheetActionStyle(
              context,
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: _busy
                ? null
                : () => _run(() => AgentFeedbackService.delete(widget.note.id)),
            child: Text(l10n.agentFeedbackDelete),
          ),
      ],
    );
  }
}
