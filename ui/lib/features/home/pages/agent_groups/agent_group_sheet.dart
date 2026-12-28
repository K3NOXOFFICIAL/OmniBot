import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/models/agent_group.dart';
import 'package:ui/services/agent_group_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/agent_brand_icon.dart';
import 'package:ui/widgets/gradient_button.dart';
import 'package:ui/widgets/omni_segmented_slider.dart';
import 'package:ui/widgets/settings_detail_sheet.dart';
import 'package:ui/widgets/settings_ui.dart';

const _minMembers = 2;
const _maxMembers = 6;
const _turnLimit = 30;

/// Creates a group chat, or edits [group]. Returns the saved group, or null
/// when the user closed the sheet without saving.
Future<AgentGroup?> showAgentGroupSheet(
  BuildContext context, {
  AgentGroup? group,
}) => showSettingsDetailSheet<AgentGroup>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _AgentGroupSheet(group: group),
);

/// One member row of the form.
class _MemberForm {
  _MemberForm.added(this.agentId, String displayName)
    : name = TextEditingController(text: displayName),
      role = TextEditingController();

  _MemberForm.saved(AgentGroupMember member)
    : agentId = member.agentId,
      memberId = member.id,
      name = TextEditingController(text: member.displayName),
      role = TextEditingController(text: member.role);

  final String agentId;
  final TextEditingController name;
  final TextEditingController role;

  /// Null until the ledger knows this member.
  Object? memberId;

  /// Native accepted the member, but its id was not read back yet.
  bool sent = false;

  AgentGroupMemberDraft get draft => AgentGroupMemberDraft(
    agentId: agentId,
    displayName: name.text.trim(),
    role: role.text.trim(),
  );

  void dispose() {
    name.dispose();
    role.dispose();
  }
}

class _AgentGroupSheet extends StatefulWidget {
  const _AgentGroupSheet({this.group});

  final AgentGroup? group;

  @override
  State<_AgentGroupSheet> createState() => _AgentGroupSheetState();
}

class _AgentGroupSheetState extends State<_AgentGroupSheet> {
  late final _title = TextEditingController(text: widget.group?.title);
  late final _budget = TextEditingController(
    text: _budgetOf(widget.group) == 0 ? '' : '${_budgetOf(widget.group)}',
  );
  late final List<_MemberForm> _members = [
    for (final member in widget.group?.members ?? const <AgentGroupMember>[])
      _MemberForm.saved(member),
  ];

  // Removed rows stay alive until the sheet closes: their text fields may
  // still be mounted in the frame that removes them.
  final List<_MemberForm> _removed = [];
  late AgentGroupTurnPolicy _turnPolicy =
      widget.group?.turnPolicy ?? AgentGroupTurnPolicy.mention;
  late int _maxTurns = widget.group?.maxTurns ?? kAgentGroupDefaultMaxTurns;

  /// Null while loading.
  List<EligibleAgent>? _agents;
  bool _agentsFailed = false;
  bool _showErrors = false;
  bool _saving = false;
  bool _editFailed = false;
  String? _saveError;

  static int _budgetOf(AgentGroup? group) => group?.tokenBudget ?? 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAgents());
  }

  @override
  void dispose() {
    _title.dispose();
    _budget.dispose();
    for (final member in [..._members, ..._removed]) {
      member.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAgents() async {
    List<EligibleAgent>? agents;
    try {
      agents = await AgentGroupService.listEligibleAgents();
    } on AgentGroupsUnavailableException {
      debugPrint('listEligibleAgents is unavailable');
    } on PlatformException catch (error) {
      debugPrint('listEligibleAgents failed: ${error.code}');
    }
    if (!mounted) return;
    setState(() {
      _agents = agents;
      _agentsFailed = agents == null;
    });
  }

  void _addMember(EligibleAgent agent) {
    final taken = {for (final member in _members) _nameKey(member)};
    var name = agent.name;
    for (var n = 2; taken.contains(name.toLowerCase()); n++) {
      name = '${agent.name} $n';
    }
    setState(() => _members.add(_MemberForm.added(agent.agentId, name)));
  }

  void _removeMember(_MemberForm member) => setState(() {
    _members.remove(member);
    _removed.add(member);
  });

  static String _nameKey(_MemberForm member) =>
      member.name.text.trim().toLowerCase();

  String? _nameError(_MemberForm member) {
    final key = _nameKey(member);
    if (key.isEmpty) return context.l10n.agentGroupNameRequired;
    // Mentions address a member by name, so a name must be unique.
    return _members.where((other) => _nameKey(other) == key).length > 1
        ? context.l10n.agentGroupNameDuplicate
        : null;
  }

  bool get _membersValid =>
      _members.length >= _minMembers && _members.length <= _maxMembers;

  bool get _valid =>
      _title.text.trim().isNotEmpty &&
      _membersValid &&
      _members.every((member) => _nameError(member) == null);

  Future<void> _save() async {
    if (_saving) return;
    if (!_valid) {
      setState(() => _showErrors = true);
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final group = widget.group;
    try {
      final saved = group == null ? await _create() : await _update(group);
      if (mounted) Navigator.pop(context, saved);
      return;
    } on AgentGroupsUnavailableException {
      if (mounted) _saveError = context.l10n.agentGroupsUnavailable;
    } on PlatformException catch (error) {
      debugPrint('saving a group failed: ${error.code}');
      if (mounted) {
        _saveError = [
          context.l10n.agentGroupSaveFailed,
          ?error.message,
        ].join('\n');
      }
    }
    _editFailed = group != null;
    if (mounted) setState(() => _saving = false);
  }

  Future<AgentGroup?> _create() {
    final budget = int.tryParse(_budget.text) ?? 0;
    return AgentGroupService.createGroup(
      title: _title.text.trim(),
      turnPolicy: _turnPolicy,
      maxTurns: _maxTurns,
      tokenBudget: budget == 0 ? null : budget,
      members: [for (final member in _members) member.draft],
    );
  }

  /// Sends only what differs from the ledger. Native has no combined edit, so
  /// a failure can leave some changes applied; a retry compares with a fresh
  /// read and sends the rest.
  Future<AgentGroup> _update(AgentGroup original) async {
    final id = original.id;
    var base = original;
    if (_editFailed) {
      base = await AgentGroupService.getGroup(id) ?? original;
      _claimSentMembers(base);
    }
    var changed = _editFailed;

    final title = _title.text.trim();
    final budget = int.tryParse(_budget.text) ?? 0;
    final titleChanged = title != base.title;
    final policyChanged = _turnPolicy != base.turnPolicy;
    final turnsChanged = _maxTurns != base.maxTurns;
    final budgetChanged = budget != _budgetOf(base);
    if (titleChanged || policyChanged || turnsChanged || budgetChanged) {
      changed = true;
      await AgentGroupService.updateGroup(
        id,
        title: titleChanged ? title : null,
        turnPolicy: policyChanged ? _turnPolicy : null,
        maxTurns: turnsChanged ? _maxTurns : null,
        // An omitted budget means "unchanged"; 0 clears the limit.
        tokenBudget: budgetChanged ? budget : null,
      );
    }

    final forms = {for (final member in _members) member.memberId: member};
    final removals = <Object>[];
    for (final member in base.members) {
      final form = forms[member.id];
      if (form == null) {
        removals.add(member.id);
        continue;
      }
      final draft = form.draft;
      final nameChanged = draft.displayName != member.displayName;
      final roleChanged = draft.role != member.role;
      if (!nameChanged && !roleChanged) continue;
      changed = true;
      await AgentGroupService.updateMember(
        member.id,
        displayName: nameChanged ? draft.displayName : null,
        role: roleChanged ? draft.role : null,
      );
    }

    // The group must hold 2 to 6 members after every single call.
    final additions = [
      for (final member in _members)
        if (member.memberId == null) member,
    ];
    var count = base.members.length;
    while (additions.isNotEmpty || removals.isNotEmpty) {
      changed = true;
      if (additions.isNotEmpty && (count < _maxMembers || removals.isEmpty)) {
        final member = additions.removeAt(0);
        await AgentGroupService.addMember(id, member.draft);
        member.sent = true;
        count++;
      } else {
        await AgentGroupService.removeMember(removals.removeAt(0));
        count--;
      }
    }
    if (!changed) return original;
    return await AgentGroupService.getGroup(id) ?? original;
  }

  /// Gives members that an earlier attempt added the id native chose for them.
  void _claimSentMembers(AgentGroup ledger) {
    final sent = [..._members, ..._removed].where((form) => form.sent);
    for (final member in ledger.members) {
      final forms = [..._members, ..._removed];
      if (forms.any((form) => form.memberId == member.id)) continue;
      for (final form in sent) {
        if (form.memberId == null && form.agentId == member.agentId) {
          form.memberId = member.id;
          break;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SettingsDetailSheet(
      avoidKeyboard: true,
      title: widget.group == null ? l10n.agentGroupNew : l10n.agentGroupEdit,
      body: AbsorbPointer(
        absorbing: _saving,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('agent-group-title'),
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.agentGroupTitleLabel,
                errorText: _showErrors && _title.text.trim().isEmpty
                    ? l10n.agentGroupTitleRequired
                    : null,
              ),
            ),
            _buildHeading(l10n.agentGroupMembers),
            _buildNote(
              l10n.agentGroupMembersHint,
              isError: _showErrors && !_membersValid,
            ),
            for (final member in _members) _buildMember(member),
            _buildHeading(l10n.agentGroupAddAgent),
            ..._buildAgents(),
            _buildHeading(l10n.agentGroupTurnPolicy),
            const SizedBox(height: 6),
            OmniSegmentedSlider<AgentGroupTurnPolicy>(
              keyPrefix: 'agent-group-policy',
              value: _turnPolicy,
              options: [
                OmniSegmentedOption(
                  value: AgentGroupTurnPolicy.mention,
                  label: l10n.agentGroupPolicyMention,
                  id: AgentGroupTurnPolicy.mention.wireName,
                ),
                OmniSegmentedOption(
                  value: AgentGroupTurnPolicy.roundRobin,
                  label: l10n.agentGroupPolicyRoundRobin,
                  id: AgentGroupTurnPolicy.roundRobin.wireName,
                ),
              ],
              onChanged: (policy) => setState(() => _turnPolicy = policy),
            ),
            const SizedBox(height: 6),
            _buildNote(switch (_turnPolicy) {
              AgentGroupTurnPolicy.mention => l10n.agentGroupPolicyMentionHint,
              AgentGroupTurnPolicy.roundRobin =>
                l10n.agentGroupPolicyRoundRobinHint,
            }),
            OmniSettingsTile(
              padding: const EdgeInsets.symmetric(vertical: 12),
              title: l10n.agentGroupMaxTurns,
              subtitle: l10n.agentGroupMaxTurnsHint,
              translateText: false,
              trailing: OmniSettingsDropdown<int>(
                dropdownKey: const ValueKey('agent-group-max-turns'),
                value: _maxTurns,
                options: [
                  for (var turns = 1; turns <= _turnLimit; turns++)
                    OmniSettingsOption(value: turns, label: '$turns'),
                ],
                onChanged: (turns) =>
                    setState(() => _maxTurns = turns ?? _maxTurns),
              ),
            ),
            TextField(
              key: const ValueKey('agent-group-budget'),
              controller: _budget,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(9),
              ],
              decoration: InputDecoration(
                labelText: l10n.agentGroupTokenBudget,
                hintText: l10n.agentGroupTokenBudgetNone,
              ),
            ),
          ],
        ),
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_saveError != null) ...[
            Semantics(
              liveRegion: true,
              child: _buildNote(_saveError!, isError: true),
            ),
            const SizedBox(height: 8),
          ],
          GradientButton(
            key: const ValueKey('agent-group-save'),
            width: double.infinity,
            height: 48,
            text: widget.group == null
                ? l10n.agentGroupCreate
                : l10n.agentGroupSave,
            enabled: !_saving,
            onTap: () => unawaited(_save()),
          ),
        ],
      ),
    );
  }

  Widget _buildHeading(String text) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 2),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: context.omniPalette.textPrimary,
      ),
    ),
  );

  Widget _buildNote(String text, {bool isError = false}) => Text(
    text,
    style: TextStyle(
      fontSize: 12,
      height: 1.45,
      color: isError
          ? Theme.of(context).colorScheme.error
          : context.omniPalette.textSecondary,
    ),
  );

  Widget _buildMember(_MemberForm member) {
    final l10n = context.l10n;
    return Padding(
      key: ObjectKey(member),
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: AgentBrandIcon(agentId: member.agentId, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                TextField(
                  controller: member.name,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: l10n.agentGroupMemberName,
                    errorText: _showErrors ? _nameError(member) : null,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: member.role,
                  minLines: 1,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: l10n.agentGroupMemberRole,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.agentGroupRemoveMember,
            icon: const Icon(LucideIcons.x, size: 18),
            onPressed: () => _removeMember(member),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildAgents() {
    final l10n = context.l10n;
    if (_agentsFailed) {
      return [
        _buildNote(l10n.agentGroupAgentsLoadFailed, isError: true),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () {
              setState(() => _agentsFailed = false);
              unawaited(_loadAgents());
            },
            child: Text(l10n.agentGroupsRetry),
          ),
        ),
      ];
    }
    final agents = _agents;
    if (agents == null) {
      return const [
        Padding(
          padding: EdgeInsets.all(12),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    final full = _members.length >= _maxMembers;
    return [
      for (final agent in agents)
        Opacity(
          key: ValueKey('agent-group-agent-${agent.agentId}'),
          opacity: agent.eligible && !full ? 1 : 0.5,
          child: OmniSettingsTile(
            padding: const EdgeInsets.symmetric(vertical: 10),
            leading: AgentBrandIcon(agentId: agent.agentId, size: 22),
            title: agent.name,
            subtitle: agent.eligible
                ? null
                : agent.reason.isEmpty
                ? l10n.agentGroupAgentUnavailable
                : agent.reason,
            translateText: false,
            trailing: agent.eligible
                ? Icon(
                    LucideIcons.plus,
                    size: 18,
                    color: context.omniPalette.accentPrimary,
                  )
                : null,
            onTap: agent.eligible && !full ? () => _addMember(agent) : null,
          ),
        ),
    ];
  }
}
