import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/utils/visible_periodic_timer.dart';

void main() {
  const second = Duration(seconds: 1);

  void moveTo(WidgetTester tester, AppLifecycleState state) =>
      tester.binding.handleAppLifecycleStateChanged(state);

  // The engine reports every state in between; the listener asserts the order.
  void hide(WidgetTester tester) {
    moveTo(tester, AppLifecycleState.inactive);
    moveTo(tester, AppLifecycleState.hidden);
    moveTo(tester, AppLifecycleState.paused);
  }

  void show(WidgetTester tester) {
    moveTo(tester, AppLifecycleState.hidden);
    moveTo(tester, AppLifecycleState.inactive);
    moveTo(tester, AppLifecycleState.resumed);
  }

  testWidgets('no tick while hidden, one on return, then periodic again', (
    tester,
  ) async {
    moveTo(tester, AppLifecycleState.resumed);
    var ticks = 0;
    final timer = VisiblePeriodicTimer(second, (_) => ticks++);
    await tester.pump(second);
    expect(ticks, 1);

    hide(tester);
    await tester.pump(const Duration(hours: 1));
    expect(ticks, 1);

    show(tester);
    expect(ticks, 2);
    await tester.pump(second);
    expect(ticks, 3);
    timer.cancel();
  });

  testWidgets('keeps ticking while inactive but still on screen', (
    tester,
  ) async {
    moveTo(tester, AppLifecycleState.resumed);
    var ticks = 0;
    final timer = VisiblePeriodicTimer(second, (_) => ticks++);
    moveTo(tester, AppLifecycleState.inactive);
    await tester.pump(second);
    moveTo(tester, AppLifecycleState.resumed);
    expect(ticks, 1);
    timer.cancel();
  });

  testWidgets('created while hidden, it waits for the app to be shown', (
    tester,
  ) async {
    hide(tester);
    var ticks = 0;
    final timer = VisiblePeriodicTimer(second, (_) => ticks++);
    await tester.pump(second * 5);
    expect(ticks, 0);
    show(tester);
    expect(ticks, 1);
    timer.cancel();
  });

  testWidgets('onShow replaces the tick on return and cancel is final', (
    tester,
  ) async {
    moveTo(tester, AppLifecycleState.resumed);
    var ticks = 0;
    var shows = 0;
    final timer = VisiblePeriodicTimer(
      second,
      (_) => ticks++,
      onShow: () => shows++,
    );
    hide(tester);
    show(tester);
    expect((ticks, shows), (0, 1));
    timer.cancel();
    hide(tester);
    show(tester);
    await tester.pump(second * 5);
    expect((ticks, shows), (0, 1));
    expect(timer.isActive, isFalse);
  });
}
