import 'package:flutter/services.dart';

/// One runtime value the owner may change. The native registry owns the list,
/// the limits and the stored state; this is only its row.
class RuntimeTunable {
  const RuntimeTunable._(this._row);

  factory RuntimeTunable.fromMap(Map<dynamic, dynamic> row) =>
      RuntimeTunable._(row);

  final Map<dynamic, dynamic> _row;

  String get key => _row['key'] as String;
  String get type => _row['type'] as String;
  String get group => _row['group'] as String;
  String get unit => _row['unit'] as String;
  String get applies => _row['applies'] as String;
  int get value => _row['value'] as int;
  int get defaultValue => _row['default'] as int;
  int get min => _row['min'] as int;
  int get max => _row['max'] as int;
  bool get changed => _row['changed'] as bool;
  List<int> get choices => (_row['choices'] as List).cast<int>();

  String title(String languageCode) => _text('title', languageCode);
  String description(String languageCode) => _text('description', languageCode);
  String groupTitle(String languageCode) => _text('groupTitle', languageCode);

  /// Matches the key and the texts of both languages.
  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    return needle.isEmpty ||
        [
          key,
          for (final field in const ['title', 'description', 'groupTitle'])
            ...(_row[field] as Map).values.cast<String>(),
        ].any((text) => text.toLowerCase().contains(needle));
  }

  String _text(String field, String languageCode) =>
      (_row[field] as Map)[languageCode == 'zh' ? 'zh' : 'en'] as String;
}

class RuntimeTunablesService {
  static const channel = MethodChannel('cn.com.omnimind.bot/RuntimeTunables');

  static Future<List<RuntimeTunable>> load() async =>
      _rows(await channel.invokeListMethod<Map>('getTunables'));

  /// Returns the stored row; its value differs from [value] when it was clamped.
  static Future<RuntimeTunable> set(String key, Object value) async {
    final row = await channel.invokeMapMethod<dynamic, dynamic>('setTunable', {
      'key': key,
      'value': value,
    });
    return RuntimeTunable.fromMap(row!);
  }

  /// Resets one key, or every key when [key] is null.
  static Future<List<RuntimeTunable>> reset([String? key]) async => _rows(
    await channel.invokeListMethod<Map>('resetTunables', {'key': ?key}),
  );

  static List<RuntimeTunable> _rows(List<Map>? rows) => [
    for (final row in rows!) RuntimeTunable.fromMap(row),
  ];
}
