import 'package:flutter/material.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/models/agent_group.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/omni_glass.dart';

/// What the group is doing now, and the one action that state allows.
class AgentGroupStatus extends StatelessWidget {
  const AgentGroupStatus({
    super.key,
    required this.group,
    required this.onStop,
    required this.onResume,
    required this.onOpenConversation,
  });

  final AgentGroup group;
  final VoidCallback onStop;
  final VoidCallback onResume;
  final ValueChanged<AgentGroupMember> onOpenConversation;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.omniPalette;
    final active = group.members
        .where((member) => member.id == group.activeMemberId)
        .firstOrNull;
    final waiting = group.state == AgentGroupState.waitingApproval;
    final style = TextStyle(fontSize: 13, color: palette.textSecondary);
    final activity = switch (group.state) {
      AgentGroupState.running when active != null =>
        l10n.agentGroupChatAnswering(active.displayName),
      AgentGroupState.running => l10n.agentGroupsStateRunning,
      AgentGroupState.paused => l10n.agentGroupsStatePaused,
      AgentGroupState.waitingConsent => l10n.agentGroupsStatePaused,
      AgentGroupState.idle || AgentGroupState.waitingApproval => '',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (waiting)
            OmniGlassCard(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      active == null
                          ? l10n.agentGroupsStateApproval
                          : l10n.agentGroupChatApproval(active.displayName),
                      style: TextStyle(
                        fontSize: 14,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  if (active?.conversationId != null)
                    TextButton(
                      onPressed: () => onOpenConversation(active!),
                      child: Text(l10n.agentGroupChatOpenConversation),
                    ),
                ],
              ),
            ),
          if (group.state == AgentGroupState.waitingConsent && active != null)
            OmniGlassCard(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Text(
                l10n.agentGroupChatConsent(active.displayName),
                style: TextStyle(fontSize: 14, color: palette.textPrimary),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  activity,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
              ),
              Text(
                l10n.agentGroupChatTurns(group.turnsUsed, group.maxTurns),
                style: style,
              ),
              if (waiting || group.state == AgentGroupState.running)
                TextButton(
                  onPressed: onStop,
                  child: Text(l10n.agentGroupChatStop),
                )
              else if (group.state == AgentGroupState.paused ||
                  group.state == AgentGroupState.waitingConsent)
                TextButton(
                  onPressed: onResume,
                  child: Text(l10n.agentGroupChatResume),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
