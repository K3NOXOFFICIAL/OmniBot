import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/services/storage_service.dart';
import 'package:ui/theme/liquid_glass_controller.dart';
import 'package:ui/theme/reduce_effects_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> container(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    await StorageService.init();
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  test('defaults to off and leaves glass untouched', () async {
    final c = await container({});
    expect(c.read(reduceEffectsProvider), isFalse);
    expect(c.read(effectiveLiquidGlassSettingsProvider).enabled, isTrue);
  });

  test(
    'on turns glass off live; off restores the user glass setting',
    () async {
    final c = await container({});
    await c.read(reduceEffectsProvider.notifier).setEnabled(true);
    expect(c.read(effectiveLiquidGlassSettingsProvider).enabled, isFalse);
    expect(c.read(liquidGlassSettingsProvider).enabled, isTrue);
    await c.read(reduceEffectsProvider.notifier).setEnabled(false);
    expect(c.read(effectiveLiquidGlassSettingsProvider).enabled, isTrue);
  },
  );

  test('a user who disabled glass keeps it disabled after restore', () async {
    final c = await container({LiquidGlassController.enabledKey: false});
    await c.read(reduceEffectsProvider.notifier).setEnabled(true);
    await c.read(reduceEffectsProvider.notifier).setEnabled(false);
    expect(c.read(effectiveLiquidGlassSettingsProvider).enabled, isFalse);
  });

  test('persists across reconstruction', () async {
    final c = await container({});
    await c.read(reduceEffectsProvider.notifier).setEnabled(true);
    final restored = ReduceEffectsController();
    addTearDown(restored.dispose);
    expect(restored.state, isTrue);
  });

  testWidgets('scope drives MediaQuery.disableAnimations only when on', (
    tester,
  ) async {
    bool? seen;
    Widget app(bool reduce) => MediaQuery(
      data: const MediaQueryData(),
      child: ReduceEffectsMotionScope(
        reduce: reduce,
        child: Builder(
          builder: (context) {
            seen = MediaQuery.disableAnimationsOf(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpWidget(app(false));
    expect(seen, isFalse);
    await tester.pumpWidget(app(true));
    expect(seen, isTrue);
  });
}
