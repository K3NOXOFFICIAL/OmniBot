import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/widgets/omnibot_inline_html.dart';
import 'package:ui/widgets/omnibot_markdown_body.dart';

const _style = TextStyle(fontSize: 14, color: Color(0xFF222222));

Widget _app(
  String data, {
  bool streaming = false,
  Color color = const Color(0xFF222222),
  Widget? trailing,
  ValueChanged<String?>? onSelected,
}) {
  final body = OmnibotMarkdownBody(
    data: data,
    baseStyle: _style.copyWith(color: color),
    streaming: streaming,
    trailingInline: trailing,
  );
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: onSelected == null
            ? body
            : SelectionArea(
                onSelectionChanged: (content) => onSelected(content?.plainText),
                child: body,
              ),
      ),
    ),
  );
}

/// All visible text. Boxed inline content is its own text after its line.
String _shown(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((text) => text.text.toPlainText())
    .join('\n');

/// The resolved style of the span that shows exactly [text].
TextStyle _styleOf(WidgetTester tester, String text) {
  TextStyle? found;
  void visit(InlineSpan span, TextStyle inherited) {
    final style = inherited.merge(span.style);
    if (span is! TextSpan) return;
    if (span.text == text) found = style;
    for (final child in span.children ?? const <InlineSpan>[]) {
      visit(child, style);
    }
  }

  for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
    visit(rich.text, const TextStyle());
  }
  return found ?? (throw TestFailure('No span shows "$text"'));
}

Future<List<String>> _stream(WidgetTester tester, String source) async {
  final frames = <String>[];
  for (var end = 1; end <= source.length; end++) {
    await tester.pumpWidget(_app(source.substring(0, end), streaming: true));
    expect(tester.takeException(), isNull, reason: source.substring(0, end));
    frames.add(_shown(tester));
  }
  return frames;
}

void main() {
  for (final source in [
    '<div>Hello block</div>',
    '<div align="center">\nHello block\n</div>',
    '<script>\nHello block\n\nalert(1)\n</script>',
    '<!-- Hello block -->',
    '<custom-tag>\nHello block',
    '- item\n\n  <div>Hello block</div>',
    '> <div>Hello block</div>',
  ]) {
    testWidgets('block HTML stays visible as text: $source', (tester) async {
      await tester.pumpWidget(_app('Before\n\n$source\n\nAfter'));
      final shown = _shown(tester);
      for (final part in ['Before', 'Hello block', 'After']) {
        expect(shown, contains(part));
      }
      expect(shown, contains(RegExp(r'<(?:div|script|!--|custom-tag)')));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a script keeps every character and every line', (tester) async {
    const script = '<script>\nlet a = b*c*d; // `x` <b>y</b>\n</script>';
    await tester.pumpWidget(_app(script));
    expect(_shown(tester), contains(script));
  });

  testWidgets('the trailing widget follows block HTML', (tester) async {
    for (final source in ['<div>x</div>', '<!-- x -->']) {
      await tester.pumpWidget(
        _app(source, trailing: const Icon(Icons.timer)),
      );
      expect(find.byIcon(Icons.timer), findsOneWidget);
      expect(_shown(tester), isNot(contains('omnibot-trailing')));
    }
  });

  testWidgets('an unknown inline tag stays visible', (tester) async {
    await tester.pumpWidget(_app('a <font color="red">b</font> <img src=x> c'));
    expect(
      _shown(tester),
      contains('a <font color="red">b</font> <img src=x> c'),
    );
  });

  final checks = <String, bool Function(TextStyle)>{
    'b': (style) => style.fontWeight!.value >= 700,
    'strong': (style) => style.fontWeight!.value >= 700,
    'i': (style) => style.fontStyle == FontStyle.italic,
    'em': (style) => style.fontStyle == FontStyle.italic,
    's': (style) => style.decoration == TextDecoration.lineThrough,
    'del': (style) => style.decoration == TextDecoration.lineThrough,
    'u': (style) => style.decoration == TextDecoration.underline,
    'mark': (style) => style.backgroundColor != null,
    'kbd': (style) => style.fontFamily == 'monospace',
    'sub': (style) => style.fontSize! < 14,
    'sup': (style) => style.fontSize! < 14,
  };
  for (final MapEntry(key: tag, value: matches) in checks.entries) {
    for (final (place, source) in [
      ('prose', 'One <$tag>word</$tag> end.'),
      ('a table', '| A | B |\n|---|---|\n| x | One <$tag>word</$tag> end. |'),
    ]) {
      testWidgets('$tag streams styled in $place without its tag', (
        tester,
      ) async {
        final frames = await _stream(tester, source);
        expect(frames.where((frame) => frame.contains('<')), isEmpty);
        expect(matches(_styleOf(tester, 'word')), isTrue);
        await tester.pumpWidget(_app(source));
        expect(matches(_styleOf(tester, 'word')), isTrue);
      });
    }
  }

  testWidgets('br breaks the line in prose and in a table cell', (
    tester,
  ) async {
    for (final source in [
      'one<br>two<br/>three<BR />four',
      '| A |  B |\n|---|---|\n| x | one<br>two<br/>three<br />four |',
    ]) {
      final frames = await _stream(tester, source);
      expect(frames.where((frame) => frame.contains('<')), isEmpty);
      expect(_shown(tester), contains('one\ntwo\nthree\nfour'));
    }
  });

  testWidgets('tags nest with each other and with Markdown', (tester) async {
    await tester.pumpWidget(
      _app('<b>x <i>both</i></b> **<u>under</u>** <u>**deep**</u>'),
    );
    final both = _styleOf(tester, 'both');
    expect(both.fontWeight!.value, greaterThanOrEqualTo(700));
    expect(both.fontStyle, FontStyle.italic);
    for (final text in ['under', 'deep']) {
      final style = _styleOf(tester, text);
      expect(style.fontWeight!.value, greaterThanOrEqualTo(700));
      expect(style.decoration, TextDecoration.underline);
    }
  });

  testWidgets('code, escapes and unpaired tags show their tags', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app('`<b>a</b>` then \\<b>c</b> then <i>open\n\nNext </u> text'),
    );
    final shown = _shown(tester);
    expect(shown, contains('<b>a</b>'));
    expect(shown, contains('<b>c</b>'));
    expect(shown, contains('<i>open'));
    expect(shown, contains('Next </u> text'));
  });

  testWidgets('streaming leaves code and earlier items alone', (tester) async {
    for (final source in [
      'Run\n\n```html\n<b>x',
      'Run\n\n    <b>x',
      '- <b>one\n- two',
      '| <b>a | b |\n|---|---|\n| 1 | 2',
    ]) {
      await tester.pumpWidget(_app(source, streaming: true));
      expect(_shown(tester), contains('<b>'));
      expect(_shown(tester), isNot(contains('</b>')));
    }
  });

  testWidgets('an unfinished tag shows once the reply is final', (
    tester,
  ) async {
    await tester.pumpWidget(_app('x <b>bold', streaming: true));
    expect(_shown(tester), isNot(contains('<b>')));
    await tester.pumpWidget(_app('x <b>bold'));
    expect(_shown(tester), contains('x <b>bold'));
  });

  testWidgets('endless nesting is cut off without an exception', (
    tester,
  ) async {
    await tester.pumpWidget(_app('${'<b>' * 500}x${'</b>' * 500}'));
    expect(tester.takeException(), isNull);
    expect(_shown(tester), contains('x'));
  });

  testWidgets('a link inside a tag can be tapped', (tester) async {
    await tester.pumpWidget(_app('See<sup>[1](https://example.com)</sup>.'));
    expect(
      find.ancestor(
        of: find.text('1', findRichText: true),
        matching: find.byWidgetPredicate(
          (widget) => widget is GestureDetector && widget.onTap != null,
        ),
      ),
      findsWidgets,
    );
  });

  testWidgets('accents follow the chat text colour', (tester) async {
    final colors = <Color>{};
    for (final color in [const Color(0xFF111111), const Color(0xFFF5F5F5)]) {
      await tester.pumpWidget(_app('<mark>m</mark>', color: color));
      final style = _styleOf(tester, 'm');
      expect(style.color, color);
      colors.add(style.backgroundColor!);
    }
    expect(colors, hasLength(2));
  });

  testWidgets('a selection covers styled text and block HTML', (tester) async {
    String? selected;
    await tester.pumpWidget(
      _app(
        'A <u>under</u> <kbd>Ctrl</kbd> H<sub>2</sub>O\n\n<div>raw</div>',
        onSelected: (text) => selected = text,
      ),
    );
    tester
        .state<SelectableRegionState>(find.byType(SelectableRegion))
        .selectAll();
    await tester.pump();
    for (final part in ['under', 'Ctrl', '2', '<div>raw</div>']) {
      expect(selected, contains(part));
    }
  });

  test('a tag inside an attribute value does not break the stream', () {
    expect(() => omnibotCompleteStreamingHtml('<b a="<b x=">'), returnsNormally);
  });
}
