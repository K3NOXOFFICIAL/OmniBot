import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui/features/home/widgets/conversation_slidable.dart';
import 'package:ui/services/storage_service.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  Future<void> pump(WidgetTester tester, {bool still = false}) =>
      tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: still),
              child: Scaffold(
                body: ConversationSlidable(
                  key: UniqueKey(),
                  itemKey: 'row',
                  groupTag: 'rows',
                  followHabitualHand: false,
                  hintsAtActions: true,
                  onDismissed: () {},
                  actions: [
                    ConversationSlideAction(
                      onPressed: () {},
                      backgroundColor: Colors.red,
                      child: const Text('Delete'),
                    ),
                  ],
                  child: const SizedBox(
                    width: double.infinity,
                    height: 60,
                    child: Text('Row'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  // How far the row leans, frame by frame, until nothing moves.
  Future<double> widestLean(WidgetTester tester) async {
    var widest = 0.0;
    for (var frame = 0; frame < 150; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final lean = -tester.getTopLeft(find.text('Row')).dx;
      if (lean > widest) widest = lean;
    }
    return widest;
  }

  testWidgets('the row leans aside once, ever, and comes back', (tester) async {
    await pump(tester);
    expect(await widestLean(tester), closeTo(800 * .16, 1));
    expect(tester.getTopLeft(find.text('Row')).dx, 0);
    await pump(tester);
    expect(await widestLean(tester), 0);
  });

  testWidgets('reduced motion shows no hint', (tester) async {
    await pump(tester, still: true);
    expect(await widestLean(tester), 0);
  });
}
