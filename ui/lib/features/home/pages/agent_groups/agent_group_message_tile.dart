import 'package:flutter/material.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/models/agent_group.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/agent_brand_icon.dart';
import 'package:ui/widgets/omnibot_markdown_body.dart';

/// One ledger message with its author.
class AgentGroupMessageTile extends StatelessWidget {
  const AgentGroupMessageTile({
    super.key,
    required this.message,
    required this.author,
  });

  final AgentGroupMessage message;

  /// Null for the user and for a member that has left the group.
  final AgentGroupMember? author;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.omniPalette;
    final fromUser = message.authorMemberId == null;
    final name = fromUser
        ? l10n.agentGroupChatYou
        : author?.displayName ?? l10n.agentGroupChatFormerMember;
    final secondary = TextStyle(fontSize: 13, color: palette.textSecondary);

    if (message.state == AgentGroupMessageState.passed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(l10n.agentGroupChatPassed(name), style: secondary),
      );
    }

    final textStyle = TextStyle(
      fontSize: 15,
      height: 1.5,
      color: palette.textPrimary,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: fromUser
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!fromUser) ...[
                AgentBrandIcon(agentId: author?.agentId ?? '', size: 18),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: secondary.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (fromUser)
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.surfaceSecondary,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: SelectableText(message.text, style: textStyle),
              ),
            )
          else if (message.text.isNotEmpty)
            OmnibotMarkdownBody(
              data: message.text,
              baseStyle: textStyle,
              selectable: true,
            )
          else if (message.state == AgentGroupMessageState.pending)
            Text('…', style: secondary),
          if (message.state == AgentGroupMessageState.failed)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.agentGroupChatMessageFailed,
                style: secondary.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
