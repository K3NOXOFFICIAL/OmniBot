import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/legacy_text_localizer.dart';
import 'package:ui/widgets/omni_glass.dart';
import 'package:ui/widgets/omnibot_rich_blocks.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

const _maxSvgLength = 256 * 1024;
const _maxSvgHeight = 360.0;

/// Nested `<use>` elements multiply, so a short text could fill the memory: this
/// many make at most 81 copies.
const _maxSvgUses = 12;

/// What an embed says of itself stands at its start. Looking further would let
/// a hostile text hold up the page.
const _headLength = 4096;

String _headOf(String code) =>
    code.length <= _headLength ? code : code.substring(0, _headLength);

String _text(String english, String chinese) =>
    LegacyTextLocalizer.isEnglish ? english : chinese;

/// Shows a finished svg or html fence as an embed, any other as [codeBlock].
Widget buildOmnibotFence(OmnibotCodeBlock codeBlock, {required bool closed}) {
  if (!closed || codeBlock.code.trim().isEmpty) return codeBlock;
  return switch (codeBlock.language.toLowerCase()) {
    'svg' => OmnibotSvgEmbed(codeBlock: codeBlock),
    'html' => OmnibotHtmlEmbed(codeBlock: codeBlock),
    _ => codeBlock,
  };
}

final _svgRoot = RegExp(r'<svg(?=[\s>])[^>]*>', caseSensitive: false);
final _svgViewBox = RegExp(
  r'''\sviewBox\s*=\s*["']\s*[-+.\deE]+[\s,]+[-+.\deE]+[\s,]+([-+.\deE]+)[\s,]+([-+.\deE]+)''',
);
final _svgWidth = RegExp(r'''\swidth\s*=\s*["']\s*([.\d]+)(?:px)?\s*["']''');
final _svgHeight = RegExp(r'''\sheight\s*=\s*["']\s*([.\d]+)(?:px)?\s*["']''');
final _svgUse = RegExp(r'<(?:\w+:)?use[\s/>]');

/// The renderer ignores style sheets and would paint every shape black.
final _svgStyleSheet = RegExp(r'<(?:\w+:)?style[\s>]');

/// The aspect ratio and own width of an SVG that is safe to render, or null.
/// Reading them from the text reserves the space before the picture decodes.
({double aspectRatio, double width})? _svgLayout(String code) {
  if (code.length > _maxSvgLength ||
      _svgUse.allMatches(code).length > _maxSvgUses ||
      _svgStyleSheet.hasMatch(code)) {
    return null;
  }
  final root = _svgRoot.stringMatch(_headOf(code));
  if (root == null) return null;
  double? number(RegExp pattern, [int group = 1]) =>
      double.tryParse(pattern.firstMatch(root)?.group(group) ?? '');
  final width = number(_svgWidth);
  final boxWidth = number(_svgViewBox) ?? width;
  final boxHeight = number(_svgViewBox, 2) ?? number(_svgHeight);
  if (boxWidth == null || boxHeight == null) return null;
  final aspectRatio = boxWidth / boxHeight;
  if (!aspectRatio.isFinite || aspectRatio <= 0) return null;
  return (aspectRatio: aspectRatio, width: width ?? double.infinity);
}

class OmnibotSvgEmbed extends StatefulWidget {
  const OmnibotSvgEmbed({super.key, required this.codeBlock});

  /// Shown instead of a picture that cannot be rendered.
  final OmnibotCodeBlock codeBlock;

  @override
  State<OmnibotSvgEmbed> createState() => _OmnibotSvgEmbedState();
}

class _OmnibotSvgEmbedState extends State<OmnibotSvgEmbed> {
  late var _layout = _svgLayout(widget.codeBlock.code);

  @override
  void didUpdateWidget(OmnibotSvgEmbed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.codeBlock.code != widget.codeBlock.code) {
      _layout = _svgLayout(widget.codeBlock.code);
    }
  }

  Widget _onError(BuildContext context, Object error, StackTrace stackTrace) {
    final code = widget.codeBlock.code;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || code != widget.codeBlock.code) return;
      setState(() => _layout = null);
    });
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final layout = _layout;
    if (layout == null) return widget.codeBlock;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: layout.width,
            maxHeight: _maxSvgHeight,
          ),
          child: Semantics(
            button: true,
            label: _text('Open picture', '打开图片'),
            child: GestureDetector(
              onTap: () => _showSvgSheet(context, widget.codeBlock),
              child: AspectRatio(
                aspectRatio: layout.aspectRatio,
                child: _SvgCanvas(
                  code: widget.codeBlock.code,
                  onError: _onError,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Agents draw for a white page, so the canvas is white in both themes.
class _SvgCanvas extends StatelessWidget {
  const _SvgCanvas({required this.code, this.onError});

  final String code;
  final SvgErrorWidgetBuilder? onError;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: ColoredBox(
      color: Colors.white,
      // The renderer decodes data: images and drops any other reference.
      child: SvgPicture.string(code, errorBuilder: onError),
    ),
  );
}

Future<void> _showSvgSheet(BuildContext context, OmnibotCodeBlock codeBlock) =>
    _showEmbedSheet(
      context,
      title: 'SVG',
      codeBlock: codeBlock,
      child: Builder(
        // Panning has to win over the sheet's drag to dismiss.
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            gestureSettings: const DeviceGestureSettings(
              touchSlop: kTouchSlop / 3,
            ),
          ),
          child: InteractiveViewer(
            maxScale: 8,
            child: SizedBox.expand(child: _SvgCanvas(code: codeBlock.code)),
          ),
        ),
      ),
    );

Future<void> _showEmbedSheet(
  BuildContext context, {
  required String title,
  required OmnibotCodeBlock codeBlock,
  required Widget child,
}) => showOmniGlassCardSheet<void>(
  context: context,
  builder: (context) => OmniGlassCardBody(
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 18, end: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: () => codeBlock.onCopy(codeBlock.code),
                  tooltip: _text('Copy source', '复制源代码'),
                  icon: const Icon(LucideIcons.copy, size: 18),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: child,
            ),
          ),
        ],
      ),
    ),
  ),
);

final _htmlTitle = RegExp(
  r'<title(?:\s[^>]*)?>([\s\S]*?)</title\s*>',
  caseSensitive: false,
);

String _titleOf(String html) {
  final title = (_htmlTitle.firstMatch(_headOf(html))?.group(1) ?? '')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return title.isEmpty ? _text('HTML preview', 'HTML 预览') : title;
}

class OmnibotHtmlEmbed extends StatefulWidget {
  const OmnibotHtmlEmbed({super.key, required this.codeBlock});

  final OmnibotCodeBlock codeBlock;

  @override
  State<OmnibotHtmlEmbed> createState() => _OmnibotHtmlEmbedState();
}

class _OmnibotHtmlEmbedState extends State<OmnibotHtmlEmbed> {
  bool _showsCode = false;

  @override
  Widget build(BuildContext context) {
    final codeBlock = widget.codeBlock;
    final title = _titleOf(codeBlock.code);
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    final card = Material(
      type: MaterialType.transparency,
      child: SelectionContainer.disabled(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.globe, size: 18, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontSize: codeBlock.style.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: () => _showEmbedSheet(
                      context,
                      title: title,
                      codeBlock: codeBlock,
                      child: _HtmlPreview(html: codeBlock.code),
                    ),
                    child: Text(_text('Open preview', '打开预览')),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _showsCode = !_showsCode),
                    child: Text(
                      _showsCode
                          ? _text('Hide code', '隐藏代码')
                          : _text('Show code', '显示代码'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(vertical: 6),
          decoration: codeBlock.decoration,
          child: card,
        ),
        if (_showsCode) codeBlock,
      ],
    );
  }
}

/// `form-action` and `base-uri` do not fall back to `default-src`.
const _htmlPolicy =
    "default-src 'none'; style-src 'unsafe-inline'; img-src data:; "
    "font-src data:; form-action 'none'; base-uri 'none'";

final _htmlLinkTag = RegExp('<link', caseSensitive: false);

/// Puts the policy in a head that is already open when the agent's text
/// starts. The HTML parser then ignores the agent's own doctype and head tag,
/// and a policy of the agent can only restrict the page further.
@visibleForTesting
String omnibotSandboxedHtml(String html, Brightness brightness) =>
    '<!DOCTYPE html><html><head>'
    '<meta http-equiv="Content-Security-Policy" content="$_htmlPolicy">'
    '<meta charset="utf-8">'
    '<meta name="viewport" content="width=device-width, initial-scale=1">'
    '<style>:root{color-scheme:${brightness.name}}</style>'
    // The policy blocks linked files but not the connection hints of a link.
    '${html.replaceAll(_htmlLinkTag, '<x-link')}';

/// Shows untrusted HTML without scripts, network, files or navigation.
class _HtmlPreview extends StatefulWidget {
  const _HtmlPreview({required this.html});

  final String html;

  @override
  State<_HtmlPreview> createState() => _HtmlPreviewState();
}

class _HtmlPreviewState extends State<_HtmlPreview> {
  final _controller = WebViewController();
  late final Future<void> _locked = _lockDown();
  ColorScheme? _colors;

  Future<void> _lockDown() async {
    await _controller.setJavaScriptMode(JavaScriptMode.disabled);
    await _controller.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (_) => NavigationDecision.prevent,
      ),
    );
    final platform = _controller.platform;
    if (platform is AndroidWebViewController) {
      await platform.setAllowFileAccess(false);
      await platform.setAllowContentAccess(false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final colors = Theme.of(context).colorScheme;
    if (colors == _colors) return;
    _colors = colors;
    unawaited(_load(colors));
  }

  Future<void> _load(ColorScheme colors) async {
    // The page must not load before every restriction is in place.
    await _locked;
    await _controller.setBackgroundColor(colors.surface);
    if (!mounted || colors != _colors) return;
    await _controller.loadHtmlString(
      omnibotSandboxedHtml(widget.html, colors.brightness),
    );
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: WebViewWidget(
      controller: _controller,
      gestureRecognizers: {
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
    ),
  );
}
