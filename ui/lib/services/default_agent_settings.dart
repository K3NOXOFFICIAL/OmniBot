import 'package:flutter/foundation.dart';
import 'package:ui/models/conversation_model.dart';
import 'package:ui/models/conversation_thread_target.dart';
import 'package:ui/services/storage_service.dart';

/// The agent that new chats and the home screen start with.
abstract final class DefaultAgentSettings {
  static const String builtInAgentId = 'xiaowan-acp';

  /// Chat without an agent. The same id as in the new conversation selector.
  static const String pureChatId = 'chat';

  static const String _idKey = 'chat.default_agent';
  static const String _nameKey = 'chat.default_agent.name';

  /// Counts changes, so that open pages can follow them.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// The saved choice: an agent id or [pureChatId].
  static String get id {
    final saved = StorageService.getString(_idKey)?.trim() ?? '';
    return saved.isEmpty ? builtInAgentId : saved;
  }

  /// Shown until the agent list is loaded.
  static String? get name => StorageService.getString(_nameKey);

  static bool get isPureChat => id == pureChatId;

  /// The agent for a chat that must have one.
  static String get agentId => isPureChat ? builtInAgentId : id;

  static Future<bool> save(String id, {String? name}) async {
    final saved =
        await StorageService.setString(_nameKey, name ?? '') &&
        await StorageService.setString(_idKey, id);
    if (saved) revision.value++;
    return saved;
  }

  static ConversationThreadTarget newConversationTarget() =>
      ConversationThreadTarget.newConversation(
        mode: isPureChat ? ConversationMode.chatOnly : ConversationMode.agent,
        agentId: agentId,
        requestKey: DateTime.now().microsecondsSinceEpoch.toString(),
      );
}
