import 'dart:ui' show PictureRecorder;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/widgets/omnibot_markdown_body.dart';

const _wide =
    '| One | Two | Three | Four | Five |\n|:---|:---:|---:|---|---|\n'
    '| first value | second value | third value | fourth value | fifth value |';
const _small = '| A | B |\n| --- | --- |\n| 1 | 2 |';

Widget _app(String data, {bool selectable = false, bool streaming = false}) =>
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: OmnibotMarkdownBody(
            data: data,
            baseStyle: const TextStyle(fontSize: 14, color: Color(0xFF222222)),
            selectable: selectable,
            streaming: streaming,
          ),
        ),
      ),
    );

void _useSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

List<double> _columnWidths(WidgetTester tester) {
  final table = tester.renderObject<RenderTable>(find.byType(Table).first);
  return [
    for (var index = 0; index < table.columns; index++)
      table.column(index).first.size.width,
  ];
}

/// Collects the text of every clipboard write.
List<String> _recordClipboard(WidgetTester tester) {
  final copied = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied.add((call.arguments as Map)['text'] as String);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copied;
}

void main() {
  testWidgets('a long cell wraps at the column cap', (tester) async {
    final long = 'long words that have to wrap ' * 8;
    for (final (width, cap) in [(800.0, 240.0), (320.0, 320 * 0.62)]) {
      _useSize(tester, Size(width, 900));
      await tester.pumpWidget(_app('| A | B |\n|---|---|\n| x | $long |'));
      await tester.pumpAndSettle();
      final widths = _columnWidths(tester);
      expect(widths[1], moreOrLessEquals(cap, epsilon: 0.1));
      expect(widths[0], lessThan(cap));
      expect(
        tester.getSize(find.textContaining('long words')).height,
        greaterThan(60),
      );
    }
  });

  testWidgets('the fade shows only at an edge that hides columns', (
    tester,
  ) async {
    _useSize(tester, const Size(360, 700));
    await tester.pumpWidget(_app(_small));
    await tester.pumpAndSettle();
    expect(find.byType(ShaderMask), findsNothing);

    await tester.pumpWidget(_app(_wide));
    await tester.pumpAndSettle();
    final horizontal = find.byWidgetPredicate(
      (widget) =>
          widget is SingleChildScrollView &&
          widget.scrollDirection == Axis.horizontal,
    );
    final controller = tester
        .widget<SingleChildScrollView>(horizontal)
        .controller!;

    /// Alpha at the start and at the end of the masked area.
    Future<(int, int)> edges() async {
      const size = Size(200, 10);
      final mask = tester.widget<ShaderMask>(find.byType(ShaderMask));
      expect(mask.blendMode, BlendMode.dstIn);
      final recorder = PictureRecorder();
      Canvas(recorder).drawRect(
        Offset.zero & size,
        Paint()..shader = mask.shaderCallback(Offset.zero & size),
      );
      final picture = recorder.endRecording();
      final image = picture.toImageSync(200, 10);
      final bytes = (await tester.runAsync(() => image.toByteData()))!;
      image.dispose();
      picture.dispose();
      return (bytes.getUint8(3), bytes.getUint8(199 * 4 + 3));
    }

    var (start, end) = await edges();
    expect((start, end < 20), (255, true));

    controller.jumpTo(controller.position.maxScrollExtent / 2);
    await tester.pump();
    (start, end) = await edges();
    expect((start < 20, end < 20), (true, true));

    final last = controller.position.maxScrollExtent;
    controller.jumpTo(last);
    await tester.pump();
    (start, end) = await edges();
    expect((start < 20, end), (true, 255));
    expect(controller.offset, last);
  });

  testWidgets('the sheet copies the table as the same Markdown', (
    tester,
  ) async {
    const source =
        '| Name | Mid | Sum | Note |\n'
        '| :--- | :---: | ---: | --- |\n'
        r'| a \| b | **bold** | 1 | `x \| y` |'
        '\n'
        '| c |  | 2 | [l](https://a.b) |';
    final copied = _recordClipboard(tester);
    await tester.pumpWidget(_app(source));
    await tester.tap(find.byIcon(LucideIcons.maximize2));
    await tester.pumpAndSettle();
    expect(find.byType(Table), findsNWidgets(2));

    await tester.tap(find.byIcon(LucideIcons.copy));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(copied, [source]);
  });

  testWidgets('a long press opens the sheet where text is not selectable', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_small));
    await tester.longPress(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.byIcon(LucideIcons.copy), findsOneWidget);
  });

  testWidgets('links and bare URLs in a cell open', (tester) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final opened = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'launch') opened.add((call.arguments as Map)['url']);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      _app(
        '| A | B |\n|---|---|\n| [docs](https://a.example/x) '
        '| https://b.example/y |',
        selectable: true,
      ),
    );
    await tester.tap(find.text('docs'));
    await tester.tap(find.text('https://b.example/y'));
    await tester.pumpAndSettle();
    expect(opened, ['https://a.example/x', 'https://b.example/y']);
  });

  testWidgets('GitHub strikethrough works in a cell', (tester) async {
    await tester.pumpWidget(_app('| A |\n|---|\n| ~~old~~ |'));
    final struck = <String>[];
    tester
        .widget<RichText>(find.text('old', findRichText: true))
        .text
        .visitChildren((span) {
          if (span is TextSpan &&
              span.style?.decoration == TextDecoration.lineThrough) {
            struck.add(span.toPlainText());
          }
          return true;
        });
    expect(struck, contains('old'));
  });

  testWidgets('a drag selects text across a table', (tester) async {
    await tester.pumpWidget(
      _app('Before\n\n$_small\n\nAfter', selectable: true),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getTopLeft(find.text('Before')) + const Offset(1, 5),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.text('1')));
    await tester.pump();
    await gesture.moveTo(
      tester.getBottomRight(find.text('After')) - const Offset(1, 5),
    );
    await tester.pump();
    await gesture.up();
    await tester.pump();
    final selected = <String>[
      for (final text in tester.renderObjectList<RenderParagraph>(
        find.byType(RichText),
      ))
        if (text.selections.any((selection) => !selection.isCollapsed))
          text.text.toPlainText(),
    ];
    expect(selected, ['Before', 'A', 'B', '1', '2', 'After']);
  });

  testWidgets('columns never shrink while a table streams', (tester) async {
    const source =
        'Intro\n\n| Name | Note |\n| :--- | ---: |\n'
        '| a | **bold words** and `code` |\n'
        '| b | [a link](https://example.com/with/a/long/path) |\n'
        r'| c \| d | ~~old~~ $x^2$ |'
        '\n\nText after it.';
    var previous = const <double>[];
    var frames = 0;
    for (var end = 1; end <= source.length; end++) {
      final prefix = source.substring(0, end);
      await tester.pumpWidget(_app(prefix, streaming: true));
      expect(tester.takeException(), isNull, reason: prefix);
      if (find.byType(Table).evaluate().isEmpty) continue;
      final widths = _columnWidths(tester);
      for (final (index, width) in previous.indexed) {
        expect(width, lessThanOrEqualTo(widths[index]), reason: prefix);
      }
      previous = widths;
      frames++;
    }
    expect(frames, greaterThan(50));

    // Another table in the same place starts from its own content.
    await tester.pumpWidget(_app('Intro\n\n$_small'));
    expect(_columnWidths(tester)[1], lessThan(previous[1]));
  });
}
