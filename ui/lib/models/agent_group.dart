// Group chat records as the native ledger reports them. Records without an
// identity parse to null; every other missing field gets a safe default.
//
// Ids are opaque: they go back to native exactly as they arrived.

enum AgentGroupTurnPolicy {
  mention('mention'),
  roundRobin('round_robin');

  const AgentGroupTurnPolicy(this.wireName);
  final String wireName;
}

enum AgentGroupState {
  idle('idle'),
  running('running'),
  waitingApproval('waiting_approval'),
  paused('paused'),

  /// Paused until the user lets the active member receive personal data.
  waitingConsent('waiting_consent');

  const AgentGroupState(this.wireName);
  final String wireName;
}

enum AgentGroupMessageState { pending, done, failed, passed }

const int kAgentGroupDefaultMaxTurns = 6;

String _string(Object? value) => value is String ? value : '';

int? _int(Object? value) => value is num ? value.toInt() : null;

class AgentGroup {
  const AgentGroup({
    required this.id,
    required this.title,
    required this.turnPolicy,
    required this.maxTurns,
    required this.tokenBudget,
    required this.state,
    required this.activeMemberId,
    required this.turnsUsed,
    required this.updatedAt,
    required this.members,
  });

  static AgentGroup? tryParse(Object? value) {
    if (value is! Map || value['id'] == null) return null;
    final rawMembers = value['members'];
    final members = rawMembers is List
        ? rawMembers
              .map(AgentGroupMember.tryParse)
              .whereType<AgentGroupMember>()
              .toList()
        : <AgentGroupMember>[];
    members.sort((a, b) => a.position.compareTo(b.position));
    return AgentGroup(
      id: value['id'] as Object,
      title: _string(value['title']),
      turnPolicy: AgentGroupTurnPolicy.values.firstWhere(
        (policy) => policy.wireName == value['turnPolicy'],
        orElse: () => AgentGroupTurnPolicy.mention,
      ),
      maxTurns: _int(value['maxTurns']) ?? kAgentGroupDefaultMaxTurns,
      tokenBudget: _int(value['tokenBudget']),
      state: AgentGroupState.values.firstWhere(
        (state) => state.wireName == value['state'],
        orElse: () => AgentGroupState.idle,
      ),
      activeMemberId: value['activeMemberId'] as Object?,
      turnsUsed: _int(value['turnsUsed']) ?? 0,
      updatedAt: _int(value['updatedAt']) ?? 0,
      members: List.unmodifiable(members),
    );
  }

  final Object id;
  final String title;
  final AgentGroupTurnPolicy turnPolicy;
  final int maxTurns;
  final int? tokenBudget;
  final AgentGroupState state;
  final Object? activeMemberId;
  final int turnsUsed;
  final int updatedAt;

  /// Sorted by position.
  final List<AgentGroupMember> members;
}

class AgentGroupMember {
  const AgentGroupMember({
    required this.id,
    required this.conversationId,
    required this.agentId,
    required this.displayName,
    required this.role,
    required this.position,
    required this.muted,
  });

  static AgentGroupMember? tryParse(Object? value) {
    if (value is! Map || value['id'] == null) return null;
    final agentId = _string(value['agentId']);
    final displayName = _string(value['displayName']).trim();
    return AgentGroupMember(
      id: value['id'] as Object,
      conversationId: _int(value['conversationId']),
      agentId: agentId,
      displayName: displayName.isEmpty ? agentId : displayName,
      role: _string(value['role']),
      position: _int(value['position']) ?? 0,
      muted: value['muted'] == true,
    );
  }

  final Object id;
  final int? conversationId;
  final String agentId;
  final String displayName;
  final String role;
  final int position;
  final bool muted;
}

/// A member that native has not created yet.
class AgentGroupMemberDraft {
  const AgentGroupMemberDraft({
    required this.agentId,
    required this.displayName,
    this.role = '',
  });

  final String agentId;
  final String displayName;
  final String role;

  Map<String, Object?> toMap() => {
    'agentId': agentId,
    'displayName': displayName,
    'role': role,
  };
}

class EligibleAgent {
  const EligibleAgent({
    required this.agentId,
    required this.name,
    required this.eligible,
    required this.reason,
  });

  static EligibleAgent? tryParse(Object? value) {
    if (value is! Map) return null;
    final agentId = _string(value['agentId']);
    if (agentId.isEmpty) return null;
    final name = _string(value['name']).trim();
    return EligibleAgent(
      agentId: agentId,
      name: name.isEmpty ? agentId : name,
      eligible: value['eligible'] == true,
      reason: _string(value['reason']),
    );
  }

  final String agentId;
  final String name;
  final bool eligible;

  /// Why the agent cannot join; empty when it can.
  final String reason;
}

class AgentGroupMessage {
  const AgentGroupMessage({
    required this.id,
    required this.seq,
    required this.authorMemberId,
    required this.text,
    required this.state,
    required this.createdAt,
  });

  static AgentGroupMessage? tryParse(Object? value) {
    if (value is! Map || value['id'] == null) return null;
    final seq = _int(value['seq']);
    if (seq == null) return null;
    return AgentGroupMessage(
      id: value['id'] as Object,
      seq: seq,
      authorMemberId: value['authorMemberId'] as Object?,
      text: _string(value['text']),
      state: AgentGroupMessageState.values.firstWhere(
        (state) => state.name == value['state'],
        orElse: () => AgentGroupMessageState.done,
      ),
      createdAt: _int(value['createdAt']) ?? 0,
    );
  }

  final Object id;
  final int seq;

  /// Null when the user wrote the message.
  final Object? authorMemberId;
  final String text;
  final AgentGroupMessageState state;
  final int createdAt;
}
