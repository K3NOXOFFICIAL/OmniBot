import 'package:flutter/material.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:ui/widgets/omnibot_rich_blocks.dart';

const _names = 'br|kbd|mark|sub|sup|strong|em|del|[uibs]';
const _attribute =
    r'''\s+[\w:-]+\s*=\s*(?:"[^"]*"|'[^']*'|[^\s"'<>=`]+)''';
const _tagSource =
    '<(?<end>/?)(?<name>$_names)(?:$_attribute)*\\s*(?<empty>/?)>';
const _skipped = r'\\[\s\S]|(?<code>`+)(?!`)[\s\S]*?[^`]\k<code>(?!`)';

final _tag = RegExp(_tagSource, caseSensitive: false);
final _tokens = RegExp('$_skipped|$_tagSource', caseSensitive: false);
final _streamTokens = RegExp(
  '$_skipped|(?<openCode>`+[\\s\\S]*\$)|$_tagSource',
  caseSensitive: false,
);

/// Elements that Markdown already styles keep their Markdown name; the others
/// get a name of their own, because `sup` also marks a footnote.
const _elementNames = <String, String>{
  'b': 'strong',
  'strong': 'strong',
  'i': 'em',
  'em': 'em',
  's': 'del',
  'del': 'del',
  'u': 'omnibot-u',
  'mark': 'omnibot-mark',
  'kbd': 'omnibot-kbd',
  'sub': 'omnibot-sub',
  'sup': 'omnibot-sup',
};

/// The elements that need a builder next to the Markdown ones.
const omnibotInlineHtmlTags = <String>[
  'omnibot-u',
  'omnibot-mark',
  'omnibot-kbd',
  'omnibot-sub',
  'omnibot-sup',
];

/// Turns a small, harmless set of paired tags into styled elements. Every
/// other tag, and a tag without its partner, stays text.
class OmnibotInlineHtmlSyntax extends md.InlineSyntax {
  OmnibotInlineHtmlSyntax() : super(_tagSource, caseSensitive: false);

  /// Untrusted text can nest tags without end; deeper ones stay text.
  static const _maxDepth = 8;
  static int _depth = 0;

  final _pairs = Expando<Map<int, RegExpMatch>>();

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    final start = startMatchPos ?? parser.pos;
    final open = _tag.matchAsPrefix(parser.source, start) as RegExpMatch?;
    if (open == null) return false;
    if (_isBreak(open)) {
      parser.writeText();
      parser.addNode(md.Element.empty('br'));
      parser.consume(open.end - start);
      return true;
    }
    final close = (_pairs[parser] ??= _pairTags(parser.source))[start];
    if (close == null || _depth >= _maxDepth) return false;
    _depth++;
    final List<md.Node> children;
    try {
      children = parser.document.parseInline(
        parser.source.substring(open.end, close.start),
      );
    } finally {
      _depth--;
    }
    parser.writeText();
    parser.addNode(md.Element(_elementNames[_name(open)]!, children));
    parser.consume(close.end - start);
    return true;
  }

  @override
  bool onMatch(md.InlineParser parser, Match match) => false;
}

String _name(RegExpMatch tag) => tag.namedGroup('name')!.toLowerCase();

bool _isBreak(RegExpMatch tag) =>
    _name(tag) == 'br' && tag.namedGroup('end')!.isEmpty;

/// The closing tag for the start of every opening tag that has one.
Map<int, RegExpMatch> _pairTags(String source) {
  final pairs = <int, RegExpMatch>{};
  _openTags(_tokens.allMatches(source), pairs);
  return pairs;
}

/// The tags that are still open after [tokens].
List<RegExpMatch> _openTags(
  Iterable<RegExpMatch> tokens, [
  Map<int, RegExpMatch>? pairs,
]) {
  final open = <RegExpMatch>[];
  for (final token in tokens) {
    if (token.namedGroup('name') == null || _name(token) == 'br') continue;
    if (token.namedGroup('empty')!.isNotEmpty) continue;
    if (token.namedGroup('end')!.isEmpty) {
      open.add(token);
      continue;
    }
    final index = open.lastIndexWhere((tag) => _name(tag) == _name(token));
    if (index < 0) continue;
    pairs?[open[index].start] = token;
    open.removeRange(index, open.length);
  }
  return open;
}

final _escapable = RegExp(
  r'\[\[omnibot-trailing-inline\]\]|[!-/:-@\[-`{-~]',
);

/// Shows block HTML as text. The Markdown renderer drops the bare text node
/// that the default syntax produces.
class OmnibotHtmlBlockSyntax extends md.HtmlBlockSyntax {
  const OmnibotHtmlBlockSyntax();

  @override
  md.Node parse(md.BlockParser parser) {
    final start = pattern.firstMatch(parser.current.content)!;
    // Scripts, comments and the like are not prose: keep them to the letter.
    final literal = [
      for (var condition = 1; condition <= 5; condition++)
        start.namedGroup('condition_$condition'),
    ].any((group) => group != null);
    final text = parseChildLines(parser)
        .map((line) => line.content)
        .join('  \n')
        .trimRight();
    return md.Element('p', [
      md.UnparsedContent(
        literal
            ? text.replaceAllMapped(
                _escapable,
                (match) => match[0]!.length > 1 ? match[0]! : '\\${match[0]}',
              )
            : text,
      ),
    ]);
  }
}

final _quotePrefix = RegExp(r'^ {0,3}(?:> ?)+');
final _heading = RegExp(r'^ {0,3}#{1,6}\s');
final _blockMarker = RegExp(r'^\s*(?:[-*+]\s|\d+[.)]\s|#{1,6}\s|\|)');
final _indented = RegExp(r'^(?: {4}|\t)');
final _literalHtml = RegExp(
  r'<(?:!--|!\[CDATA|\?|(?:script|style|pre|textarea)\b)',
  caseSensitive: false,
);
final _partialTag = RegExp(
  '<(?:/?(?:b|br|k|kb|kbd|m|ma|mar|mark|s|su|sub|sup|st|str|stro|stron|strong'
  '|e|em|d|de|del|u|i)?'
  '|/(?:$_names)\\s+'
  '|(?:$_names)(?:$_attribute)*\\s*/'
  '|(?:$_names)(?:$_attribute)*\\s+(?:[\\w:-]+'
  '(?:\\s*=\\s*(?:"[^"]*|\'[^\']*|[^\\s"\'<>=`]*)?)?)?)\$',
  caseSensitive: false,
);

/// Completes the tags at the growing end of a stream: a half-written tag is
/// held back and an open one is closed, so its content is styled at once.
/// Only the last block can still receive its closing tag.
String omnibotCompleteStreamingHtml(String source) {
  if (!source.contains('<')) return source;
  final lines = source.split('\n');
  if (lines.last.isEmpty) lines.removeLast();
  for (var index = 0; index < lines.length;) {
    final fenceEnd = omnibotFenceEnd(lines, index);
    if (fenceEnd == lines.length) return source;
    index = fenceEnd ?? index + 1;
  }

  String bare(int index) => lines[index].replaceFirst(_quotePrefix, '');
  var first = lines.length - 1;
  if (first < 0 || bare(first).trim().isEmpty) return source;
  while (first > 0 &&
      !_blockMarker.hasMatch(bare(first)) &&
      bare(first - 1).trim().isNotEmpty &&
      !_heading.hasMatch(bare(first - 1))) {
    first--;
  }
  if (_indented.hasMatch(bare(first)) && !_blockMarker.hasMatch(bare(first))) {
    return source;
  }

  var block = lines.sublist(first).join('\n');
  var head = lines.take(first).map((line) => '$line\n').join();
  if (bare(first).trimLeft().startsWith('|')) {
    final cell = block.lastIndexOf('|') + 1;
    head += block.substring(0, cell);
    block = block.substring(cell);
  }
  if (_literalHtml.hasMatch(block)) return source;

  final tokens = _streamTokens.allMatches(block).toList();
  final inCode =
      tokens.isNotEmpty && tokens.last.namedGroup('openCode') != null;
  if (!inCode) {
    // Text inside a complete tag is no partial tag.
    final tail = tokens.isEmpty ? 0 : tokens.last.end;
    block =
        block.substring(0, tail) +
        block.substring(tail).replaceFirst(_partialTag, '');
  }
  final open = _openTags(tokens);
  // A tag without content yet would only flash an empty box.
  while (open.isNotEmpty && block.substring(open.last.end).trim().isEmpty) {
    block = block.substring(0, open.removeLast().start);
  }
  final closing = open.reversed.map((tag) => '</${_name(tag)}>').join();
  return '$head$block$closing';
}

/// The text style of a styled HTML element. The highlight follows the text
/// colour, which already adapts to the theme and the wallpaper.
TextStyle omnibotInlineHtmlStyle(String tag, TextStyle style) {
  final size = style.fontSize ?? 14;
  return switch (tag) {
    'omnibot-u' => style.copyWith(decoration: TextDecoration.underline),
    'omnibot-mark' => style.copyWith(
      backgroundColor: (style.color?.computeLuminance() ?? 0) > 0.4
          ? const Color(0x66C99700)
          : const Color(0x99FFD84D),
    ),
    'omnibot-kbd' => style.copyWith(
      fontFamily: 'monospace',
      fontSize: size * 0.86,
      height: 1.2,
    ),
    'omnibot-sub' ||
    'omnibot-sup' => style.copyWith(fontSize: size * 0.72, height: 1),
    _ => style,
  };
}

/// Puts [content] into the key cap or the raised or lowered position of [tag].
InlineSpan omnibotInlineHtmlSpan(
  String tag,
  TextStyle style,
  TextSpan content,
) {
  // The paragraph scales its inline children itself.
  final text = Text.rich(content, textScaler: TextScaler.noScaling);
  final size = style.fontSize ?? 14;
  final color = style.color ?? const Color(0xFF808080);
  return switch (tag) {
    'omnibot-kbd' => WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 1),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: text,
        ),
      ),
    ),
    'omnibot-sub' || 'omnibot-sup' => WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: Transform.translate(
        offset: Offset(0, size * (tag == 'omnibot-sup' ? -0.36 : 0.16)),
        child: text,
      ),
    ),
    _ => content,
  };
}
