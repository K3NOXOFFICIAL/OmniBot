import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/models/agent_group.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/agent_brand_icon.dart';
import 'package:ui/widgets/omni_glass.dart';

/// The user's input. Typing `@` offers the members that can answer.
class AgentGroupComposer extends StatefulWidget {
  const AgentGroupComposer({
    super.key,
    required this.members,
    required this.onSend,
  });

  final List<AgentGroupMember> members;

  /// Returns false when the message was not accepted; the text then stays.
  final Future<bool> Function(String text) onSend;

  @override
  State<AgentGroupComposer> createState() => _AgentGroupComposerState();
}

class _AgentGroupComposerState extends State<AgentGroupComposer> {
  static final _openMention = RegExp(r'(?:^|\s)@([^\s@]*)$');

  final _text = TextEditingController();
  final _focus = FocusNode();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// The text after the `@` at the cursor, or null outside a mention.
  String? _mentionQuery(TextEditingValue value) {
    if (!value.selection.isValid || !value.selection.isCollapsed) return null;
    final beforeCursor = value.text.substring(0, value.selection.start);
    return _openMention.firstMatch(beforeCursor)?.group(1);
  }

  void _insertMention(AgentGroupMember member, String query) {
    final cursor = _text.selection.start;
    final mention = '@${member.displayName} ';
    final start = cursor - query.length - 1;
    _text.value = TextEditingValue(
      text: _text.text.replaceRange(start, cursor, mention),
      selection: TextSelection.collapsed(offset: start + mention.length),
    );
    _focus.requestFocus();
  }

  Future<void> _send() async {
    final sent = _text.text;
    if (_sending || sent.trim().isEmpty) return;
    setState(() => _sending = true);
    final accepted = await widget.onSend(sent.trim());
    if (!mounted) return;
    setState(() => _sending = false);
    if (accepted && _text.text == sent) _text.clear();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
    child: ValueListenableBuilder(
      valueListenable: _text,
      builder: (context, value, input) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [?_buildSuggestions(_mentionQuery(value)), input!],
      ),
      child: _buildInput(context),
    ),
  );

  Widget? _buildSuggestions(String? query) {
    if (query == null) return null;
    final matches = widget.members.where(
      (member) =>
          !member.muted &&
          member.displayName.toLowerCase().contains(query.toLowerCase()),
    );
    if (matches.isEmpty) return null;
    return OmniGlassCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final member in matches)
            ListTile(
              key: ValueKey('mention-${member.id}'),
              dense: true,
              leading: AgentBrandIcon(agentId: member.agentId, size: 20),
              title: Text(member.displayName),
              onTap: () => _insertMention(member, query),
            ),
        ],
      ),
    );
  }

  Widget _buildInput(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.omniPalette;
    return OmniGlassCard(
      padding: const EdgeInsets.fromLTRB(16, 2, 4, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _text,
              focusNode: _focus,
              minLines: 1,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(fontSize: 15, color: palette.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.agentGroupChatInputHint,
                hintStyle: TextStyle(color: palette.textTertiary),
                border: InputBorder.none,
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.agentGroupChatSend,
            onPressed: _sending ? null : () => unawaited(_send()),
            icon: Icon(LucideIcons.arrowUp, color: palette.accentPrimary),
          ),
        ],
      ),
    );
  }
}
