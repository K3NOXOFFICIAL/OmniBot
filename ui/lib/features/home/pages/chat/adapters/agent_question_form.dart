import 'dart:convert';

/// Vendor metadata some agents attach to `elicitation/create`. It only adds
/// option descriptions; the schema alone is always sufficient.
const String _kQuestionMetaKey = 'omnibot/questions';
const String _kCustomFieldSuffix = '_custom';

class AgentQuestionOption {
  const AgentQuestionOption({
    required this.value,
    required this.label,
    this.description = '',
  });

  final String value;
  final String label;
  final String description;
}

class AgentQuestion {
  const AgentQuestion({
    required this.name,
    required this.header,
    required this.text,
    required this.options,
    required this.multiSelect,
    required this.required,
    this.customName,
    this.defaults = const <String>[],
  });

  final String name;
  final String header;
  final String text;
  final List<AgentQuestionOption> options;
  final bool multiSelect;
  final bool required;

  /// Schema field that carries a typed answer next to the listed options.
  final String? customName;
  final List<String> defaults;

  bool get isFreeText => options.isEmpty;
  bool get acceptsText => isFreeText || customName != null;
}

/// An ACP elicitation form whose fields are choices or plain text.
class AgentQuestionForm {
  const AgentQuestionForm(this.questions);

  final List<AgentQuestion> questions;

  /// Returns null when the card is not such a form (URL elicitation, numeric
  /// or boolean fields, malformed payload); those keep the inline fallback.
  static AgentQuestionForm? fromCard(Map<String, dynamic> card) {
    if (card['structuredElicitation'] != true) return null;
    final params = _map(card['rawParamsJson']);
    final source = _schemaOwner(params);
    if (source == null) return null;
    final properties = _map(source.schema['properties']);
    if (properties == null || properties.isEmpty) return null;
    final required = source.schema['required'];
    final requiredNames = required is List
        ? required.map((value) => value.toString()).toSet()
        : const <String>{};
    final meta = _questionMeta(source.owner) ?? _questionMeta(params!);

    final questions = <AgentQuestion>[];
    for (final entry in properties.entries) {
      final field = _map(entry.value);
      if (field == null) return null;
      if (_isCustomField(entry.key, properties)) continue;
      final multiSelect = field['type']?.toString() == 'array';
      if (!multiSelect && (field['type'] ?? 'string').toString() != 'string') {
        return null;
      }
      final hints = meta?[entry.key];
      final options = _options(
        multiSelect ? _map(field['items']) : field,
        hints,
      );
      if (multiSelect && options.isEmpty) return null;
      final customName = '${entry.key}$_kCustomFieldSuffix';
      final title = _text(field['title']);
      final description = _text(field['description']);
      final defaultValue = field['default'];
      questions.add(
        AgentQuestion(
          name: entry.key,
          header: _first([_text(hints?['header']), title, entry.key]),
          text: _first([
            _text(hints?['question']),
            description,
            title,
            entry.key,
          ]),
          options: options,
          multiSelect: multiSelect,
          required: requiredNames.contains(entry.key),
          customName: options.isNotEmpty && properties.containsKey(customName)
              ? customName
              : null,
          defaults: defaultValue is List
              ? defaultValue.map((value) => value.toString()).toList()
              : [if (_text(defaultValue).isNotEmpty) _text(defaultValue)],
        ),
      );
    }
    return questions.isEmpty ? null : AgentQuestionForm(questions);
  }

  static bool _isCustomField(String name, Map<String, dynamic> properties) {
    if (!name.endsWith(_kCustomFieldSuffix)) return false;
    final base = _map(
      properties[name.substring(0, name.length - _kCustomFieldSuffix.length)],
    );
    if (base == null) return false;
    return _choiceList(base) != null ||
        _choiceList(_map(base['items'])) != null;
  }

  static List<dynamic>? _choiceList(Map<String, dynamic>? field) {
    final values = field?['oneOf'] ?? field?['anyOf'] ?? field?['enum'];
    return values is List && values.isNotEmpty ? values : null;
  }

  static List<AgentQuestionOption> _options(
    Map<String, dynamic>? field,
    Map<String, dynamic>? hints,
  ) {
    final choices = hints?['choices'];
    final descriptions = hints?['descriptions'];
    final options = <AgentQuestionOption>[];
    final seen = <String>{};
    for (final item in _choiceList(field) ?? const <dynamic>[]) {
      final map = item is Map ? _map(item) : null;
      final value = map == null ? _text(item) : _text(map['const']);
      if (value.isEmpty || !seen.add(value)) continue;
      final label = _first([_text(map?['title']), value]);
      final hintIndex = choices is List
          ? choices.indexWhere((c) => _text(c) == value || _text(c) == label)
          : -1;
      options.add(
        AgentQuestionOption(
          value: value,
          label: label,
          description: _first([
            if (descriptions is List &&
                hintIndex >= 0 &&
                hintIndex < descriptions.length)
              _text(descriptions[hintIndex]),
            _text(map?['description']),
          ]),
        ),
      );
    }
    return options;
  }

  static Map<String, Map<String, dynamic>>? _questionMeta(
    Map<String, dynamic> owner,
  ) {
    final items = _map(owner['_meta'])?[_kQuestionMetaKey];
    if (items is! List) return null;
    return {
      for (final item in items.map(_map).whereType<Map<String, dynamic>>())
        _text(item['qid']): item,
    };
  }

  static ({Map<String, dynamic> owner, Map<String, dynamic> schema})?
  _schemaOwner(Map<String, dynamic>? params) {
    if (params == null) return null;
    for (final key in const [
      'requestedSchema',
      'requested_schema',
      'schema',
      'inputSchema',
      'input_schema',
    ]) {
      final schema = _map(params[key]);
      if (schema != null) return (owner: params, schema: schema);
    }
    for (final key in const ['request', 'elicitation', 'params']) {
      final nested = _schemaOwner(_map(params[key]));
      if (nested != null) return nested;
    }
    return null;
  }

  static Map<String, dynamic>? _map(Object? value) {
    if (value is Map) {
      return value.map((key, nested) => MapEntry(key.toString(), nested));
    }
    if (value is! String || value.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(value);
      return decoded is Map ? _map(decoded) : null;
    } on FormatException {
      return null;
    }
  }

  static String _text(Object? value) => value?.toString().trim() ?? '';

  static String _first(Iterable<String> values) =>
      values.firstWhere((value) => value.isNotEmpty, orElse: () => '');
}
