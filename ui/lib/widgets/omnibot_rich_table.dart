import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/legacy_text_localizer.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/chat_drawer_gesture_guard.dart';
import 'package:ui/widgets/omni_glass.dart';

/// Markdown source of one cell, and `left`, `center` or `right` when the
/// divider row sets an alignment.
typedef OmnibotTableCell = ({String source, String? align});

typedef OmnibotTableCellBuilder = Widget Function(
  String source,
  TextStyle style,
  TextAlign textAlign,
);

const double _maxColumnWidth = 240;
const double _maxSheetColumnWidth = 360;
const double _minColumnCap = 120;
const double _maxColumnScreenShare = 0.62;
const double _minTableWidth = 120;
const double _barHeight = 32;
const double _fadeWidth = 28;
const BorderRadius _tableRadius = BorderRadius.all(Radius.circular(14));

String get _tableLabel => LegacyTextLocalizer.isEnglish ? 'Table' : '表格';

/// Writes [rows] as a Markdown table. The first row is the header.
String omnibotTableToMarkdown(List<List<OmnibotTableCell>> rows) {
  if (rows.isEmpty) return '';
  String line(Iterable<String> cells) => '| ${cells.join(' | ')} |';
  String cells(List<OmnibotTableCell> row) =>
      line(row.map((cell) => cell.source.replaceAll('|', r'\|')));
  return [
    cells(rows.first),
    line(
      rows.first.map(
        (cell) => switch (cell.align) {
          'left' => ':---',
          'center' => ':---:',
          'right' => '---:',
          _ => '---',
        },
      ),
    ),
    ...rows.skip(1).map(cells),
  ].join('\n');
}

Future<void> _copyTable(List<List<OmnibotTableCell>> rows) async {
  try {
    await Clipboard.setData(ClipboardData(text: omnibotTableToMarkdown(rows)));
    showToast(
      LegacyTextLocalizer.isEnglish ? 'Table copied' : '表格已复制',
      type: ToastType.success,
    );
  } catch (_) {
    showToast(
      LegacyTextLocalizer.isEnglish
          ? 'Copy failed, please try again'
          : '复制失败，请重试',
      type: ToastType.error,
    );
  }
}

/// A Markdown table as a rounded card with a bar that opens it in a sheet.
class OmnibotRichTable extends StatelessWidget {
  const OmnibotRichTable({
    super.key,
    required this.rows,
    required this.headStyle,
    required this.bodyStyle,
    required this.cellBuilder,
  });

  /// The first row is the header.
  final List<List<OmnibotTableCell>> rows;
  final TextStyle headStyle;
  final TextStyle bodyStyle;
  final OmnibotTableCellBuilder cellBuilder;

  @override
  Widget build(BuildContext context) {
    final color = bodyStyle.color ?? Theme.of(context).colorScheme.onSurface;
    void expand() => _showTableSheet(context, this);
    // A RichText without a registrar stays out of a text selection.
    final label = RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: MediaQuery.textScalerOf(context),
      text: TextSpan(
        text: _tableLabel,
        style: DefaultTextStyle.of(context).style.copyWith(
          color: color.withValues(alpha: 0.8),
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
    final barHeight = math.max(
      _barHeight,
      MediaQuery.textScalerOf(context).scale(12) * 1.6,
    );
    final card = Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      decoration: _cardDecoration(color),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(top: barHeight),
            child: _RichTableGrid(
              table: this,
              color: color,
              maxColumnWidth: _maxColumnWidth,
            ),
          ),
          // Positioned, so the bar is as wide as the table and not wider.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: barHeight,
            child: Tooltip(
              message: LegacyTextLocalizer.isEnglish ? 'Expand table' : '展开表格',
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: expand,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(child: label),
                        Icon(
                          LucideIcons.maximize2,
                          size: 14,
                          color: color.withValues(alpha: 0.8),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    // In a selectable reply a long press starts a text selection.
    if (SelectionContainer.maybeOf(context) != null) return card;
    return GestureDetector(onLongPress: expand, child: card);
  }
}

Color _headerTint(Color color) => color.withValues(alpha: 0.07);

BoxDecoration _cardDecoration(Color color) => BoxDecoration(
  color: color.withValues(alpha: 0.03),
  borderRadius: _tableRadius,
  border: Border.all(color: color.withValues(alpha: 0.14)),
);

Future<void> _showTableSheet(BuildContext context, OmnibotRichTable table) {
  return showOmniGlassCardSheet<void>(
    context: context,
    useRootNavigator: false,
    builder: (sheetContext) {
      // The chat colour can follow a wallpaper that is not behind the sheet.
      final color = Theme.of(sheetContext).colorScheme.onSurface;
      return OmniGlassCardBody(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _tableLabel,
                      style: TextStyle(
                        color: color,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _copyTable(table.rows),
                    tooltip: LegacyTextLocalizer.isEnglish
                        ? 'Copy table'
                        : '复制表格',
                    icon: const Icon(LucideIcons.copy, size: 18),
                    color: color,
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: SelectionArea(
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: _cardDecoration(color),
                    child: _RichTableGrid(
                      table: OmnibotRichTable(
                        rows: table.rows,
                        headStyle: table.headStyle.copyWith(color: color),
                        bodyStyle: table.bodyStyle.copyWith(color: color),
                        cellBuilder: table.cellBuilder,
                      ),
                      color: color,
                      maxColumnWidth: _maxSheetColumnWidth,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// The grid. Its state keeps the widths that streaming already reached.
class _RichTableGrid extends StatefulWidget {
  const _RichTableGrid({
    required this.table,
    required this.color,
    required this.maxColumnWidth,
  });

  final OmnibotRichTable table;
  final Color color;
  final double maxColumnWidth;

  @override
  State<_RichTableGrid> createState() => _RichTableGridState();
}

class _RichTableGridState extends State<_RichTableGrid> {
  List<double> _widths = const [];
  List<List<OmnibotTableCell>> _measuredRows = const [];
  Object? _measuredConfig;

  /// Whether [rows] is the measured table with more text at its end.
  bool _continuesMeasuredTable(List<List<OmnibotTableCell>> rows) {
    final old = _measuredRows;
    if (old.isEmpty || rows.length < old.length) return false;
    if (!listEquals(
      [for (final cell in rows.first) cell.source],
      [for (final cell in old.first) cell.source],
    )) {
      return false;
    }
    // The last row can still change, for example when `**` closes.
    for (var index = 1; index < old.length - 1; index++) {
      if (!listEquals(rows[index], old[index])) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final table = widget.table;
    final rows = table.rows;
    final cap = (MediaQuery.sizeOf(context).width * _maxColumnScreenShare)
        .clamp(_minColumnCap, widget.maxColumnWidth);
    final config = (
      cap,
      table.headStyle,
      table.bodyStyle,
      MediaQuery.textScalerOf(context),
    );
    if (config != _measuredConfig || !_continuesMeasuredTable(rows)) {
      _widths = List<double>.filled(rows.first.length, 0);
    }
    _measuredConfig = config;
    _measuredRows = rows;

    return _HorizontalTableScroll(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: _minTableWidth),
        child: Table(
          border: TableBorder(
            horizontalInside: BorderSide(
              color: widget.color.withValues(alpha: 0.12),
              width: 0.8,
            ),
          ),
          columnWidths: {
            for (var index = 0; index < rows.first.length; index++)
              index: _GrowingColumnWidth(_widths, index, cap),
          },
          children: [
            for (final (index, row) in rows.indexed)
              TableRow(
                decoration: index == 0
                    ? BoxDecoration(color: _headerTint(widget.color))
                    : null,
                children: [
                  for (final cell in row)
                    _buildCell(
                      cell,
                      index == 0 ? table.headStyle : table.bodyStyle,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCell(OmnibotTableCell cell, TextStyle style) {
    final (textAlign, alignment) = switch (cell.align) {
      'left' => (TextAlign.left, Alignment.centerLeft),
      'center' => (TextAlign.center, Alignment.center),
      'right' => (TextAlign.right, Alignment.centerRight),
      _ => (TextAlign.start, AlignmentDirectional.centerStart),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Align(
        alignment: alignment,
        child: widget.table.cellBuilder(cell.source, style, textAlign),
      ),
    );
  }
}

/// The width of the content up to [cap], never less than an earlier layout of
/// the same table gave this column.
class _GrowingColumnWidth extends IntrinsicColumnWidth {
  const _GrowingColumnWidth(this.widths, this.index, this.cap);

  final List<double> widths;
  final int index;
  final double cap;

  @override
  double minIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      math.min(super.minIntrinsicWidth(cells, containerWidth), cap);

  @override
  double maxIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      widths[index] = math.max(
        widths[index],
        math.min(super.maxIntrinsicWidth(cells, containerWidth), cap),
      );
}

/// Scrolls [child] sideways and fades each edge that hides a part of it.
class _HorizontalTableScroll extends StatefulWidget {
  const _HorizontalTableScroll({required this.child});

  final Widget child;

  @override
  State<_HorizontalTableScroll> createState() => _HorizontalTableScrollState();
}

class _HorizontalTableScrollState extends State<_HorizontalTableScroll> {
  final ScrollController _controller = ScrollController();

  /// Keeps the scroll offset when the fade comes or goes.
  final GlobalKey _scrollKey = GlobalKey();
  bool _hidesStart = false;
  bool _hidesEnd = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _update(ScrollMetrics metrics) {
    final hidesStart = metrics.extentBefore > 0.5;
    final hidesEnd = metrics.extentAfter > 0.5;
    if (hidesStart == _hidesStart && hidesEnd == _hidesEnd) return;
    setState(() {
      _hidesStart = hidesStart;
      _hidesEnd = hidesEnd;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scroll = NotificationListener<ScrollMetricsNotification>(
      key: _scrollKey,
      onNotification: (notification) {
        if (notification.depth == 0) _update(notification.metrics);
        return false;
      },
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) {
          if (notification.depth == 0) _update(notification.metrics);
          return false;
        },
        child: Scrollbar(
          controller: _controller,
          child: SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            child: widget.child,
          ),
        ),
      ),
    );
    return ChatDrawerGestureGuard(
      enabled: _hidesStart || _hidesEnd,
      child: _hidesStart || _hidesEnd
          ? ShaderMask(
              // Fades the alpha, so any wallpaper shows through.
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => _fade(bounds, context),
              child: scroll,
            )
          : scroll,
    );
  }

  Shader _fade(Rect bounds, BuildContext context) {
    const opaque = Color(0xFF000000);
    const clear = Color(0x00000000);
    final share = math.min(_fadeWidth / bounds.width, 0.5);
    return LinearGradient(
      begin: AlignmentDirectional.centerStart,
      end: AlignmentDirectional.centerEnd,
      colors: [
        _hidesStart ? clear : opaque,
        opaque,
        opaque,
        _hidesEnd ? clear : opaque,
      ],
      stops: [0, share, 1 - share, 1],
    ).createShader(bounds, textDirection: Directionality.of(context));
  }
}
