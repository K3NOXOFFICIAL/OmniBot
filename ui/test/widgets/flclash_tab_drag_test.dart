import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/widgets/flclash/tab_view.dart';

const _pages = 4;

void main() {
  late ValueNotifier<int> selected;
  late ValueNotifier<double?> finger;
  late List<int> laidOut;

  Finder page(int index) => find.byKey(ValueKey('page-$index'));

  Future<void> pump(
    WidgetTester tester, {
    int initial = 0,
    TextDirection direction = TextDirection.ltr,
    bool reducedMotion = false,
    Widget Function(int index)? content,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    selected = ValueNotifier(initial);
    finger = ValueNotifier(null);
    laidOut = [];
    addTearDown(selected.dispose);
    addTearDown(finger.dispose);
    // One builder for all selections, as the app has: only a new one builds.
    Widget build(BuildContext context, int index, bool active) => LayoutBuilder(
      key: ValueKey('page-$index'),
      builder: (_, _) {
        laidOut.add(index);
        return content?.call(index) ?? Center(child: Text('Page $index'));
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reducedMotion),
          child: Directionality(
            textDirection: direction,
            child: ValueListenableBuilder(
              valueListenable: selected,
              builder: (_, index, _) => FlClashTabView(
                selectedIndex: index,
                itemCount: _pages,
                onDragSelected: (index) => selected.value = index,
                dragPosition: finger,
                builder: build,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Past the touch slop first, so that what follows moves the page one to one.
  Future<TestGesture> hold(WidgetTester tester, double by) async {
    final gesture = await tester.startGesture(const Offset(200, 400));
    await gesture.moveBy(Offset(20 * by.sign, 0));
    await tester.pump();
    final slack = tester.getTopLeft(page(selected.value)).dx;
    await gesture.moveBy(Offset(by - slack, 0));
    await tester.pump();
    return gesture;
  }

  testWidgets(
    'pages follow the finger, and past halfway the next one is taken',
    (tester) async {
      await pump(tester);
      final gesture = await hold(tester, -240);
      expect(tester.getTopLeft(page(0)).dx, closeTo(-240, 1));
      expect(tester.getTopLeft(page(1)).dx, closeTo(160, 1));
      expect(finger.value, closeTo(.6, .01));
      expect(selected.value, 0);
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      expect(finger.value, isNull);
      expect(selected.value, 1);
      await tester.pump();
      expect(tester.getTopLeft(page(1)).dx, closeTo(160, 1));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(page(1)).dx, 0);
      expect(page(0), findsNothing);
    },
  );

  testWidgets('a short slow drag springs back and selects nothing', (
    tester,
  ) async {
    await pump(tester, initial: 1);
    final gesture = await hold(tester, 120);
    expect(tester.getTopLeft(page(0)).dx, closeTo(-280, 1));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(selected.value, 1);
    expect(tester.getTopLeft(page(1)).dx, 0);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a flick turns one page and never swings past it', (
    tester,
  ) async {
    await pump(tester, initial: 1);
    await tester.fling(page(1), const Offset(-60, 0), 4000);
    expect(selected.value, 2);
    var last = double.infinity;
    for (var frame = 0; frame < 90; frame++) {
      await tester.pump(const Duration(milliseconds: 8));
      final at = tester.getTopLeft(page(2)).dx;
      expect(at, lessThanOrEqualTo(last));
      expect(at, greaterThanOrEqualTo(0));
      last = at;
    }
    expect(last, 0);
  });

  for (final (edge, by) in [(0, 300.0), (_pages - 1, -300.0)]) {
    testWidgets('page $edge resists a pull past the end and springs back', (
      tester,
    ) async {
      await pump(tester, initial: edge);
      final gesture = await hold(tester, by);
      final pulled = tester.getTopLeft(page(edge)).dx * by.sign;
      expect(pulled, inInclusiveRange(20, 128));
      await gesture.moveBy(Offset(by, 0));
      await tester.pump();
      final further = tester.getTopLeft(page(edge)).dx * by.sign;
      expect(further, greaterThan(pulled));
      expect(further, lessThan(128));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(selected.value, edge);
      expect(tester.getTopLeft(page(edge)).dx, 0);
    });
  }

  testWidgets('right-to-left drags mirror', (tester) async {
    await pump(tester, direction: TextDirection.rtl);
    final gesture = await hold(tester, 240);
    expect(tester.getTopLeft(page(1)).dx, closeTo(-160, 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(selected.value, 1);
  });

  testWidgets('a moving page can be caught and taken back', (tester) async {
    await pump(tester);
    selected.value = 3;
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final caught = tester.getTopLeft(page(0)).dx;
    expect(caught, lessThan(0));
    final gesture = await tester.startGesture(const Offset(200, 400));
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final held = tester.getTopLeft(page(0)).dx;
    // One page of motion stands for the three tabs between the two.
    expect(finger.value, closeTo(-held / 400 * 3, .02));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getTopLeft(page(0)).dx, held);
    await gesture.moveBy(Offset(-held - 10, 0));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(selected.value, 0);
    expect(tester.getTopLeft(page(0)).dx, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a horizontal list inside a page keeps its own drag', (
    tester,
  ) async {
    await pump(
      tester,
      content: (index) => ListView(
        scrollDirection: Axis.horizontal,
        children: [SizedBox(width: 1200, child: Text('Page $index'))],
      ),
    );
    await tester.drag(page(0), const Offset(-240, 0));
    await tester.pumpAndSettle();
    expect(selected.value, 0);
    expect(tester.getTopLeft(page(0)).dx, 0);
  });

  testWidgets('reduced motion still drags, and lands at once', (tester) async {
    await pump(tester, reducedMotion: true);
    final gesture = await hold(tester, -240);
    await gesture.up();
    await tester.pump();
    expect(selected.value, 1);
    expect(tester.getTopLeft(page(1)).dx, 0);
  });

  testWidgets('a slide between opened pages lays out neither', (tester) async {
    await pump(tester);
    for (final index in [1, 0]) {
      selected.value = index;
      await tester.pumpAndSettle();
    }
    laidOut.clear();
    selected.value = 1;
    for (var frame = 0; frame < 20; frame++) {
      await tester.pump(const Duration(milliseconds: 8));
    }
    expect(tester.getTopLeft(page(1)).dx, inExclusiveRange(0, 400));
    expect(laidOut, isEmpty);
  });
}
