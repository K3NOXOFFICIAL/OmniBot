import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:ui/services/storage_service.dart';

/// The commands each Agent advertised last, so a new chat can list them before
/// its session exists. This is a display hint: only the live session decides
/// which commands are valid.
class AgentCommandMemory {
  const AgentCommandMemory._();

  static const String storageKey = 'agent_advertised_commands_v1';
  static const int maxAgents = 16;
  static const int maxCommands = 200;
  static const int maxDescriptionLength = 240;

  static List<Map<String, dynamic>> read(String? agentId) {
    final commands = _readAll()[agentId?.trim()];
    if (commands is! List) return const <Map<String, dynamic>>[];
    return commands
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList(growable: false);
  }

  /// Replaces the whole list of [agentId]. An empty list is a valid update.
  static Future<void> remember(
    String agentId,
    List<Map<String, dynamic>> commands,
  ) async {
    final id = agentId.trim();
    if (id.isEmpty) return;
    try {
      final all = _readAll()..remove(id);
      all[id] = commands
          .take(maxCommands)
          .map((command) {
            final description = (command['description'] ?? '').toString();
            return <String, dynamic>{
              'name': command['name'],
              'description': description.characters
                  .take(maxDescriptionLength)
                  .toString(),
            };
          })
          .toList(growable: false);
      while (all.length > maxAgents) {
        all.remove(all.keys.first);
      }
      final encoded = jsonEncode(all);
      if (encoded == StorageService.getString(storageKey)) return;
      await StorageService.setString(storageKey, encoded);
    } catch (error) {
      debugPrint('Agent command memory was not saved: $error');
    }
  }

  static Map<String, dynamic> _readAll() {
    final raw = StorageService.getString(storageKey);
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } on FormatException catch (error) {
      debugPrint('Agent command memory is unreadable: $error');
      return <String, dynamic>{};
    }
  }
}
