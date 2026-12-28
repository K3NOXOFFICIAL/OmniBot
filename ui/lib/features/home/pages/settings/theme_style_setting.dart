import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/theme/omni_theme_palette.dart';
import 'package:ui/theme/omni_theme_style.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/theme/theme_style_controller.dart';
import 'package:ui/widgets/settings_ui.dart';

const List<Color> kAccentSwatches = [
  Color(0xFF2C7FEB),
  Color(0xFF6750A4),
  Color(0xFFE0457B),
  Color(0xFFD93025),
  Color(0xFFE8710A),
  Color(0xFFB8860B),
  Color(0xFF1E8E3E),
  Color(0xFF00897B),
  Color(0xFF0097A7),
  Color(0xFF6B7280),
];

/// Theme presets, accent colour and reset for the appearance page.
class ThemeStyleSetting extends ConsumerWidget {
  const ThemeStyleSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(themeStyleProvider);
    final controller = ref.read(themeStyleProvider.notifier);
    final l10n = context.l10n;
    final palette = context.omniPalette;
    final brightness = Theme.of(context).brightness;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OmniSettingsTile(
          icon: LucideIcons.palette,
          title: l10n.themePresetTitle,
          subtitle: l10n.themePresetSubtitle,
          translateText: false,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final preset in OmniThemePreset.values)
                _PresetCard(
                  key: ValueKey('theme-preset-${preset.storageValue}'),
                  label: switch (preset) {
                    OmniThemePreset.original => l10n.themePresetOriginal,
                    OmniThemePreset.trueBlack => l10n.themePresetTrueBlack,
                    OmniThemePreset.pink => l10n.themePresetPink,
                    OmniThemePreset.ocean => l10n.themePresetOcean,
                    OmniThemePreset.forest => l10n.themePresetForest,
                    OmniThemePreset.sunset => l10n.themePresetSunset,
                  },
                  preview: OmniThemeStyle(preset: preset).palette(brightness),
                  selected: style.preset == preset,
                  onTap: () => controller.setPreset(preset),
                ),
            ],
          ),
        ),
        OmniSettingsTile(
          icon: LucideIcons.pipette,
          title: l10n.themeAccentTitle,
          subtitle: l10n.themeAccentSubtitle,
          translateText: false,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            children: [
              for (final color in kAccentSwatches)
                _AccentSwatch(
                  key: ValueKey('theme-accent-${formatHexColor(color)}'),
                  color: color,
                  selected: style.accent == color,
                  onTap: () => controller.setAccent(color),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
          child: _AccentHexField(
            accent: style.accent,
            onSubmitted: controller.setAccent,
          ),
        ),
        OmniSettingsTile(
          tileKey: const ValueKey('theme-style-reset'),
          icon: LucideIcons.rotateCcw,
          title: l10n.themeResetTitle,
          translateText: false,
          showChevron: false,
          iconColor: style.isDefault ? palette.textTertiary : null,
          onTap: style.isDefault ? null : controller.reset,
        ),
      ],
    );
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({
    super.key,
    required this.label,
    required this.preview,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final OmniThemePalette preview;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.omniPalette;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: preview.pageBackground,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? palette.accentPrimary : palette.borderStrong,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 88, minHeight: 64),
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    for (final color in [
                      preview.accentPrimary,
                      preview.surfaceElevated,
                      preview.textSecondary,
                    ])
                      CircleAvatar(radius: 6, backgroundColor: color),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  label,
                  style: TextStyle(
                    color: preview.textPrimary,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: formatHexColor(color),
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: CircleAvatar(
              radius: 15,
              backgroundColor: color,
              child: selected
                  ? const Icon(LucideIcons.check, size: 16, color: Colors.white)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _AccentHexField extends StatefulWidget {
  const _AccentHexField({required this.accent, required this.onSubmitted});

  final Color? accent;
  final ValueChanged<Color> onSubmitted;

  @override
  State<_AccentHexField> createState() => _AccentHexFieldState();
}

class _AccentHexFieldState extends State<_AccentHexField> {
  late final _controller = TextEditingController(text: _accentText);
  bool _invalid = false;

  String get _accentText {
    final accent = widget.accent;
    return accent == null ? '' : formatHexColor(accent);
  }

  @override
  void didUpdateWidget(_AccentHexField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accent != widget.accent) {
      _controller.text = _accentText;
      _invalid = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String value) {
    final color = parseHexColor(value);
    setState(() => _invalid = color == null);
    if (color != null) widget.onSubmitted(color);
  }

  @override
  Widget build(BuildContext context) => TextField(
    key: const ValueKey('theme-accent-hex'),
    controller: _controller,
    style: context.omniInputTextStyle,
    autocorrect: false,
    enableSuggestions: false,
    textInputAction: TextInputAction.done,
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')),
      LengthLimitingTextInputFormatter(7),
    ],
    decoration: InputDecoration(
      labelText: context.l10n.themeAccentHexLabel,
      hintText: '#2C7FEB',
      errorText: _invalid ? context.l10n.themeAccentHexError : null,
    ),
    onSubmitted: _submit,
  );
}
