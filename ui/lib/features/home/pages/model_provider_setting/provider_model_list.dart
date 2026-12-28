import 'package:flutter/material.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/settings_ui.dart';

import 'provider_setting_models.dart';

/// Above this many models, groups start collapsed.
const int kProviderModelGroupsOpenLimit = 200;

/// Where the user's choice for a group is kept. Each search has its own
/// choices, so groups closed before a search do not hide its hits.
String providerModelGroupChoiceKey({
  required String? profileId,
  required String groupName,
  required String searchQuery,
}) {
  final id = profileId?.trim() ?? '';
  final key = '${id.isEmpty ? 'default' : id}::$groupName';
  return searchQuery.isEmpty ? key : '$key::$searchQuery';
}

/// Whether a group is open: the user's choice, or else open while a search is
/// active and in lists of at most [kProviderModelGroupsOpenLimit] models.
bool isProviderModelGroupExpanded(
  Map<String, bool> userChoices, {
  required String? profileId,
  required String groupName,
  required String searchQuery,
  required int modelCount,
}) =>
    userChoices[providerModelGroupChoiceKey(
      profileId: profileId,
      groupName: groupName,
      searchQuery: searchQuery,
    )] ??
    (searchQuery.isNotEmpty || modelCount <= kProviderModelGroupsOpenLimit);

/// One row of the flat model list: a group header or, when [item] is set, a
/// model. Each entry paints its own part of the card around its group.
class ProviderModelListEntry {
  const ProviderModelListEntry({
    required this.groupName,
    required this.groupSize,
    required this.groupExpanded,
    required this.isFirstInCard,
    required this.isLastInCard,
    required this.showDivider,
    required this.gapBefore,
    required this.cardPadding,
    this.item,
  });

  final String groupName;
  final int groupSize;
  final bool groupExpanded;
  final bool isFirstInCard;
  final bool isLastInCard;
  final bool showDivider;

  /// Space between this card and the one above it.
  final double gapBefore;

  /// Space inside the card above its first and below its last row.
  final double cardPadding;
  final ProviderModelItem? item;

  String get key => item == null
      ? 'provider-model-entry-group:$groupName'
      : 'provider-model-entry-model:${item!.id}';
}

/// Flattens [groups] into list rows. A single group has no header and is always
/// open; [expanded] holds the state of each group otherwise.
List<ProviderModelListEntry> buildProviderModelListEntries(
  List<MapEntry<String, List<ProviderModelItem>>> groups,
  List<bool> expanded,
) {
  final hasHeaders = groups.length > 1;
  final cardPadding = hasHeaders ? 10.0 : 8.0;
  final entries = <ProviderModelListEntry>[];
  for (var g = 0; g < groups.length; g++) {
    final MapEntry(key: groupName, value: items) = groups[g];
    final open = !hasHeaders || expanded[g];
    if (hasHeaders) {
      entries.add(
        ProviderModelListEntry(
          groupName: groupName,
          groupSize: items.length,
          groupExpanded: open,
          isFirstInCard: true,
          isLastInCard: !open || items.isEmpty,
          showDivider: false,
          gapBefore: g == 0 ? 0 : 12,
          cardPadding: cardPadding,
        ),
      );
    }
    if (!open) continue;
    for (var i = 0; i < items.length; i++) {
      entries.add(
        ProviderModelListEntry(
          groupName: groupName,
          groupSize: items.length,
          groupExpanded: true,
          isFirstInCard: !hasHeaders && i == 0,
          isLastInCard: i == items.length - 1,
          showDivider: i > 0,
          gapBefore: 0,
          cardPadding: cardPadding,
          item: items[i],
        ),
      );
    }
  }
  return entries;
}

class ProviderModelListEntryTile extends StatelessWidget {
  const ProviderModelListEntryTile({
    super.key,
    required this.entry,
    required this.child,
  });

  static const double _headerToRowsGap = 2;

  final ProviderModelListEntry entry;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.omniPalette;
    return Padding(
      padding: EdgeInsets.only(top: entry.gapBefore),
      child: CustomPaint(
        painter: _CardSegmentPainter(
          color: palette.surfacePrimary,
          shape: omniSettingsSurfaceShape(context),
          isFirst: entry.isFirstInCard,
          isLast: entry.isLastInCard,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            entry.isFirstInCard ? entry.cardPadding : 0,
            12,
            entry.isLastInCard
                ? entry.cardPadding
                : entry.item == null
                ? _headerToRowsGap
                : 0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (entry.showDivider)
                Divider(
                  height: 1,
                  thickness: 0.6,
                  color: palette.borderSubtle.withValues(alpha: 0.7),
                ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Paints the slice of a card that belongs to one row. The card is drawn past
/// the open edges and clipped, so only real ends show corners and a border.
class _CardSegmentPainter extends CustomPainter {
  const _CardSegmentPainter({
    required this.color,
    required this.shape,
    required this.isFirst,
    required this.isLast,
  });

  static const double _overdraw = 48;

  final Color color;
  final ShapeBorder shape;
  final bool isFirst;
  final bool isLast;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final card = Rect.fromLTRB(
      0,
      isFirst ? 0 : -_overdraw,
      size.width,
      size.height + (isLast ? 0 : _overdraw),
    );
    canvas.save();
    // Without anti-aliasing, so neighbouring rows meet without a seam.
    canvas.clipRect(bounds, doAntiAlias: false);
    canvas.drawPath(shape.getOuterPath(card), Paint()..color = color);
    shape.paint(canvas, card);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CardSegmentPainter oldDelegate) =>
      color != oldDelegate.color ||
      shape != oldDelegate.shape ||
      isFirst != oldDelegate.isFirst ||
      isLast != oldDelegate.isLast;
}
