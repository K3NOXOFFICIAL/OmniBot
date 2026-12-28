import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/app_bootstrap.dart';
import 'package:ui/features/home/pages/settings/theme_style_setting.dart';
import 'package:ui/l10n/generated/app_localizations.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/app_theme.dart';
import 'package:ui/theme/omni_theme_palette.dart';
import 'package:ui/theme/omni_theme_style.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/theme/theme_style_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> storage(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    await StorageService.init();
  }

  ThemeStyleController controller() {
    final controller = ThemeStyleController();
    addTearDown(controller.dispose);
    return controller;
  }

  void expectReadable(OmniThemeStyle style, Brightness brightness) {
    final palette = style.palette(brightness);
    final isOriginal = style.preset == OmniThemePreset.original;
    final surfaces = isOriginal
        // The shipped palette must not change; its secondary text is 4.4:1 on
        // the elevated surface and its tertiary (hint) text is about 3.3:1.
        ? [
            palette.pageBackground,
            palette.surfacePrimary,
            palette.surfaceSecondary,
          ]
        : textSurfaces(palette);
    final texts = {
      'primary': palette.textPrimary,
      'secondary': palette.textSecondary,
      if (!isOriginal) 'tertiary': palette.textTertiary,
      'accent': palette.accentPrimary,
    };
    final reason = '${style.preset.name} ${style.accent} ${brightness.name}';
    for (final surface in surfaces) {
      for (final MapEntry(:key, :value) in texts.entries) {
        expect(
          contrastRatio(value, surface),
          greaterThanOrEqualTo(4.5),
          reason: '$reason $key on $surface',
        );
      }
    }
    if (!style.isDefault) {
      final scheme = AppTheme.themeFor(brightness, style).colorScheme;
      expect(
        contrastRatio(scheme.onPrimary, scheme.primary),
        greaterThanOrEqualTo(4.5),
        reason: '$reason on accent',
      );
    }
  }

  for (final brightness in Brightness.values) {
    for (final preset in OmniThemePreset.values) {
      test('${preset.name} ${brightness.name} text is readable', () {
        expectReadable(OmniThemeStyle(preset: preset), brightness);
      });
    }

    test('any ${brightness.name} accent is readable on every preset', () {
      const extremes = [
        Color(0xFF000000),
        Color(0xFFFFFFFF),
        Color(0xFFFFFF00),
        Color(0xFF0000FF),
      ];
      for (final preset in OmniThemePreset.values) {
        for (final accent in [...kAccentSwatches, ...extremes]) {
          expectReadable(
            OmniThemeStyle(preset: preset, accent: accent),
            brightness,
          );
        }
      }
    });
  }

  test('new installs keep the shipped themes', () async {
    await storage({});
    final style = controller().state;
    expect(style.isDefault, isTrue);
    expect(style.palette(Brightness.light), same(OmniThemePalette.light));
    expect(style.palette(Brightness.dark), same(OmniThemePalette.dark));
    expect(
      AppTheme.themeFor(Brightness.light, style),
      same(AppTheme.lightTheme),
    );
    expect(AppTheme.themeFor(Brightness.dark, style), same(AppTheme.darkTheme));
    expect(AppTheme.lightTheme.colorScheme.onPrimary, Colors.white);
    expect(AppTheme.darkTheme.colorScheme.onPrimary, const Color(0xFF161616));
  });

  test('true black uses a black page', () {
    const style = OmniThemeStyle(preset: OmniThemePreset.trueBlack);
    expect(
      style.palette(Brightness.dark).pageBackground,
      const Color(0xFF000000),
    );
  });

  test('a repeated style reuses its theme', () {
    const style = OmniThemeStyle(preset: OmniThemePreset.pink);
    expect(
      AppTheme.themeFor(Brightness.dark, style),
      same(AppTheme.themeFor(Brightness.dark, style)),
    );
  });

  test('preset and accent persist, a preset replaces the accent', () async {
    await storage({});
    final first = controller();
    await first.setPreset(OmniThemePreset.ocean);
    await first.setAccent(const Color(0xFF00897B));
    expect(
      controller().state,
      const OmniThemeStyle(
        preset: OmniThemePreset.ocean,
        accent: Color(0xFF00897B),
      ),
    );
    await first.setPreset(OmniThemePreset.pink);
    expect(
      controller().state,
      const OmniThemeStyle(preset: OmniThemePreset.pink),
    );
    await first.reset();
    expect(controller().state.isDefault, isTrue);
  });

  test('invalid stored values fall back to the default', () async {
    await storage({
      ThemeStyleController.presetKey: 'gone',
      ThemeStyleController.accentKey: '#12345Z',
    });
    expect(controller().state.isDefault, isTrue);
    await storage({
      ThemeStyleController.presetKey: 3,
      ThemeStyleController.accentKey: true,
    });
    expect(controller().state.isDefault, isTrue);
  });

  testWidgets('the running app follows the stored and the changed style', (
    tester,
  ) async {
    await storage({ThemeStyleController.presetKey: 'ocean'});
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    await tester.pump();

    void expectApplied(OmniThemeStyle style) {
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.theme, same(AppTheme.themeFor(Brightness.light, style)));
      expect(app.darkTheme, same(AppTheme.themeFor(Brightness.dark, style)));
    }

    expectApplied(const OmniThemeStyle(preset: OmniThemePreset.ocean));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MyApp)),
    );
    await container
        .read(themeStyleProvider.notifier)
        .setPreset(OmniThemePreset.pink);
    await tester.pump();
    expectApplied(const OmniThemeStyle(preset: OmniThemePreset.pink));
  });

  testWidgets('choices apply live and reset restores the default', (
    tester,
  ) async {
    await storage({});
    late OmniThemePalette applied;
    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.themeFor(
              Brightness.light,
              ref.watch(themeStyleProvider),
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Builder(
                  builder: (context) {
                    applied = context.omniPalette;
                    return const ThemeStyleSetting();
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(String key) async {
      final finder = find.byKey(ValueKey(key));
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Color accentOf(OmniThemeStyle style) =>
        style.palette(Brightness.light).accentPrimary;

    await tap('theme-preset-pink');
    const pink = OmniThemeStyle(preset: OmniThemePreset.pink);
    expect(applied.accentPrimary, accentOf(pink));
    expect(
      applied.pageBackground,
      pink.palette(Brightness.light).pageBackground,
    );

    await tap('theme-accent-#00897B');
    expect(
      applied.accentPrimary,
      accentOf(
        const OmniThemeStyle(
          preset: OmniThemePreset.pink,
          accent: Color(0xFF00897B),
        ),
      ),
    );

    final hex = find.byKey(const ValueKey('theme-accent-hex'));
    final before = applied.accentPrimary;
    await tester.enterText(hex, '#12');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter 6 hex digits'), findsOneWidget);
    expect(applied.accentPrimary, before);

    await tester.enterText(hex, '6750a4');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(StorageService.getString(ThemeStyleController.accentKey), '#6750A4');
    expect(applied.accentPrimary, isNot(before));

    await tap('theme-style-reset');
    expect(applied.accentPrimary, OmniThemePalette.light.accentPrimary);
    expect(applied.pageBackground, OmniThemePalette.light.pageBackground);
  });
}
