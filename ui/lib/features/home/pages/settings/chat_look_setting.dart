import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/theme/chat_look.dart';
import 'package:ui/theme/chat_look_controller.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/omni_segmented_slider.dart';
import 'package:ui/widgets/omni_slider.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Interface text scale, message density and chat details.
class ChatLookSetting extends ConsumerWidget {
  const ChatLookSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = ref.watch(chatLookProvider);
    final controller = ref.read(chatLookProvider.notifier);
    final l10n = context.l10n;
    String percent(double value) => '${(value * 100).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LookSlider(
          sliderKey: const ValueKey('look-ui-scale'),
          icon: LucideIcons.aLargeSmall,
          title: l10n.lookTextScaleTitle,
          subtitle: l10n.lookTextScaleSubtitle,
          value: look.uiScale,
          min: ChatLook.minUiScale,
          max: ChatLook.maxUiScale,
          divisions: 12,
          format: percent,
          onCommitted: (value) =>
              controller.update(look.copyWith(uiScale: value)),
        ),
        OmniSettingsTile(
          icon: LucideIcons.rows3,
          title: l10n.lookSpacingTitle,
          subtitle: l10n.lookSpacingSubtitle,
          translateText: false,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: OmniSegmentedSlider<bool>(
            keyPrefix: 'look-compact',
            value: look.compact,
            options: [
              OmniSegmentedOption(
                value: false,
                label: l10n.lookSpacingComfortable,
              ),
              OmniSegmentedOption(value: true, label: l10n.lookSpacingCompact),
            ],
            onChanged: (value) =>
                controller.update(look.copyWith(compact: value)),
          ),
        ),
        _LookSlider(
          sliderKey: const ValueKey('look-bubble-radius'),
          icon: LucideIcons.messageSquare,
          title: l10n.lookBubbleRadiusTitle,
          subtitle: l10n.lookBubbleRadiusSubtitle,
          value: look.bubbleRadius,
          min: ChatLook.minBubbleRadius,
          max: ChatLook.maxBubbleRadius,
          divisions: 12,
          format: (value) => '${value.round()}',
          onCommitted: (value) =>
              controller.update(look.copyWith(bubbleRadius: value)),
        ),
        _LookSlider(
          sliderKey: const ValueKey('look-code-scale'),
          icon: LucideIcons.code,
          title: l10n.lookCodeSizeTitle,
          subtitle: l10n.lookCodeSizeSubtitle,
          value: look.codeScale,
          min: ChatLook.minCodeScale,
          max: ChatLook.maxCodeScale,
          divisions: 14,
          format: percent,
          onCommitted: (value) =>
              controller.update(look.copyWith(codeScale: value)),
        ),
        OmniSettingsTile(
          icon: LucideIcons.databaseZap,
          title: l10n.lookShowTokensTitle,
          subtitle: l10n.lookShowTokensSubtitle,
          translateText: false,
          onTap: () =>
              controller.update(look.copyWith(showTokens: !look.showTokens)),
          trailing: OmniSettingsSwitch(
            key: const ValueKey('look-show-tokens'),
            value: look.showTokens,
            onToggle: (value) =>
                controller.update(look.copyWith(showTokens: value)),
          ),
        ),
        OmniSettingsTile(
          icon: LucideIcons.timer,
          title: l10n.lookShowTimesTitle,
          subtitle: l10n.lookShowTimesSubtitle,
          translateText: false,
          onTap: () =>
              controller.update(look.copyWith(showTimes: !look.showTimes)),
          trailing: OmniSettingsSwitch(
            key: const ValueKey('look-show-times'),
            value: look.showTimes,
            onToggle: (value) =>
                controller.update(look.copyWith(showTimes: value)),
          ),
        ),
        OmniSettingsTile(
          tileKey: const ValueKey('look-reset'),
          icon: LucideIcons.rotateCcw,
          title: l10n.lookResetTitle,
          translateText: false,
          showChevron: false,
          iconColor: look.isDefault ? context.omniPalette.textTertiary : null,
          onTap: look.isDefault ? null : controller.reset,
        ),
      ],
    );
  }
}

/// Follows the finger locally and applies the value on release: a live text
/// scale would move the slider under the finger and lay the app out per frame.
class _LookSlider extends StatefulWidget {
  const _LookSlider({
    required this.sliderKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.format,
    required this.onCommitted,
  });

  final Key sliderKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String Function(double value) format;
  final ValueChanged<double> onCommitted;

  @override
  State<_LookSlider> createState() => _LookSliderState();
}

class _LookSliderState extends State<_LookSlider> {
  late double _value = widget.value;

  @override
  void didUpdateWidget(_LookSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _value = widget.value;
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      OmniSettingsTile(
        icon: widget.icon,
        title: widget.title,
        subtitle: widget.subtitle,
        trailingText: widget.format(_value),
        showChevron: false,
        translateText: false,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
        child: OmniSlider(
          key: widget.sliderKey,
          value: _value,
          min: widget.min,
          max: widget.max,
          divisions: widget.divisions,
          label: widget.format(_value),
          semanticLabel: widget.title,
          semanticFormatterCallback: widget.format,
          onChanged: (value) => setState(() => _value = value),
          onChangeEnd: widget.onCommitted,
        ),
      ),
    ],
  );
}
