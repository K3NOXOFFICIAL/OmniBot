import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One remembered rating of an answer; the limits match the native store.
@immutable
class AgentFeedbackNote {
  static const int maxTextLength = 300;

  const AgentFeedbackNote({
    required this.id,
    required this.isPositive,
    required this.createdAt,
    this.text = '',
    this.agentId = '',
    this.enabled = true,
  });

  /// Id of the rated message, so a second rating replaces the first one.
  final String id;
  final bool isPositive;
  final String text;

  /// Blank applies the note to every agent.
  final String agentId;
  final bool enabled;
  final int createdAt;

  AgentFeedbackNote copyWith({bool? enabled}) => AgentFeedbackNote(
    id: id,
    isPositive: isPositive,
    createdAt: createdAt,
    text: text,
    agentId: agentId,
    enabled: enabled ?? this.enabled,
  );

  factory AgentFeedbackNote.fromJson(Map<String, dynamic> json) =>
      AgentFeedbackNote(
        id: json['id'] as String,
        isPositive: json['rating'] == 'up',
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
        text: json['text'] as String? ?? '',
        agentId: json['agentId'] as String? ?? '',
        enabled: json['enabled'] != false,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'rating': isPositive ? 'up' : 'down',
    'text': text,
    'agentId': agentId,
    'enabled': enabled,
    'createdAt': createdAt,
  };
}

/// The feedback notes of the native personalization store, newest first.
class AgentFeedbackService {
  AgentFeedbackService._();

  static const MethodChannel _channel = MethodChannel(
    'cn.com.omnimind.bot/AssistCoreEvent',
  );
  static final ValueNotifier<List<AgentFeedbackNote>> notes = ValueNotifier(
    const [],
  );
  static Future<void>? _firstLoad;
  static Future<void>? _lastEdit;

  /// Loads once, for the rating buttons in a chat. They work without it, so a
  /// failure only leaves an earlier rating unmarked.
  static Future<void> ensureLoaded() =>
      _firstLoad ??= load().catchError((Object error) {
        debugPrint('Feedback notes are unavailable: $error');
      });

  static Future<void> load() => _call('getAgentPersonalization');

  static Future<void> save(AgentFeedbackNote note) => _edit(
    (current) => [note, ...current.where((item) => item.id != note.id)],
  );

  static Future<void> delete(String id) =>
      _edit((current) => current.where((item) => item.id != id).toList());

  static AgentFeedbackNote? find(String id) =>
      notes.value.where((note) => note.id == id).firstOrNull;

  // Edits replace the whole list, so each one starts from the stored state and
  // waits for the edit before it.
  static Future<void> _edit(
    List<AgentFeedbackNote> Function(List<AgentFeedbackNote> current) change,
  ) {
    final previous = _lastEdit;
    final edit = Future.sync(() async {
      await previous;
      await load();
      await _call('saveAgentPersonalization', {
        'feedback': jsonEncode(change(notes.value)),
      });
    });
    _lastEdit = edit.catchError((Object _) {});
    return edit;
  }

  static Future<void> _call(String method, [Map<String, String>? args]) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      method,
      args,
    );
    final content = result?['content'] as String? ?? '';
    final raw = content.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(content) as Map<String, dynamic>;
    notes.value = [
      for (final note in raw['feedback'] as List? ?? const [])
        AgentFeedbackNote.fromJson(note as Map<String, dynamic>),
    ];
  }

  @visibleForTesting
  static void debugReset() {
    notes.value = const [];
    _firstLoad = null;
    _lastEdit = null;
  }
}
