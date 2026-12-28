import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/features/home/pages/agent_groups/agent_group_composer.dart';
import 'package:ui/features/home/pages/agent_groups/agent_group_member_strip.dart';
import 'package:ui/features/home/pages/agent_groups/agent_group_message_tile.dart';
import 'package:ui/features/home/pages/agent_groups/agent_group_sheet.dart';
import 'package:ui/features/home/pages/agent_groups/agent_group_status.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/models/agent_group.dart';
import 'package:ui/models/conversation_thread_target.dart';
import 'package:ui/services/agent_group_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/common_app_bar.dart';
import 'package:ui/widgets/omni_circle_button.dart';

/// One group chat. It shows what the native ledger holds and reads it again
/// after every change; it keeps no turn state of its own.
class AgentGroupChatPage extends StatefulWidget {
  const AgentGroupChatPage({super.key, required this.groupId});

  /// Group ids are opaque, but a path only carries text. The list passes the
  /// original id as [extra]; a bare link falls back to the path.
  factory AgentGroupChatPage.fromRoute(String pathId, Object? extra) =>
      AgentGroupChatPage(
        groupId: extra is int || extra is String
            ? extra!
            : int.tryParse(pathId) ?? pathId,
      );

  static String location(Object groupId) =>
      '/home/agent_groups/chat/${Uri.encodeComponent('$groupId')}';

  final Object groupId;

  @override
  State<AgentGroupChatPage> createState() => _AgentGroupChatPageState();
}

enum _LoadState { loading, ready, unavailable, failed }

class _AgentGroupChatPageState extends State<AgentGroupChatPage> {
  static const _changeBurstWindow = Duration(milliseconds: 150);
  static const _pageSize = 30;

  _LoadState _loadState = _LoadState.loading;
  AgentGroup? _group;

  /// Oldest first, without gaps.
  List<AgentGroupMessage> _messages = const [];
  bool _hasOlder = false;
  bool _olderFailed = false;
  StreamSubscription<Object>? _changes;
  Timer? _reloadTimer;
  int _latestRead = 0;

  @override
  void initState() {
    super.initState();
    _changes = AgentGroupService.changes.listen((groupId) {
      if ('$groupId' != '${widget.groupId}') return;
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
    AgentGroup? group;
    var page = const <AgentGroupMessage>[];
    var next = _LoadState.failed;
    try {
      final results = await Future.wait<Object?>([
        AgentGroupService.getGroup(widget.groupId),
        AgentGroupService.listMessages(widget.groupId, limit: _pageSize),
      ]);
      group = results[0] as AgentGroup?;
      page = results[1] as List<AgentGroupMessage>;
      if (group != null) next = _LoadState.ready;
    } on AgentGroupsUnavailableException {
      next = _LoadState.unavailable;
    } on PlatformException catch (error) {
      debugPrint('reading a group failed: ${error.code}');
    }
    if (!mounted || read != _latestRead) return;
    // A failed re-read keeps the last known chat on screen.
    if (next == _LoadState.failed && _loadState == _LoadState.ready) return;
    setState(() {
      _loadState = next;
      if (next != _LoadState.ready) return;
      _group = group;
      _showNewestPage(page);
    });
  }

  void _showNewestPage(List<AgentGroupMessage> page) {
    final overlaps =
        page.isNotEmpty &&
        _messages.isNotEmpty &&
        page.first.seq <= _messages.last.seq;
    if (!overlaps) {
      // First read, or more than a page arrived at once: older messages are
      // paged in again rather than shown with a hole.
      _messages = page;
      _hasOlder = page.length >= _pageSize;
      _olderFailed = false;
      return;
    }
    _messages = [
      ..._messages.where((message) => message.seq < page.first.seq),
      ...page,
    ];
  }

  Future<void> _loadOlder() async {
    if (_messages.isEmpty) return;
    final beforeSeq = _messages.first.seq;
    if (_olderFailed) setState(() => _olderFailed = false);
    List<AgentGroupMessage>? older;
    try {
      older = await AgentGroupService.listMessages(
        widget.groupId,
        beforeSeq: beforeSeq,
        limit: _pageSize,
      );
    } on AgentGroupsUnavailableException {
      older = null;
    } on PlatformException catch (error) {
      debugPrint('paging a group failed: ${error.code}');
    }
    if (!mounted || _messages.isEmpty || _messages.first.seq != beforeSeq) {
      return;
    }
    setState(() {
      if (older == null) {
        _olderFailed = true;
        return;
      }
      _messages = [
        ...older.where((message) => message.seq < beforeSeq),
        ..._messages,
      ];
      _hasOlder = older.length >= _pageSize;
    });
  }

  /// Runs a ledger command and reads the result back. False when it failed.
  Future<bool> _run(Future<void> Function() command) async {
    try {
      await command();
    } on AgentGroupsUnavailableException {
      if (mounted) _showFailure(context.l10n.agentGroupsUnavailable);
      return false;
    } on PlatformException catch (error) {
      debugPrint('group command failed: ${error.code}');
      if (mounted) {
        _showFailure(
          error.code == 'NOBODY_ANSWERS'
              ? context.l10n.agentGroupChatNobodyAnswers
              : context.l10n.agentGroupChatActionFailed,
        );
      }
      return false;
    }
    if (mounted) unawaited(_load());
    return true;
  }

  void _showFailure(String text) => showToast(text, type: ToastType.error);

  void _openConversation(AgentGroupMember member) => GoRouterManager.push(
    '/home/chat',
    extra: ConversationThreadTarget.existing(
      conversationId: member.conversationId!,
      agentId: member.agentId,
    ),
  );

  Future<void> _rename(AgentGroupMember member) async {
    final labels = MaterialLocalizations.of(context);
    final name = (await AppDialog.input(
      context,
      title: context.l10n.agentGroupChatRename,
      initialValue: member.displayName,
      cancelText: labels.cancelButtonLabel,
      confirmText: labels.saveButtonLabel,
    ))?.trim();
    if (!mounted || name == null || name.isEmpty) return;
    if (name == member.displayName) return;
    await _run(
      () => AgentGroupService.updateMember(member.id, displayName: name),
    );
  }

  Future<void> _remove(AgentGroupMember member) async {
    final l10n = context.l10n;
    final confirmed = await showCustomConfirmDialog(
      context,
      title: l10n.agentGroupChatRemove,
      content: l10n.agentGroupChatRemoveConfirm(member.displayName),
      cancelText: MaterialLocalizations.of(context).cancelButtonLabel,
      confirmText: l10n.agentGroupChatRemove,
    );
    if (!mounted || confirmed != true) return;
    await _run(() => AgentGroupService.removeMember(member.id));
  }

  Future<void> _deleteGroup() async {
    final l10n = context.l10n;
    final confirmed = await showCustomConfirmDialog(
      context,
      title: l10n.agentGroupChatDelete,
      content: l10n.agentGroupChatDeleteConfirm,
      cancelText: MaterialLocalizations.of(context).cancelButtonLabel,
      confirmText: l10n.agentGroupChatDelete,
    );
    if (!mounted || confirmed != true) return;
    try {
      await AgentGroupService.deleteGroup(widget.groupId);
    } on AgentGroupsUnavailableException {
      if (mounted) _showFailure(l10n.agentGroupsUnavailable);
      return;
    } on PlatformException catch (error) {
      debugPrint('deleteGroup failed: ${error.code}');
      if (mounted) _showFailure(l10n.agentGroupChatActionFailed);
      return;
    }
    if (mounted) GoRouterManager.pop();
  }

  Future<void> _editGroup() async {
    await showAgentGroupSheet(context, group: _group);
    // Also after a dismissal: a failed edit can have saved some changes.
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ready = _loadState == _LoadState.ready;
    return Scaffold(
      backgroundColor: context.omniPalette.pageBackground,
      appBar: CommonAppBar(
        title: _group?.title ?? l10n.agentGroupsTitle,
        primary: true,
        actions: [
          if (ready) ...[
            OmniCircleButton(
              icon: LucideIcons.pencil,
              tooltip: l10n.agentGroupEdit,
              onPressed: () => unawaited(_editGroup()),
              size: 40,
            ),
            const SizedBox(width: 8),
            OmniCircleButton(
              icon: LucideIcons.trash2,
              tooltip: l10n.agentGroupChatDelete,
              onPressed: () => unawaited(_deleteGroup()),
              size: 40,
            ),
          ],
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        top: false,
        child: switch (_loadState) {
          _LoadState.loading => const Center(
            child: CircularProgressIndicator(),
          ),
          _LoadState.unavailable => _buildNotice(l10n.agentGroupsUnavailable),
          _LoadState.failed => _buildNotice(
            l10n.agentGroupsLoadFailed,
            action: TextButton(
              onPressed: () => unawaited(_load()),
              child: Text(l10n.agentGroupsRetry),
            ),
          ),
          _LoadState.ready => _buildChat(_group!),
        },
      ),
    );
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

  Widget _buildChat(AgentGroup group) => Column(
    children: [
      AgentGroupMemberStrip(
        members: group.members,
        onMute: (member) => unawaited(
          _run(
            () =>
                AgentGroupService.updateMember(member.id, muted: !member.muted),
          ),
        ),
        onRename: (member) => unawaited(_rename(member)),
        onOpen: _openConversation,
        onRemove: (member) => unawaited(_remove(member)),
      ),
      Expanded(
        child: _messages.isEmpty
            ? _buildNotice(context.l10n.agentGroupChatEmpty)
            : _buildMessages(group),
      ),
      AgentGroupStatus(
        group: group,
        onStop: () => unawaited(_run(() => AgentGroupService.stop(group.id))),
        onResume: () =>
            unawaited(_run(() => AgentGroupService.resume(group.id))),
        onOpenConversation: _openConversation,
      ),
      AgentGroupComposer(
        members: group.members,
        onSend: (text) =>
            _run(() => AgentGroupService.sendMessage(group.id, text)),
      ),
    ],
  );

  Widget _buildMessages(AgentGroup group) {
    final members = {for (final member in group.members) member.id: member};
    final count = _messages.length;
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
      itemCount: count + (_hasOlder ? 1 : 0),
      findChildIndexCallback: (key) {
        if (key is! ValueKey<Object>) return null;
        final index = _messages.indexWhere(
          (message) => message.id == key.value,
        );
        return index < 0 ? null : count - 1 - index;
      },
      itemBuilder: (context, index) {
        if (index == count) {
          return _OlderMessagesRow(
            key: ValueKey('older-than-${_messages.first.seq}'),
            failed: _olderFailed,
            onLoad: _loadOlder,
          );
        }
        final message = _messages[count - 1 - index];
        return AgentGroupMessageTile(
          key: ValueKey<Object>(message.id),
          message: message,
          author: members[message.authorMemberId],
        );
      },
    );
  }
}

/// The row above the oldest loaded message. The lazy list builds it when the
/// reader comes near, which is what loads the next page.
class _OlderMessagesRow extends StatefulWidget {
  const _OlderMessagesRow({
    super.key,
    required this.failed,
    required this.onLoad,
  });

  final bool failed;
  final Future<void> Function() onLoad;

  @override
  State<_OlderMessagesRow> createState() => _OlderMessagesRowState();
}

class _OlderMessagesRowState extends State<_OlderMessagesRow> {
  @override
  void initState() {
    super.initState();
    if (!widget.failed) unawaited(widget.onLoad());
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Center(
      child: widget.failed
          ? TextButton(
              onPressed: () => unawaited(widget.onLoad()),
              child: Text(context.l10n.agentGroupsRetry),
            )
          : const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
    ),
  );
}
