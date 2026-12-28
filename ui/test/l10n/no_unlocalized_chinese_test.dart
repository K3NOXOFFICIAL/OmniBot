import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/l10n/legacy_text_localizer.dart';

/// Every Chinese literal in ui/lib must be reachable in English: through the
/// legacy map, a zh/en pair or a language condition. Comments, log calls and
/// matchers for incoming text are ignored.
///
/// Files (path suffix) that may hold other Chinese literals, with the reason.
const _allowed = <String, String>{
  'l10n/': 'the translation tables themselves',
  '_previews.dart': 'developer widget previews, never shipped in a page',
  'liquid_glass_preview_frame.dart': 'developer widget preview',
  'model_vendor_catalog.dart': 'zh labels sit next to English ones; matchers',
  'authorize_page_args.dart': 'aliases that match incoming permission names',
  'background_setting_page.dart': 'keys that parse Chinese pet metadata',
  'chat_empty_greeting.dart': 'zh word list next to its English twin',
  'activity_dashboard_card.dart': 'zh month list after an English return',
  'acp_config_button.dart': 'zh label map after an English return',
  'storage_service.dart': 'programming error, never shown',
};

/// Single literals that are fine, with the reason.
const _allowedLiterals = <String, String>{
  '调用工具': 'prefix stripped from incoming tool summaries',
};

final _han = RegExp(r'[㐀-鿿]');
final _latin = RegExp('[A-Za-z]');
final _languageCondition = RegExp(
  r'english|chinese|\bzh\b|_zh|isZh|\b(isEn|en)\b|languageCode|\blocale\b',
  caseSensitive: false,
);
final _logCall = RegExp(r'^(debugPrint|print|_?log\w*|_?Log\w*|[diew])$');
const _matcherCalls = {
  'RegExp',
  '_re',
  'contains',
  'startsWith',
  'endsWith',
  'replaceAll',
  'replaceFirst',
  'indexOf',
  'split',
  'hasMatch',
  'stripLabel',
};

class _Token {
  _Token(this.text, this.line, {this.isString = false, this.nested = const []});
  final String text;
  final int line;
  final bool isString;
  final List<List<_Token>> nested;
}

/// Tokenizes Dart. Interpolations become `1` in the literal; their own tokens
/// are kept in [_Token.nested].
class _Lexer {
  _Lexer(this.src, [this.line = 1]);
  final String src;
  int line;
  int i = 0;
  static final _word = RegExp(r'[A-Za-z_$][\w$]*');
  static final _simple = RegExp(r'\$[A-Za-z_]\w*');

  bool get _atQuote => src[i] == "'" || src[i] == '"';

  List<_Token> run() {
    final out = <_Token>[];
    while (i < src.length) {
      final c = src[i];
      if (c == '\n') {
        line++;
        i++;
      } else if (c.trim().isEmpty) {
        i++;
      } else if (src.startsWith('//', i)) {
        final end = src.indexOf('\n', i);
        i = end < 0 ? src.length : end;
      } else if (src.startsWith('/*', i)) {
        final end = src.indexOf('*/', i) + 2;
        line += '\n'.allMatches(src.substring(i, end)).length;
        i = end;
      } else if (_atQuote || src.startsWith(RegExp('r[\'"]'), i)) {
        final token = _string();
        if (out.isNotEmpty && out.last.isString) {
          final first = out.removeLast();
          out.add(
            _Token(
              first.text + token.text,
              first.line,
              isString: true,
              nested: [...first.nested, ...token.nested],
            ),
          );
        } else {
          out.add(token);
        }
      } else {
        final text = src.startsWith('=>', i)
            ? '=>'
            : _word.matchAsPrefix(src, i)?.group(0) ?? c;
        out.add(_Token(text, line));
        i += text.length;
      }
    }
    return out;
  }

  _Token _string() {
    final start = line;
    final raw = src[i] == 'r';
    if (raw) i++;
    final quote = src.startsWith(src[i] * 3, i) ? src[i] * 3 : src[i];
    i += quote.length;
    final text = StringBuffer();
    final nested = <List<_Token>>[];
    while (!src.startsWith(quote, i)) {
      if (src[i] == '\n') line++;
      final simple = raw ? null : _simple.matchAsPrefix(src, i);
      if (!raw && src[i] == r'\') {
        text.write(src[i + 1] == 'n' ? '\n' : src[i + 1]);
        i += 2;
      } else if (!raw && src.startsWith(r'${', i)) {
        final from = i += 2;
        final fromLine = line;
        for (var depth = 1; depth > 0;) {
          if (_atQuote) {
            _string();
            continue;
          }
          if (src[i] == '\n') line++;
          if (src[i] == '{') depth++;
          if (src[i] == '}') depth--;
          i++;
        }
        nested.add(_Lexer(src.substring(from, i - 1), fromLine).run());
        text.write('1');
      } else if (simple != null) {
        text.write('1');
        i = simple.end;
      } else {
        text.write(src[i++]);
      }
    }
    i += quote.length;
    return _Token('$text', start, isString: true, nested: nested);
  }
}

/// The literal has an English twin, or is a log text or a matcher.
bool _isPairedOrIgnored(List<_Token> tokens, int k) {
  String at(int j) => j >= 0 && j < tokens.length ? tokens[j].text : '';
  bool english(int j) =>
      j >= 0 &&
      j < tokens.length &&
      tokens[j].isString &&
      !_han.hasMatch(tokens[j].text) &&
      _latin.hasMatch(tokens[j].text);

  var open = k - 1;
  for (var depth = 0; open >= 0; open--) {
    if (tokens[open].isString) continue;
    if (const {')', ']', '}'}.contains(at(open))) depth++;
    if (const {'(', '[', '{'}.contains(at(open)) && depth-- == 0) break;
  }
  final inCall = at(open) == '(';
  final callee = at(open) == '[' && at(open - 1) == 'const'
      ? at(open - 3)
      : at(open - 1);
  if (inCall && _logCall.hasMatch(callee)) return true;
  if (_matcherCalls.contains(callee)) return true;
  if (const {'case', '=='}.contains(at(k - 1)) || at(k + 1) == '=>') {
    return true;
  }
  if (at(k - 1) == '=' && const {'=', '!'}.contains(at(k - 2))) return true;
  // Text(zh, en), Text(en, zh), (zh: .., en: ..), titleZh: ..
  if (inCall && at(k - 1) != ':' && at(k + 1) == ',' && english(k + 2)) {
    return true;
  }
  if (inCall && at(k - 1) == ',' && english(k - 2)) return true;
  if (at(k - 1) == ':') {
    final name = at(k - 2);
    if (RegExp(r'(^zh|Zh|^chinese)').hasMatch(name)) return true;
    if (at(k + 1) == ',' && at(k + 2) == '${name}En') return true;
  }
  final before = [
    for (var j = k < 60 ? 0 : k - 60; j < k; j++)
      if (!tokens[j].isString || at(j) == 'zh' || at(j) == 'en') at(j),
  ].join(' ');
  return _languageCondition.hasMatch(before);

}

String? _problem(List<_Token> tokens, int k) {
  if (k > 1 && tokens[k - 1].text == '(' && tokens[k - 2].text == 'Text') {
    return 'shown without LegacyTextLocalizer';
  }
  final translated = LegacyTextLocalizer.localize(
    tokens[k].text,
    locale: const Locale('en'),
  );
  return _han.hasMatch(translated) ? 'no English translation' : null;
}

void _scan(List<_Token> tokens, String path, List<String> problems) {
  for (var k = 0; k < tokens.length; k++) {
    final token = tokens[k];
    if (!token.isString) continue;
    final hasHan = _han.hasMatch(token.text);
    if (hasHan && _isPairedOrIgnored(tokens, k)) continue;
    for (final nested in token.nested) {
      _scan(nested, path, problems);
    }
    if (!hasHan) continue;
    if (_allowedLiterals.containsKey(token.text)) continue;
    final problem = _problem(tokens, k);
    if (problem != null) {
      problems.add('$path:${token.line} $problem: ${token.text}');
    }
  }
}

List<String> _scanSource(String source, [String path = 'x.dart']) {
  final problems = <String>[];
  _scan(_Lexer(source).run(), path, problems);
  return problems;
}

void main() {
  test('the scan reports leaks and accepts localized text', () {
    expect(_scanSource("f() { showToast('没有翻译的新文案'); }"), hasLength(1));
    expect(_scanSource("f() { return Text('取消'); }"), hasLength(1));
    expect(_scanSource("f() { showToast('取消'); }"), isEmpty);
    expect(_scanSource("f() { _text('没有翻译的新文案', 'New'); }"), isEmpty);
    expect(_scanSource("f() { debugPrint('没有翻译的新文案'); }"), isEmpty);
  });

  test('no Chinese literal in ui/lib is left without English', () {
    final problems = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    expect(files, isNotEmpty);
    for (final file in files) {
      if (_allowed.keys.any(file.path.contains)) continue;
      problems.addAll(_scanSource(file.readAsStringSync(), file.path));
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
