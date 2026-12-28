import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/storage_service.dart';

/// What the composer's send does while the agent is still working.
enum ChatBusySendBehavior {
  queue('queue'),
  steer('steer'),
  stopAndSend('stop_and_send');

  const ChatBusySendBehavior(this.storageValue);

  final String storageValue;

  static ChatBusySendBehavior? fromStorage(String? value) {
    for (final behavior in values) {
      if (behavior.storageValue == value) return behavior;
    }
    return null;
  }

  String label(AppLocalizations l10n) => switch (this) {
    queue => l10n.chatQueueNext,
    steer => l10n.chatQueueSteer,
    stopAndSend => l10n.chatStopAndSend,
  };

  String description(AppLocalizations l10n) => switch (this) {
    queue => l10n.chatQueueNextDescription,
    steer => l10n.chatQueueSteerDescription,
    stopAndSend => l10n.chatStopAndSendDescription,
  };
}

/// The saved default for [ChatBusySendBehavior] and its per-agent overrides.
abstract final class ChatSendBehaviorSettings {
  static const String _defaultKey = 'chat.busy_send_behavior';

  static String _agentKey(String agentId) =>
      '$_defaultKey.agent.${agentId.trim()}';

  static ChatBusySendBehavior get defaultBehavior =>
      ChatBusySendBehavior.fromStorage(StorageService.getString(_defaultKey)) ??
      ChatBusySendBehavior.queue;

  static Future<bool> setDefaultBehavior(ChatBusySendBehavior behavior) =>
      StorageService.setString(_defaultKey, behavior.storageValue);

  /// Null when the agent follows the default.
  static ChatBusySendBehavior? overrideFor(String agentId) =>
      ChatBusySendBehavior.fromStorage(
        StorageService.getString(_agentKey(agentId)),
      );

  /// A null [behavior] makes the agent follow the default again.
  static Future<bool> setOverride(
    String agentId,
    ChatBusySendBehavior? behavior,
  ) => behavior == null
      ? StorageService.remove(_agentKey(agentId))
      : StorageService.setString(_agentKey(agentId), behavior.storageValue);

  /// Saves the value that [resolve] returns for the agent: its override when
  /// it has one, otherwise the shared default.
  static Future<bool> setDefaultFor(
    String? agentId,
    ChatBusySendBehavior behavior,
  ) =>
      agentId != null &&
          agentId.trim().isNotEmpty &&
          overrideFor(agentId) != null
      ? setOverride(agentId, behavior)
      : setDefaultBehavior(behavior);

  static ChatBusySendBehavior resolve(String? agentId) {
    final override = agentId == null || agentId.trim().isEmpty
        ? null
        : overrideFor(agentId);
    return override ?? defaultBehavior;
  }
}
