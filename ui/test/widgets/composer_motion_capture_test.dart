import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/chat_composer_surface.dart';
import 'package:ui/services/app_background_service.dart';
import 'package:ui/widgets/app_background_widgets.dart';
import 'package:ui/widgets/flclash/liquid_glass.dart';

const _frames = 15;
const _keyboardHeight = 300.0;
const _frame = Duration(milliseconds: 16);

void main() {
  testWidgets('the composer rises with the keyboard on a few captures', (
    tester,
  ) async {
    final sceneKey = GlobalKey();
    final motion = ValueNotifier<double>(0);
    addTearDown(motion.dispose);

    Widget scene({Key? key}) => MaterialApp(
      home: RepaintBoundary(
        key: sceneKey,
        child: LiquidGlassScope(
          enabled: true,
          child: LiquidGlassHost(
            key: key,
            enabled: true,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const AppBackgroundLayer(
                  config: AppBackgroundConfig(
                    enabled: true,
                    sourceType: AppBackgroundSourceType.local,
                    localImagePath: '/missing-wallpaper.png',
                    remoteImageUrl: '',
                    blurSigma: 8,
                    frostOpacity: 0.2,
                    brightness: 1,
                    focalX: 0,
                    focalY: 0,
                  ),
                  fallbackColor: Color(0xFF274060),
                ),
                ValueListenableBuilder<double>(
                  valueListenable: motion,
                  builder: (context, value, _) => Stack(
                    children: [
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12 + _keyboardHeight * value,
                        height: 56 + 64 * value,
                        child: ChatComposerSurface(
                          expanded: value > 0,
                          duration: _frame * _frames,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Future<Uint8List> pixels() async => (await tester.runAsync(() async {
      final image = await tester
          .renderObject<RenderRepaintBoundary>(find.byKey(sceneKey))
          .toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    }))!;

    Future<int> move(double Function(double) at) async {
      var snapshots = 0;
      for (var frame = 1; frame <= _frames; frame++) {
        motion.value = at(Curves.easeOutCubic.transform(frame / _frames));
        LiquidGlassHost.debugLastCapture = null;
        await tester.pump(_frame);
        snapshots += LiquidGlassHost.debugLastCapture!.snapshots;
      }
      return snapshots;
    }

    await tester.pumpWidget(scene());
    await tester.pumpAndSettle();

    final opening = await move((t) => t);
    await tester.pumpAndSettle();
    final closing = await move((t) => 1 - t);
    debugPrint('captures: opening $opening, closing $closing of $_frames');
    expect(opening, inInclusiveRange(1, 5));
    expect(closing, inInclusiveRange(1, 5));

    // At rest the pane reads the exact capture a composer never moved would.
    await tester.pumpAndSettle();
    motion.value = 1;
    await tester.pumpAndSettle();
    tester.renderObject(find.byType(LiquidGlass)).markNeedsPaint();
    await tester.pump();
    final settledSlot = LiquidGlassHost.debugLastCapture!.panes.single.slot;
    final settled = await pixels();
    await tester.pumpWidget(scene(key: UniqueKey()));
    await tester.pumpAndSettle();
    expect(settledSlot, LiquidGlassHost.debugLastCapture!.panes.single.slot);
    expect(settled, orderedEquals(await pixels()));
  });
}
