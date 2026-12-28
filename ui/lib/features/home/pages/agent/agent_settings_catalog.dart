import 'package:ui/features/home/pages/agent/claude_settings_catalog.dart';

/// English and Chinese text of a setting.
class SettingText {
  const SettingText(this.en, this.zh);

  final String en;
  final String zh;

  String of(bool english) => english ? en : zh;
}

enum AgentSettingType { toggle, choice, number, text }

/// One key of an Agent settings file. A new key is one entry in a catalogue.
class AgentSetting {
  const AgentSetting(
    this.key,
    this.type,
    this.title,
    this.description, {
    this.defaultValue,
    this.choices = const {},
    this.risks = const {},
    this.min,
  });

  /// Key path in the file, joined with dots.
  final String key;
  final AgentSettingType type;
  final SettingText title;
  final SettingText description;

  /// What the Agent uses while the key is absent; null when it decides itself.
  final Object? defaultValue;
  final Map<String, SettingText> choices;

  /// Values that weaken protection, each with what it means.
  final Map<Object, SettingText> risks;
  final int? min;

  List<String> get path => key.split('.');

  /// The stored value, or null when the key is absent.
  Object? valueIn(Map<String, dynamic> root) {
    Object? value = root;
    for (final part in path) {
      if (value is! Map) return null;
      value = value[part];
    }
    return value;
  }

  /// Whether [value] is one this row can show and edit.
  bool accepts(Object? value) => switch (type) {
    AgentSettingType.toggle => value is bool,
    AgentSettingType.number => value is num,
    AgentSettingType.choice || AgentSettingType.text => value is String,
  };

  /// What a change from [current] to [next] weakens; null is the absent key.
  SettingText? riskOf(Object? current, Object? next) {
    final effective = next ?? defaultValue;
    if (effective == (current ?? defaultValue)) return null;
    return risks[effective];
  }
}

class AgentSettingGroup {
  const AgentSettingGroup(this.title, this.settings);

  final SettingText title;
  final List<AgentSetting> settings;
}

/// A value the app manages. The page only says whether the file holds one.
class ManagedAgentSetting {
  const ManagedAgentSetting(this.keys, this.title, this.description);

  final List<String> keys;
  final SettingText title;
  final SettingText description;
}

class AgentSettingsCatalog {
  const AgentSettingsCatalog({
    required this.harnessId,
    required this.groups,
    required this.managed,
  });

  final String harnessId;
  final List<AgentSettingGroup> groups;
  final List<ManagedAgentSetting> managed;
}

/// By the kind that `agent/config/read` reports.
const _catalogsByKind = <String, AgentSettingsCatalog>{
  'json': claudeSettingsCatalog,
};

AgentSettingsCatalog? agentSettingsForKind(String kind) =>
    _catalogsByKind[kind];

bool hasAgentSettings(String harnessId) =>
    _catalogsByKind.values.any((catalog) => catalog.harnessId == harnessId);
