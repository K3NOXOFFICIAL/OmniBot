import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/chat_input_area.dart';

void main() {
  testWidgets('composer border stops when idle and resumes on activity', (
    tester,
  ) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    Widget app({required bool isProcessing}) => DefaultAssetBundle(
      bundle: _SvgBundle(),
      child: MaterialApp(
        home: Scaffold(
          body: ChatInputArea(
            controller: controller,
            focusNode: focusNode,
            isProcessing: isProcessing,
            onSendMessage: () {},
            onCancelTask: () {},
            useLargeComposerStyle: true,
          ),
        ),
      ),
    );
    AnimationController flow() {
      final paint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              '${widget.painter.runtimeType}' == '_ComposerFlowBorderPainter',
        ),
      );
      return (paint.painter! as dynamic).progress as AnimationController;
    }

    Future<void> wait(int seconds) async {
      await tester.pump();
      await tester.pump(Duration(seconds: seconds));
    }

    await tester.pumpWidget(app(isProcessing: false));
    await wait(3);
    expect(flow().isAnimating, isTrue);
    await wait(2);
    expect(flow().isAnimating, isFalse);

    // Typing resumes from the frozen phase and restarts the idle window.
    final frozen = flow().value;
    expect(frozen, greaterThan(0));
    controller.text = 'hello';
    expect(flow().isAnimating, isTrue);
    expect(flow().value, frozen);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(flow().value, closeTo(frozen + 0.01, 0.001));
    await wait(3);
    controller.text = 'hello again';
    await wait(3);
    expect(flow().isAnimating, isTrue);
    await wait(2);
    expect(flow().isAnimating, isFalse);

    focusNode.requestFocus();
    await tester.pump();
    expect(flow().isAnimating, isTrue);
    await wait(5);
    expect(flow().isAnimating, isFalse);

    // A running reply animates for as long as it runs, then idles out.
    await tester.pumpWidget(app(isProcessing: true));
    await wait(20);
    expect(flow().isAnimating, isTrue);
    await tester.pumpWidget(app(isProcessing: false));
    await wait(3);
    expect(flow().isAnimating, isTrue);
    await wait(2);
    expect(flow().isAnimating, isFalse);
  });
}

class _SvgBundle extends CachingAssetBundle {
  static const _svg =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"/>';

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(_svg)));

  @override
  Future<String> loadString(String key, {bool cache = true}) async => _svg;
}
