import 'dart:convert';

/// One set of preferences. An empty field is not set; in an override it keeps
/// the global value. The native `PersonalizationProfile` owns the format.
class PersonalizationProfile {
  const PersonalizationProfile({
    this.preset = '',
    this.personality = '',
    this.tone = '',
    this.length = '',
    this.language = '',
    this.instructions = '',
  });

  static const presets = [
    'balanced',
    'concise',
    'friendly',
    'critical_reviewer',
    'teacher',
  ];
  static const tones = ['neutral', 'warm', 'direct', 'formal'];
  static const lengths = ['short', 'medium', 'detailed'];
  static const maxPersonalityChars = 1000;
  static const maxInstructionsChars = 4000;
  static const maxLanguageChars = 40;

  final String preset;
  final String personality;
  final String tone;
  final String length;
  final String language;
  final String instructions;

  factory PersonalizationProfile.fromMap(Map<dynamic, dynamic> map) {
    String text(String key) => (map[key] ?? '').toString();
    return PersonalizationProfile(
      preset: text('preset'),
      personality: text('personality'),
      tone: text('tone'),
      length: text('length'),
      language: text('language'),
      instructions: text('instructions'),
    );
  }

  PersonalizationProfile copyWith({
    String? preset,
    String? personality,
    String? tone,
    String? length,
    String? language,
    String? instructions,
  }) => PersonalizationProfile(
    preset: preset ?? this.preset,
    personality: personality ?? this.personality,
    tone: tone ?? this.tone,
    length: length ?? this.length,
    language: language ?? this.language,
    instructions: instructions ?? this.instructions,
  );

  /// The set fields only, trimmed as the native side stores them.
  Map<String, String> toMap() => {
    for (final MapEntry(:key, :value) in {
      'preset': preset,
      'personality': personality,
      'tone': tone,
      'length': length,
      'language': language,
      'instructions': instructions,
    }.entries)
      if (value.trim().isNotEmpty) key: value.trim(),
  };

  bool get isEmpty => toMap().isEmpty;

  bool get withinLimits =>
      personality.trim().length <= maxPersonalityChars &&
      instructions.trim().length <= maxInstructionsChars &&
      language.trim().length <= maxLanguageChars;
}

/// The user's personality and instructions, with overrides by Agent id.
class AgentPersonalization {
  const AgentPersonalization({
    this.global = const PersonalizationProfile(),
    this.overrides = const {},
  });

  static const maxOverrides = 20;

  final PersonalizationProfile global;
  final Map<String, PersonalizationProfile> overrides;

  factory AgentPersonalization.decode(String content) {
    if (content.trim().isEmpty) return const AgentPersonalization();
    final map = jsonDecode(content) as Map<String, dynamic>;
    return AgentPersonalization(
      global: PersonalizationProfile.fromMap(map['global'] as Map? ?? const {}),
      overrides: {
        for (final MapEntry(:key, :value)
            in (map['overrides'] as Map? ?? const {}).entries)
          key.toString(): PersonalizationProfile.fromMap(value as Map),
      },
    );
  }

  AgentPersonalization withGlobal(PersonalizationProfile profile) =>
      AgentPersonalization(global: profile, overrides: overrides);

  AgentPersonalization withOverride(
    String agentId,
    PersonalizationProfile profile,
  ) => AgentPersonalization(
    global: global,
    overrides: {...overrides, agentId: profile},
  );

  bool hasOverride(String agentId) => overrides[agentId]?.isEmpty == false;

  int get overrideCount => overrides.keys.where(hasOverride).length;

  bool get withinLimits =>
      global.withinLimits &&
      overrides.values.every((profile) => profile.withinLimits) &&
      overrideCount <= maxOverrides;

  /// Stable for equal settings, so it also serves to detect changes.
  String encode() {
    final ids = overrides.keys.where(hasOverride).toList()..sort();
    return jsonEncode({
      'global': global.toMap(),
      'overrides': {for (final id in ids) id: overrides[id]!.toMap()},
    });
  }
}
