import 'dart:async';

import 'package:flutter/services.dart';
import 'package:ui/models/agent_group.dart';

/// This build has no native side for group chats.
class AgentGroupsUnavailableException implements Exception {
  const AgentGroupsUnavailableException();
}

/// The native group ledger. It is the only source of group state: callers
/// re-read after a change instead of folding events into a local copy.
class AgentGroupService {
  static const channel = MethodChannel('cn.com.omnimind.bot/agent_groups');

  static final _changes = StreamController<Object>.broadcast(
    onListen: () => channel.setMethodCallHandler(_handleNativeCall),
  );

  /// Ids of groups whose ledger changed.
  static Stream<Object> get changes => _changes.stream;

  static Future<void> _handleNativeCall(MethodCall call) async {
    final arguments = call.arguments;
    if (call.method != 'groupChanged' || arguments is! Map) return;
    final groupId = arguments['groupId'];
    if (groupId != null) _changes.add(groupId as Object);
  }

  static Future<List<AgentGroup>> listGroups() async =>
      _parseList(await _invoke('listGroups'), AgentGroup.tryParse);

  static Future<AgentGroup?> getGroup(Object groupId) async =>
      AgentGroup.tryParse(await _invoke('getGroup', {'groupId': groupId}));

  static Future<List<EligibleAgent>> listEligibleAgents() async =>
      _parseList(await _invoke('listEligibleAgents'), EligibleAgent.tryParse);

  static Future<AgentGroup?> createGroup({
    required String title,
    required AgentGroupTurnPolicy turnPolicy,
    required int maxTurns,
    int? tokenBudget,
    required List<AgentGroupMemberDraft> members,
  }) async => AgentGroup.tryParse(
    await _invoke('createGroup', {
      'title': title,
      'turnPolicy': turnPolicy.wireName,
      'maxTurns': maxTurns,
      'tokenBudget': ?tokenBudget,
      'members': [for (final member in members) member.toMap()],
    }),
  );

  static Future<void> updateGroup(
    Object groupId, {
    String? title,
    AgentGroupTurnPolicy? turnPolicy,
    int? maxTurns,
    int? tokenBudget,
  }) => _invoke('updateGroup', {
    'groupId': groupId,
    'title': ?title,
    'turnPolicy': ?turnPolicy?.wireName,
    'maxTurns': ?maxTurns,
    'tokenBudget': ?tokenBudget,
  });

  static Future<void> addMember(Object groupId, AgentGroupMemberDraft member) =>
      _invoke('addMember', {'groupId': groupId, ...member.toMap()});

  static Future<void> updateMember(
    Object memberId, {
    String? displayName,
    String? role,
    bool? muted,
    int? position,
  }) => _invoke('updateMember', {
    'memberId': memberId,
    'displayName': ?displayName,
    'role': ?role,
    'muted': ?muted,
    'position': ?position,
  });

  static Future<void> removeMember(Object memberId) =>
      _invoke('removeMember', {'memberId': memberId});

  /// Newest message last. [beforeSeq] pages towards older messages.
  static Future<List<AgentGroupMessage>> listMessages(
    Object groupId, {
    int? beforeSeq,
    required int limit,
  }) async => _parseList(
    await _invoke('listMessages', {
      'groupId': groupId,
      'beforeSeq': ?beforeSeq,
      'limit': limit,
    }),
    AgentGroupMessage.tryParse,
  );

  static Future<void> sendMessage(Object groupId, String text) =>
      _invoke('sendMessage', {'groupId': groupId, 'text': text});

  static Future<void> stop(Object groupId) =>
      _invoke('stop', {'groupId': groupId});

  static Future<void> resume(Object groupId) =>
      _invoke('resume', {'groupId': groupId});

  static Future<void> deleteGroup(Object groupId) =>
      _invoke('deleteGroup', {'groupId': groupId});

  static Future<Object?> _invoke(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    try {
      return await channel.invokeMethod<Object?>(method, arguments);
    } on MissingPluginException {
      throw const AgentGroupsUnavailableException();
    }
  }

  static List<T> _parseList<T extends Object>(
    Object? value,
    T? Function(Object? value) parse,
  ) => value is List
      ? value.map(parse).whereType<T>().toList(growable: false)
      : const [];
}
