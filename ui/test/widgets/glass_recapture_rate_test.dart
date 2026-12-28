import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/widgets/flclash/liquid_glass.dart';

const _frames = 30;
const _frame = Duration(milliseconds: 16);

void main() {
  final sceneKey = GlobalKey();
  late ScrollController scroll;
  late ValueNotifier<int> words;
  late ValueNotifier<int> header;
  late ValueNotifier<Color> ground;
  late ValueNotifier<bool> second;

  setUp(() {
    scroll = ScrollController();
    words = ValueNotifier(0);
    header = ValueNotifier(0);
    ground = ValueNotifier(const Color(0xFF274060));
    second = ValueNotifier(false);
  });
  tearDown(() {
    scroll.dispose();
    for (final notifier in [words, header, ground, second]) {
      notifier.dispose();
    }
  });

  Widget pane(double bottom) => Positioned(
    left: 12,
    right: 12,
    bottom: bottom,
    height: 56,
    child: LiquidGlass(
      style: LiquidGlassStyle.regular(const ColorScheme.light()),
      borderRadius: const BorderRadius.all(Radius.circular(28)),
      child: const SizedBox.expand(),
    ),
  );

  Widget scene({Key? key, Brightness brightness = Brightness.light}) =>
      MaterialApp(
        theme: ThemeData(brightness: brightness),
        themeAnimationDuration: Duration.zero,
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
                  RepaintBoundary(
                    child: LiquidGlassGround(
                      child: ValueListenableBuilder(
                        valueListenable: ground,
                        builder: (_, color, _) => ColoredBox(color: color),
                      ),
                    ),
                  ),
                  ListView(
                    controller: scroll,
                    children: [
                      for (var index = 0; index < 60; index++)
                        SizedBox(
                          height: 40,
                          child: ColoredBox(
                            color: Colors.primaries[index % 18],
                          ),
                        ),
                    ],
                  ),
                  Positioned(
                    left: 0,
                    bottom: 0,
                    child: RepaintBoundary(
                      child: ValueListenableBuilder(
                        valueListenable: words,
                        builder: (_, count, _) => SizedBox(
                          width: 400,
                          height: 80,
                          child: Text('word ' * count),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    child: RepaintBoundary(
                      child: ValueListenableBuilder(
                        valueListenable: header,
                        builder: (_, count, _) => Text('$count'),
                      ),
                    ),
                  ),
                  ValueListenableBuilder(
                    valueListenable: second,
                    builder: (_, shown, _) =>
                        Stack(children: [pane(12), if (shown) pane(200)]),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Future<int> step(WidgetTester tester) async {
    LiquidGlassHost.debugLastCapture = null;
    await tester.pump(_frame);
    return LiquidGlassHost.debugLastCapture?.snapshots ?? 0;
  }

  Future<Uint8List> pixels(WidgetTester tester) async =>
      (await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(sceneKey))
            .toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();
        return data!.buffer.asUint8List();
      }))!;

  Future<int> repeat(WidgetTester tester, void Function(int) change) async {
    var captures = 0;
    for (var frame = 1; frame <= _frames; frame++) {
      change(frame);
      captures += await step(tester);
    }
    return captures;
  }

  /// Leaves a change behind the glass waiting for a later frame.
  Future<void> keepScrolling(WidgetTester tester) async {
    await tester.pumpWidget(scene());
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    scroll.jumpTo(7);
    expect(await step(tester), 1, reason: 'the first change shows at once');
    scroll.jumpTo(14);
    expect(await step(tester), 0, reason: 'the next one waits');
  }

  testWidgets('a scroll and a streamed reply capture one frame in three', (
    tester,
  ) async {
    await tester.pumpWidget(scene());
    await tester.pumpAndSettle();
    final scrolled = await repeat(tester, (frame) => scroll.jumpTo(frame * 7));
    await tester.pumpAndSettle();
    final streamed = await repeat(tester, (frame) => words.value = frame);
    await tester.pumpAndSettle();
    final elsewhere = await repeat(tester, (frame) => header.value = frame);
    debugPrint(
      'captures of $_frames frames: scroll $scrolled, stream $streamed, '
      'away from the glass $elsewhere',
    );
    expect(scrolled, inInclusiveRange(_frames ~/ 4, _frames ~/ 3 + 1));
    expect(streamed, inInclusiveRange(_frames ~/ 4, _frames ~/ 3 + 1));
    expect(elsewhere, 0);
  });

  testWidgets(
    'the last change is captured once nothing else asks for a frame',
    (tester) async {
      await keepScrolling(tester);
      var captures = 0;
      var frames = 0;
      while (tester.binding.hasScheduledFrame) {
        captures += await step(tester);
        expect(++frames, lessThanOrEqualTo(4));
      }
      expect(captures, 1);
      // An image of the page is always exact, so it may find nothing to renew.
      LiquidGlassHost.debugLastCapture = null;
      final shown = await pixels(tester);
      expect(LiquidGlassHost.debugLastCapture?.snapshots ?? 0, 0);
      await tester.pumpWidget(scene(key: UniqueKey()));
      await tester.pumpAndSettle();
      scroll.jumpTo(14);
      await tester.pumpAndSettle();
      expect(shown, orderedEquals(await pixels(tester)));
    },
  );

  testWidgets('a change that comes alone is captured at once', (tester) async {
    await tester.pumpWidget(scene());
    await tester.pumpAndSettle();
    for (var blink = 1; blink <= 3; blink++) {
      await tester.pump(const Duration(milliseconds: 500));
      words.value = blink;
      expect(await step(tester), 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
    }
  });

  testWidgets('a new theme is captured at once', (tester) async {
    await keepScrolling(tester);
    await tester.pumpWidget(
      scene(brightness: Brightness.dark),
      duration: _frame,
    );
    expect(LiquidGlassHost.debugLastCapture!.snapshots, 1);
  });

  testWidgets('a new wallpaper is captured at once', (tester) async {
    await keepScrolling(tester);
    ground.value = const Color(0xFF802020);
    expect(await step(tester), 1);
  });

  testWidgets('a pane that appears is captured at once', (tester) async {
    await keepScrolling(tester);
    second.value = true;
    expect(await step(tester), 1);
    expect(LiquidGlassHost.debugLastCapture!.panes, hasLength(2));
  });

  testWidgets('a new size is captured at once', (tester) async {
    await keepScrolling(tester);
    addTearDown(tester.view.reset);
    tester.view.physicalSize = tester.view.physicalSize.flipped;
    expect(await step(tester), 1);
  });
}
