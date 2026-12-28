import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/omni_theme_style.dart';

final themeStyleProvider =
    StateNotifierProvider<ThemeStyleController, OmniThemeStyle>(
      (ref) => ThemeStyleController(),
    );

class ThemeStyleController extends StateNotifier<OmniThemeStyle> {
  static const presetKey = 'theme_preset';
  static const accentKey = 'theme_accent';

  ThemeStyleController() : super(_read());

  static OmniThemeStyle _read() {
    try {
      return OmniThemeStyle(
        preset: OmniThemePreset.fromStorage(
          StorageService.getString(presetKey),
        ),
        accent: parseHexColor(StorageService.getString(accentKey)),
      );
    } catch (_) {
      // Match startup's fail-open storage behavior; the default remains usable.
      return const OmniThemeStyle();
    }
  }

  /// A preset is a complete look, so it replaces a custom accent.
  Future<void> setPreset(OmniThemePreset preset) =>
      _update(OmniThemeStyle(preset: preset));

  Future<void> setAccent(Color accent) =>
      _update(OmniThemeStyle(preset: state.preset, accent: accent));

  Future<void> reset() => _update(const OmniThemeStyle());

  Future<void> _update(OmniThemeStyle next) async {
    if (state == next) return;
    state = next;
    await StorageService.setString(presetKey, next.preset.storageValue);
    final accent = next.accent;
    if (accent == null) {
      await StorageService.remove(accentKey);
    } else {
      await StorageService.setString(accentKey, formatHexColor(accent));
    }
  }
}
