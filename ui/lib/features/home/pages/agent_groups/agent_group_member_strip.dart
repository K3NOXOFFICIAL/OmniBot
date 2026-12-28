import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/models/agent_group.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/agent_brand_icon.dart';
import 'package:ui/widgets/omni_menu.dart';

/// The contract's lower bound: a group cannot shrink below two members.
const int _minMembers = 2;

/// The members of a group; each opens its own menu.
class AgentGroupMemberStrip extends StatelessWidget {
  const AgentGroupMemberStrip({
    super.key,
    required this.members,
    required this.onMute,
    required this.onRename,
    required this.onOpen,
    required this.onRemove,
  });

  final List<AgentGroupMember> members;
  final ValueChanged<AgentGroupMember> onMute;
  final ValueChanged<AgentGroupMember> onRename;
  final ValueChanged<AgentGroupMember> onOpen;
  final ValueChanged<AgentGroupMember> onRemove;

  Future<void> _openMenu(BuildContext context, AgentGroupMember member) async {
    final l10n = context.l10n;
    final box = context.findRenderObject()! as RenderBox;
    final action = await showOmniMenu<ValueChanged<AgentGroupMember>>(
      context: context,
      anchor: box.localToGlobal(Offset.zero) & box.size,
      items: [
        _item(
          member.muted ? LucideIcons.volume2 : LucideIcons.volumeX,
          member.muted ? l10n.agentGroupChatUnmute : l10n.agentGroupChatMute,
          onMute,
        ),
        _item(LucideIcons.pencil, l10n.agentGroupChatRename, onRename),
        _item(
          LucideIcons.messageSquare,
          l10n.agentGroupChatOpenConversation,
          onOpen,
          enabled: member.conversationId != null,
        ),
        _item(
          LucideIcons.userMinus,
          l10n.agentGroupChatRemove,
          onRemove,
          enabled: members.length > _minMembers,
          destructive: true,
        ),
      ],
    );
    action?.call(member);
  }

  OmniPopupMenuItem<ValueChanged<AgentGroupMember>> _item(
    IconData icon,
    String label,
    ValueChanged<AgentGroupMember> action, {
    bool enabled = true,
    bool destructive = false,
  }) => OmniPopupMenuItem(
    value: action,
    enabled: enabled,
    destructive: destructive,
    child: Row(
      children: [
        Icon(icon),
        const SizedBox(width: OmniMenuStyle.iconGap),
        Expanded(child: Text(label)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final palette = context.omniPalette;
    return SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: Row(
          children: [
            for (final member in members)
              Padding(
                key: ValueKey<Object>(member.id),
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Builder(
                  builder: (context) => ActionChip(
                    avatar: AgentBrandIcon(agentId: member.agentId, size: 18),
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(member.displayName),
                        if (member.muted) ...[
                          const SizedBox(width: 6),
                          Icon(
                            LucideIcons.volumeX,
                            size: 14,
                            color: palette.textTertiary,
                          ),
                        ],
                      ],
                    ),
                    labelStyle: TextStyle(
                      fontSize: 13,
                      color: member.muted
                          ? palette.textTertiary
                          : palette.textPrimary,
                    ),
                    backgroundColor: palette.surfacePrimary,
                    side: BorderSide(color: palette.borderSubtle),
                    shape: const StadiumBorder(),
                    onPressed: () => _openMenu(context, member),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
