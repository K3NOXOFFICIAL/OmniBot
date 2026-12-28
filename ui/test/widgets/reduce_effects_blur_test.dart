import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/services/app_background_service.dart';
import 'package:ui/theme/reduce_effects_controller.dart';
import 'package:ui/widgets/app_background_widgets.dart';
import 'package:ui/widgets/flclash/liquid_glass.dart';
import 'package:ui/widgets/omni_top_bar_backdrop.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required bool reduce,
  bool glass = true,
}) => tester.pumpWidget(
  MaterialApp(
    home: ReduceEffectsMotionScope(
      reduce: reduce,
      child: LiquidGlassScope(enabled: glass, child: child),
    ),
  ),
);

void main() {
  // It would run again on every frame of a scroll or a tab change.
  testWidgets('top bar backdrop never blurs the page', (tester) async {
    await _pump(tester, const OmniTopBarBackdrop(), reduce: false);
    expect(find.byType(DecoratedBox), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('background image blur follows reduce effects', (tester) async {
    const background = AppBackgroundLayer(
      config: AppBackgroundConfig(
        enabled: true,
        sourceType: AppBackgroundSourceType.local,
        localImagePath: '/tmp/missing-background.png',
        remoteImageUrl: '',
        blurSigma: 8,
        frostOpacity: 0.2,
        brightness: 1,
        focalX: 0,
        focalY: 0,
      ),
    );

    await _pump(tester, background, reduce: false);
    expect(find.byType(BackdropFilter), findsOneWidget);

    await _pump(tester, background, reduce: true);
    expect(find.byType(BackdropFilter), findsNothing);
  });
}
