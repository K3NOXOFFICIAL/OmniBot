import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/features/home/pages/agent_groups/agent_group_chat_page.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/features/home/pages/agent_groups/agent_group_sheet.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/models/agent_group.dart';
import 'package:ui/services/agent_group_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/agent_brand_icon.dart';
import 'package:ui/widgets/common_app_bar.dart';
import 'package:ui/widgets/omni_circle_button.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Every group chat, as the native ledger lists them.
class AgentGroupsPage extends StatefulWidget {
  const AgentGroupsPage({super.key});

  @override
  State<AgentGroupsPage> createState() => _AgentGroupsPageState();
}

enum _LoadState { loading, ready, unavailable, failed }

class _AgentGroupsPageState extends State<AgentGroupsPage> {
  static const _changeBurstWindow = Duration(milliseconds: 150);

  _LoadState _loadState = _LoadState.loading;
  List<AgentGroup> _groups = const [];
  StreamSubscription<Object>? _changes;
  Timer? _reloadTimer;
  int _latestRead = 0;

  @override
  void initState() {
    super.initState();
    _changes = AgentGroupService.changes.listen((_) {
      // A running group reports many changes; one read covers the burst.
      if (_reloadTimer?.isActive ?? false) return;
      _reloadTimer = Timer(_changeBurstWindow, _load);
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    _changes?.cancel();
    _reloadTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final read = ++_latestRead;
    var groups = _groups;
    _LoadState next;
    try {
      groups = await AgentGroupService.listGroups();
      next = _LoadState.ready;
    } on AgentGroupsUnavailableException {
      next = _LoadState.unavailable;
    } on PlatformException catch (error) {
      debugPrint('listGroups failed: ${error.code}');
      next = _LoadState.failed;
    }
    if (!mounted || read != _latestRead) return;
    setState(() {
      _groups = groups;
      _loadState = next;
    });
  }

  Future<void> _openSheet([AgentGroup? group]) async {
    await showAgentGroupSheet(context, group: group);
    // Also after a dismissal: a failed edit can have saved some changes.
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.omniPalette.pageBackground,
      appBar: CommonAppBar(
        title: context.l10n.agentGroupsTitle,
        primary: true,
        actions: [
          if (_loadState == _LoadState.ready)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: OmniCircleButton(
                size: 40,
                tooltip: context.l10n.agentGroupNew,
                icon: LucideIcons.plus,
                onPressed: () => unawaited(_openSheet()),
              ),
            ),
        ],
      ),
      body: SafeArea(top: false, child: _buildBody(context)),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = context.l10n;
    return switch (_loadState) {
      _LoadState.loading => const Center(child: CircularProgressIndicator()),
      _LoadState.unavailable => _buildNotice(l10n.agentGroupsUnavailable),
      _LoadState.failed => _buildNotice(
        l10n.agentGroupsLoadFailed,
        action: TextButton(
          onPressed: () => unawaited(_load()),
          child: Text(l10n.agentGroupsRetry),
        ),
      ),
      _LoadState.ready when _groups.isEmpty => _buildNotice(
        l10n.agentGroupsEmpty,
      ),
      _LoadState.ready => ListView.builder(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        itemCount: _groups.length,
        itemBuilder: (context, index) => _buildGroup(_groups[index]),
      ),
    };
  }

  Widget _buildNotice(String text, {Widget? action}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: context.omniPalette.textSecondary,
            ),
          ),
          ?action,
        ],
      ),
    ),
  );

  Future<void> _openGroup(AgentGroup group) async {
    await GoRouterManager.pushForResult<void>(
      AgentGroupChatPage.location(group.id),
      extra: group.id,
    );
    // The chat may have deleted the group.
    if (mounted) unawaited(_load());
  }

  Widget _buildGroup(AgentGroup group) {
    final l10n = context.l10n;
    final stateLabel = switch (group.state) {
      AgentGroupState.idle => null,
      AgentGroupState.running => l10n.agentGroupsStateRunning,
      AgentGroupState.waitingApproval => l10n.agentGroupsStateApproval,
      AgentGroupState.paused ||
      AgentGroupState.waitingConsent => l10n.agentGroupsStatePaused,
    };
    return OmniSettingsCard(
      key: ValueKey(group.id),
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero,
      child: OmniSettingsTile(
        leading: group.members.isEmpty
            ? null
            : AgentBrandIcon(agentId: group.members.first.agentId, size: 24),
        title: group.title,
        subtitle: group.members.map((member) => member.displayName).join(', '),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (stateLabel != null)
              Text(
                stateLabel,
                style: TextStyle(
                  fontSize: 14,
                  color: context.omniPalette.textSecondary,
                ),
              ),
            IconButton(
              tooltip: l10n.agentGroupEdit,
              icon: const Icon(LucideIcons.pencil, size: 18),
              onPressed: () => unawaited(_openSheet(group)),
            ),
          ],
        ),
        translateText: false,
        onTap: () => unawaited(_openGroup(group)),
      ),
    );
  }
}
