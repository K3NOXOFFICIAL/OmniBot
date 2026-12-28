import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ui/theme/omni_theme_palette.dart';

/// Minimum WCAG contrast for text drawn with a palette token.
const double kMinTextContrast = 4.5;
const double _secondaryTextContrast = 5.5;

enum OmniThemePreset {
  original('original'),
  trueBlack('true_black'),
  pink('pink', seed: Color(0xFFE0457B)),
  ocean('ocean', seed: Color(0xFF1F7AE0)),
  forest('forest', seed: Color(0xFF2E8B57)),
  sunset('sunset', seed: Color(0xFFE2703A));

  const OmniThemePreset(this.storageValue, {this.seed});

  final String storageValue;

  /// Tints the surfaces and provides the accent; null keeps them neutral.
  final Color? seed;

  static OmniThemePreset fromStorage(String? value) => values.firstWhere(
    (preset) => preset.storageValue == value,
    orElse: () => original,
  );
}

/// The user's theme choice. [accent] overrides the preset's own accent.
@immutable
class OmniThemeStyle {
  const OmniThemeStyle({this.preset = OmniThemePreset.original, this.accent});

  final OmniThemePreset preset;
  final Color? accent;

  bool get isDefault => this == const OmniThemeStyle();

  OmniThemePalette palette(Brightness brightness) {
    final base = _presetPalette(preset, brightness);
    final color = accent ?? preset.seed;
    return color == null ? base : _withAccent(base, color, brightness);
  }

  @override
  bool operator ==(Object other) =>
      other is OmniThemeStyle &&
      other.preset == preset &&
      other.accent == accent;

  @override
  int get hashCode => Object.hash(preset, accent);
}

/// Parses `RRGGBB` with an optional `#`; anything else is null.
Color? parseHexColor(String? input) {
  final match = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(input?.trim() ?? '');
  return match == null
      ? null
      : Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}

String formatHexColor(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

double contrastRatio(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
}

/// The surfaces that palette text and accents are drawn on.
List<Color> textSurfaces(OmniThemePalette palette) => [
  palette.pageBackground,
  palette.surfacePrimary,
  palette.surfaceSecondary,
  palette.surfaceElevated,
  palette.segmentTrack,
  palette.segmentThumb,
];

OmniThemePalette _presetPalette(OmniThemePreset preset, Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final base = isDark ? OmniThemePalette.dark : OmniThemePalette.light;
  if (preset == OmniThemePreset.original) return base;
  final seed = preset.seed;
  final surfaces = seed != null
      ? _tintSurfaces(base, seed, isDark ? 0.08 : 0.05)
      : isDark
      ? base.copyWith(
          pageBackground: const Color(0xFF000000),
          surfacePrimary: const Color(0xFF0B0B0B),
          surfaceSecondary: const Color(0xFF141414),
          surfaceElevated: const Color(0xFF1E1E1E),
          borderSubtle: const Color(0xFF2A2A2A),
          borderStrong: const Color(0xFF3D3D3D),
          segmentTrack: const Color(0xFF141414),
          segmentThumb: const Color(0xFF2A2A2A),
          previewFallback: const Color(0xFF000000),
        )
      : base;
  return surfaces.copyWith(
    textSecondary: _readable(
      surfaces.textSecondary,
      textSurfaces(surfaces),
      brightness,
      _secondaryTextContrast,
    ),
    textTertiary: _readable(
      surfaces.textTertiary,
      textSurfaces(surfaces),
      brightness,
    ),
  );
}

OmniThemePalette _tintSurfaces(
  OmniThemePalette base,
  Color seed,
  double amount,
) {
  Color tint(Color color) => Color.lerp(color, seed, amount)!;
  return base.copyWith(
    pageBackground: tint(base.pageBackground),
    // Cards stay a step away from the page, as in the original palette.
    surfacePrimary: Color.lerp(base.surfacePrimary, seed, amount / 2),
    surfaceSecondary: tint(base.surfaceSecondary),
    surfaceElevated: tint(base.surfaceElevated),
    borderSubtle: Color.lerp(base.borderSubtle, seed, amount * 2),
    borderStrong: Color.lerp(base.borderStrong, seed, amount * 2),
    segmentTrack: tint(base.segmentTrack),
    segmentThumb: Color.lerp(base.segmentThumb, seed, amount / 2),
    previewFallback: tint(base.previewFallback),
  );
}

OmniThemePalette _withAccent(
  OmniThemePalette base,
  Color color,
  Brightness brightness,
) {
  final brandSurface = Color.lerp(base.surfacePrimary, color, 0.12)!;
  final accent = _readable(color, [
    ...textSurfaces(base),
    brandSurface,
  ], brightness);
  return base.copyWith(
    accentPrimary: accent,
    brandPrimary: accent,
    brandSurface: brandSurface,
  );
}

/// Keeps the hue and moves lightness only as far as [surfaces] require.
Color _readable(
  Color color,
  List<Color> surfaces,
  Brightness brightness, [
  double minimum = kMinTextContrast,
]) {
  final (step, limit) = brightness == Brightness.dark
      ? (0.01, 1.0)
      : (-0.01, 0.0);
  final hsl = HSLColor.fromColor(color);
  var candidate = color;
  var lightness = hsl.lightness;
  while (surfaces.any((s) => contrastRatio(candidate, s) < minimum) &&
      lightness != limit) {
    lightness = (lightness + step).clamp(0.0, 1.0);
    candidate = hsl.withLightness(lightness).toColor();
  }
  return candidate;
}
