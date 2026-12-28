import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:ui/l10n/legacy_text_localizer.dart';
import 'package:ui/theme/chat_look.dart';
import 'package:ui/widgets/chat_drawer_gesture_guard.dart';

/// A top-level block that renders as its own widget next to the Markdown
/// prose. Parsing never looks past the text it was given, so an unfinished
/// block at the end of a stream already has its final layout.
sealed class OmnibotRichBlock {
  const OmnibotRichBlock({required this.nextLine, this.remainder = ''});

  /// First line after the block.
  final int nextLine;

  /// Text that follows the block on its own last line.
  final String remainder;
}

class OmnibotAlertBlock extends OmnibotRichBlock {
  const OmnibotAlertBlock({
    required this.kind,
    required this.body,
    required super.nextLine,
  });

  final OmnibotAlertKind kind;
  final String body;
}

class OmnibotDetailsBlock extends OmnibotRichBlock {
  const OmnibotDetailsBlock({
    required this.summary,
    required this.body,
    required this.initiallyOpen,
    required super.nextLine,
    super.remainder,
  });

  final String summary;
  final String body;
  final bool initiallyOpen;
}

class OmnibotFenceBlock extends OmnibotRichBlock {
  const OmnibotFenceBlock({
    required this.language,
    required this.code,
    required this.closed,
    required super.nextLine,
  });

  final String language;
  final String code;

  /// False while the end fence is still missing.
  final bool closed;
}

final _fenceStart = RegExp(r'^(`{3,}|~{3,})[ \t]*([^\s`]*)');
final _anyFenceStart = RegExp(r'^\s*(`{3,}|~{3,})');
final _alertStart = RegExp(
  r'^ {0,3}>[ \t]?\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION)\][ \t]*$',
  caseSensitive: false,
);
final _quoteMarker = RegExp(r'^ {0,3}> ?');
final _blockStart = RegExp(r'^ {0,3}(?:[#`~<|*+-]|\d+[.)])');
final _detailsStart = RegExp(r'^<details(?=[\s>]|$)', caseSensitive: false);
final _detailsTag = RegExp(r'<(/?)details(?:\s[^>]*)?>', caseSensitive: false);
final _summary = RegExp(
  r'^\s*<summary(?:\s[^>]*)?>([\s\S]*?)(</summary\s*>|$)',
  caseSensitive: false,
);
final _partialSummary = RegExp(
  r'^\s*<(?:s(?:u(?:m(?:m(?:a(?:r(?:y(?:\s[^>]*)?)?)?)?)?)?)?)?$',
  caseSensitive: false,
);
final _partialTag = RegExp(r'</?[A-Za-z]*$');
final _openAttribute = RegExp(r'\sopen(?=[\s=>]|$)', caseSensitive: false);

/// The line after the fence that opens at [index], or null without a fence.
/// An indented fence can belong to a list item, so only the caller decides
/// whether it may leave the Markdown document.
int? omnibotFenceEnd(List<String> lines, int index) {
  final marker = _anyFenceStart.firstMatch(lines[index])?.group(1);
  if (marker == null) return null;
  for (var i = index + 1; i < lines.length; i++) {
    if (_closesFence(lines[i], marker)) return i + 1;
  }
  return lines.length;
}

bool _closesFence(String line, String marker) {
  final text = line.trim();
  return text.length >= marker.length && text.replaceAll(marker[0], '').isEmpty;
}

/// Marks a fence inside a list or quote that has its end fence, which the
/// Markdown tree does not record.
class OmnibotFenceSyntax extends md.FencedCodeBlockSyntax {
  const OmnibotFenceSyntax();

  static const closedAttribute = 'omnibot-closed';

  @override
  md.Node parse(md.BlockParser parser) {
    final opening = parser.current;
    final marker = _anyFenceStart.firstMatch(opening.content)?.group(1);
    final node = super.parse(parser);
    parser.retreat();
    final last = parser.current;
    parser.advance();
    if (node is md.Element &&
        marker != null &&
        !identical(last, opening) &&
        _closesFence(last.content, marker)) {
      node.attributes[closedAttribute] = 'true';
    }
    return node;
  }
}

OmnibotRichBlock? parseOmnibotRichBlock(List<String> lines, int index) =>
    _parseFence(lines, index) ??
    _parseAlert(lines, index) ??
    _parseDetails(lines, index);

OmnibotFenceBlock? _parseFence(List<String> lines, int index) {
  final match = _fenceStart.firstMatch(lines[index]);
  // A backtick after the marker makes the line inline code.
  if (match == null || lines[index].contains('`', match.end)) return null;
  final end = omnibotFenceEnd(lines, index)!;
  final closed = end > index + 1 && _closesFence(lines[end - 1], match[1]!);
  return OmnibotFenceBlock(
    language: match[2]!,
    code: lines.sublist(index + 1, closed ? end - 1 : end).join('\n'),
    closed: closed,
    nextLine: end,
  );
}

OmnibotAlertBlock? _parseAlert(List<String> lines, int index) {
  final match = _alertStart.firstMatch(lines[index]);
  if (match == null) return null;
  final body = <String>[];
  var next = index + 1;
  for (; next < lines.length; next++) {
    final line = lines[next];
    if (_quoteMarker.hasMatch(line)) {
      body.add(line.replaceFirst(_quoteMarker, ''));
      continue;
    }
    // A paragraph may continue without its quote marker.
    final continues =
        body.isNotEmpty &&
        body.last.trim().isNotEmpty &&
        line.trim().isNotEmpty &&
        !_blockStart.hasMatch(line);
    if (!continues) break;
    body.add(line);
  }
  return OmnibotAlertBlock(
    kind: OmnibotAlertKind.values.byName(match[1]!.toLowerCase()),
    body: body.join('\n'),
    nextLine: next,
  );
}

OmnibotDetailsBlock? _parseDetails(List<String> lines, int index) {
  if (!_detailsStart.hasMatch(lines[index])) return null;
  // The tag may span lines, but without its end this is ordinary text.
  var tagEnd = index;
  while (!lines[tagEnd].contains('>')) {
    tagEnd++;
    if (tagEnd == lines.length || lines[tagEnd].trim().isEmpty) return null;
  }
  final inner = StringBuffer();
  var depth = 0;
  var openTag = '';
  var next = index;
  var remainder = '';
  scan:
  while (next < lines.length) {
    final fenceEnd = depth > 0 ? omnibotFenceEnd(lines, next) : null;
    if (fenceEnd != null) {
      inner.writeAll(lines.sublist(next, fenceEnd), '\n');
      inner.write('\n');
      next = fenceEnd;
      continue;
    }
    final opening = next == index;
    final line = opening
        ? lines.sublist(index, tagEnd + 1).join(' ')
        : lines[next];
    next = opening ? tagEnd + 1 : next + 1;
    var from = 0;
    for (final tag in _detailsTag.allMatches(line)) {
      final closes = tag[1]!.isNotEmpty;
      if (!closes && depth++ == 0) {
        openTag = tag[0]!;
        from = tag.end;
      } else if (closes && --depth == 0) {
        inner.write(line.substring(from, tag.start));
        remainder = line.substring(tag.end);
        break scan;
      }
    }
    if (depth > 0) inner.writeln(line.substring(from));
  }

  var body = inner.toString();
  var summary = '';
  final match = _summary.firstMatch(body);
  if (match != null) {
    summary = match[1]!;
    // Only an open summary can end in half a tag.
    if (match[2]!.isEmpty) {
      summary = summary.trimRight().replaceFirst(_partialTag, '');
    }
    body = body.substring(match.end);
  } else if (_partialSummary.hasMatch(body.trimRight())) {
    body = '';
  }
  return OmnibotDetailsBlock(
    summary: summary.trim(),
    body: body.trim(),
    initiallyOpen: _openAttribute.hasMatch(openTag),
    nextLine: next,
    remainder: remainder,
  );
}

final _partialBlockStart = RegExp(
  r'^(?:`{1,2}|~{1,2}|<(?:d(?:e(?:t(?:a(?:i(?:l(?:s(?:\s[^>]*)?)?)?)?)?)?)?)?'
  r'| {0,3}>[ \t]?(?:\[(?:![A-Za-z]*)?)?)$',
);

/// Hides a last line that can still become the opening of a rich block, so a
/// stream does not flash its raw marker first.
String omnibotHoldPartialBlockStart(String source) {
  final start = source.lastIndexOf('\n') + 1;
  return _partialBlockStart.hasMatch(source.substring(start))
      ? source.substring(0, start)
      : source;
}

enum OmnibotAlertKind {
  note(LucideIcons.info, Color(0xFF1F6FEB), Color(0xFF79B8FF)),
  tip(LucideIcons.lightbulb, Color(0xFF1A7F37), Color(0xFF6FD98A)),
  important(
    LucideIcons.messageSquareWarning,
    Color(0xFF7A45D6),
    Color(0xFFC7A6FF),
  ),
  warning(LucideIcons.triangleAlert, Color(0xFF8F5B00), Color(0xFFF0B94A)),
  caution(LucideIcons.octagonAlert, Color(0xFFC62833), Color(0xFFFF938A));

  const OmnibotAlertKind(this.icon, this._onLight, this._onDark);

  final IconData icon;
  final Color _onLight;
  final Color _onDark;

  /// Chat text already adapts to the theme and the wallpaper, so the accent
  /// follows the text instead of the theme.
  Color accentFor(Color text) =>
      text.computeLuminance() > 0.4 ? _onDark : _onLight;

  String get label => LegacyTextLocalizer.isEnglish
      ? switch (this) {
          note => 'Note',
          tip => 'Tip',
          important => 'Important',
          warning => 'Warning',
          caution => 'Caution',
        }
      : switch (this) {
          note => '注意',
          tip => '提示',
          important => '重要',
          warning => '警告',
          caution => '小心',
        };
}

const _blockMargin = EdgeInsets.symmetric(vertical: 6);
const _blockRadius = BorderRadius.all(Radius.circular(14));

class OmnibotAlertCard extends StatelessWidget {
  const OmnibotAlertCard({
    super.key,
    required this.kind,
    required this.baseStyle,
    this.child,
  });

  final OmnibotAlertKind kind;
  final TextStyle baseStyle;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final text = baseStyle.color ?? Theme.of(context).colorScheme.onSurface;
    final accent = kind.accentFor(text);
    return Container(
      width: double.infinity,
      margin: _blockMargin,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: _blockRadius,
        border: Border.all(color: accent.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(kind.icon, size: 17, color: accent),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  kind.label,
                  style: baseStyle.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (child != null) ...[const SizedBox(height: 6), child!],
        ],
      ),
    );
  }
}

class OmnibotDetailsSection extends StatefulWidget {
  const OmnibotDetailsSection({
    super.key,
    required this.summary,
    required this.baseStyle,
    required this.child,
    this.initiallyOpen = false,
  });

  /// Null while the title has not arrived, or when the author left it out.
  final InlineSpan? summary;
  final TextStyle baseStyle;
  final Widget child;
  final bool initiallyOpen;

  @override
  State<OmnibotDetailsSection> createState() => _OmnibotDetailsSectionState();
}

class _OmnibotDetailsSectionState extends State<OmnibotDetailsSection>
    with SingleTickerProviderStateMixin {
  late bool _open = widget.initiallyOpen;
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: _open ? 1 : 0,
  );
  late final _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _open = !_open);
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = _open ? 1 : 0;
    } else {
      _open ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text =
        widget.baseStyle.color ?? Theme.of(context).colorScheme.onSurface;
    return Container(
      width: double.infinity,
      margin: _blockMargin,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: text.withValues(alpha: 0.05),
        borderRadius: _blockRadius,
        border: Border.all(color: text.withValues(alpha: 0.14)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              button: true,
              expanded: _open,
              child: InkWell(
                onTap: _toggle,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      RotationTransition(
                        turns: _curve.drive(Tween(begin: 0, end: 0.25)),
                        child: Icon(
                          LucideIcons.chevronRight,
                          size: 18,
                          color: text.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text.rich(
                          widget.summary ??
                              TextSpan(
                                text: LegacyTextLocalizer.isEnglish
                                    ? 'Details'
                                    : '详情',
                              ),
                          style: widget.baseStyle.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: _controller,
              builder: (context, child) => _controller.isDismissed
                  ? const SizedBox(width: double.infinity)
                  : SizeTransition(
                      sizeFactor: _curve,
                      alignment: Alignment.topCenter,
                      child: FadeTransition(opacity: _curve, child: child),
                    ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: SizedBox(width: double.infinity, child: widget.child),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OmnibotCodeBlock extends StatelessWidget {
  const OmnibotCodeBlock({
    super.key,
    required this.code,
    required this.language,
    required this.style,
    required this.onCopy,
    this.decoration,
  });

  final String code;
  final String language;
  final TextStyle style;
  final Future<void> Function(String code) onCopy;

  /// Null when the Markdown builder already paints the block background.
  final Decoration? decoration;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    final copy = code.trim().isEmpty ? null : () => onCopy(code);
    final codeStyle = style.copyWith(
      fontFamily: 'monospace',
      backgroundColor: Colors.transparent,
      color: color,
      fontSize:
          (style.fontSize ?? 14) * 0.92 * ChatLookScope.of(context).codeScale,
      height: 1.45,
    );
    final block = Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: _blockRadius,
        onTap: copy,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The controls stay out of a text selection.
            SelectionContainer.disabled(
              child: Padding(
                padding: const EdgeInsets.only(left: 14, right: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        language,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color.withValues(alpha: 0.8),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: copy,
                      tooltip: LegacyTextLocalizer.isEnglish
                          ? 'Copy code'
                          : '复制代码',
                      icon: const Icon(LucideIcons.copy, size: 16),
                      color: color,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: ChatDrawerGestureGuard(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Text(code, style: codeStyle, softWrap: false),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (decoration == null) return block;
    return Container(
      width: double.infinity,
      margin: _blockMargin,
      clipBehavior: Clip.antiAlias,
      decoration: decoration,
      child: block,
    );
  }
}
