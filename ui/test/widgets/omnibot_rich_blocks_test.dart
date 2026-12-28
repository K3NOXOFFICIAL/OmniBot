import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/services/special_permission.dart';
import 'package:ui/widgets/omnibot_markdown_body.dart';
import 'package:ui/widgets/omnibot_rich_blocks.dart';

const _style = TextStyle(fontSize: 14, color: Color(0xFF222222));

Widget _app(
  String data, {
  bool streaming = false,
  bool reduceMotion = false,
  Widget? trailing,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Scaffold(
      body: SingleChildScrollView(
        child: OmnibotMarkdownBody(
          data: data,
          baseStyle: _style,
          streaming: streaming,
          trailingInline: trailing,
        ),
      ),
    ),
  ),
);

/// Shows every prefix of [source] and returns the text of each frame.
Future<List<String>> _stream(WidgetTester tester, String source) async {
  final frames = <String>[];
  for (var end = 1; end <= source.length; end++) {
    await tester.pumpWidget(_app(source.substring(0, end), streaming: true));
    expect(tester.takeException(), isNull, reason: source.substring(0, end));
    frames.add(
      tester
          .widgetList<RichText>(find.byType(RichText))
          .map((text) => text.text.toPlainText())
          .join('\n'),
    );
  }
  return frames;
}

void main() {
  for (final kind in OmnibotAlertKind.values) {
    testWidgets('${kind.name} alert streams without showing its marker', (
      tester,
    ) async {
      final frames = await _stream(
        tester,
        'Intro\n\n> [!${kind.name.toUpperCase()}]\n> Body with **bold**.\n\nEnd',
      );
      expect(frames.where((frame) => frame.contains('[!')), isEmpty);
      expect(find.byType(OmnibotAlertCard), findsOneWidget);
      expect(find.text(kind.label), findsOneWidget);
      expect(find.byIcon(kind.icon), findsOneWidget);
      expect(
        find.textContaining('Body with bold.', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('End', findRichText: true), findsOneWidget);
    });
  }

  testWidgets('an ordinary quote stays a quote', (tester) async {
    await tester.pumpWidget(_app('> [!OTHER]\n> text'));
    expect(find.byType(OmnibotAlertCard), findsNothing);
    expect(find.textContaining('[!OTHER]', findRichText: true), findsOneWidget);
  });

  testWidgets('details streams collapsed, keeps its state and opens', (
    tester,
  ) async {
    const source =
        'Intro\n\n<details>\n<summary>More <b>info</b></summary>\n\n'
        '- **one**\n\n```html\n</details>\n```\n\n> [!TIP]\n> nested\n\n'
        '</details>\n\nEnd';
    final frames = await _stream(tester, source);
    expect(
      frames.where((frame) => frame.contains(RegExp('<d|<s|</|summary'))),
      isEmpty,
    );
    expect(find.text('More info', findRichText: true), findsOneWidget);
    expect(find.text('End', findRichText: true), findsOneWidget);
    expect(find.byType(OmnibotAlertCard), findsNothing);

    await tester.tap(find.text('More info', findRichText: true));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(OmnibotAlertCard), findsOneWidget);
    // A finished html fence is a card that keeps its code behind a button.
    await tester.tap(find.text('Show code'));
    await tester.pump();
    expect(find.text('</details>'), findsOneWidget);

    await tester.pumpWidget(_app('$source grows', streaming: true));
    expect(find.byType(OmnibotAlertCard), findsOneWidget);
    await tester.tap(find.text('More info', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.byType(OmnibotAlertCard), findsNothing);
  });

  testWidgets('details honours open, nesting and text after the end tag', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        '<details open><summary>Outer</summary>\n\nA\n\n'
        '<details><summary>Inner</summary>B</details>\n\n</details> tail',
      ),
    );
    expect(find.byType(OmnibotDetailsSection), findsNWidgets(2));
    expect(find.text('A', findRichText: true), findsOneWidget);
    expect(find.text('B', findRichText: true), findsNothing);
    expect(find.textContaining('tail', findRichText: true), findsOneWidget);
  });

  testWidgets('details opens at once with reduced motion', (tester) async {
    await tester.pumpWidget(
      _app('<details><summary>T</summary>Body</details>', reduceMotion: true),
    );
    await tester.tap(find.text('T', findRichText: true));
    await tester.pump();
    expect(find.text('Body', findRichText: true).hitTestable(), findsOneWidget);
  });

  testWidgets('endless nesting is cut off without an exception', (
    tester,
  ) async {
    await tester.pumpWidget(_app('<details open>\n' * 200));
    expect(tester.takeException(), isNull);
    expect(
      find.byType(OmnibotDetailsSection).evaluate().length,
      lessThanOrEqualTo(7),
    );
  });

  testWidgets('code streams with its language and one copy button', (
    tester,
  ) async {
    await _stream(tester, 'Run\n\n```dart\nfinal a = 1;\n```\n\nEnd');
    expect(find.text('dart'), findsOneWidget);
    expect(find.text('final a = 1;'), findsOneWidget);
    expect(find.byTooltip('Copy code'), findsOneWidget);
  });

  testWidgets('a fence in a list stays in the list and has the header', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app('1. one\n\n   ```sh\n   ls\n   ```\n\n2. two'),
    );
    expect(find.byType(MarkdownBody), findsOneWidget);
    expect(find.text('sh'), findsOneWidget);
    expect(find.text('2.'), findsOneWidget);
  });

  testWidgets('a link target defined after a block still resolves', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app('See [docs][d].\n\n```\nx\n```\n\n[d]: https://example.com'),
    );
    expect(find.textContaining('[docs]', findRichText: true), findsNothing);
  });

  testWidgets('the trailing widget appears once', (tester) async {
    const trailing = Icon(Icons.timer);
    for (final data in ['A\n\n```\nx\n```\n\nB', 'A\n\n```\nx\n```']) {
      await tester.pumpWidget(_app(data, trailing: trailing));
      expect(find.byIcon(Icons.timer), findsOneWidget);
    }
  });

  testWidgets('finished blocks are not rebuilt while later text streams', (
    tester,
  ) async {
    const finished =
        'Intro\n\n```dart\na\n```\n\n> [!NOTE]\n> n\n\n'
        '<details open><summary>S</summary>d</details>\n\n'
        '| a | b |\n|---|---|\n| 1 | 2 |\n\n';
    await tester.pumpWidget(_app('${finished}T', streaming: true));
    final built = <Type, int>{};
    debugOnRebuildDirtyWidget = (element, _) => built.update(
      element.widget.runtimeType,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    const later = 'Text that keeps growing';
    for (var end = 2; end <= later.length; end++) {
      await tester.pumpWidget(
        _app(finished + later.substring(0, end), streaming: true),
      );
    }
    debugOnRebuildDirtyWidget = null;
    expect(built[OmnibotCodeBlock], isNull);
    expect(built[OmnibotAlertCard], isNull);
    expect(built[OmnibotDetailsSection], isNull);
    expect(built[Table], isNull);
    // Only the growing paragraph is a Markdown document that rebuilds.
    expect(built[MarkdownBody], later.length - 1);
  });

  testWidgets('a details word without its bracket keeps the reply', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app('<details are listed below\n\nImportant text\nmore'),
    );
    expect(find.byType(OmnibotDetailsSection), findsNothing);
    expect(
      find.textContaining('Important text', findRichText: true),
      findsOneWidget,
    );
  });

  test('a details tag can span lines', () {
    final block =
        parseOmnibotRichBlock(
              '<details\n  open><summary>T</summary>\nBody\n</details>\nafter'
                  .split('\n'),
              0,
            )!
            as OmnibotDetailsBlock;
    expect(block.initiallyOpen, isTrue);
    expect(block.summary, 'T');
    expect(block.body, 'Body');
    expect(block.nextLine, 4);
  });

  test('a long line that starts like a fence parses fast', () {
    final line = '```${'a' * 200000}`';
    final watch = Stopwatch()..start();
    expect(parseOmnibotRichBlock([line], 0), isNull);
    expect(watch.elapsedMilliseconds, lessThan(1000));
  });

  testWidgets('a streamed open details is open', (tester) async {
    await _stream(tester, '<details open>\n<summary>T</summary>\nBody');
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Body', findRichText: true).hitTestable(),
      findsOneWidget,
    );
  });

  test('a summary keeps text that looks like a tag', () {
    final block =
        parseOmnibotRichBlock([
              '<details><summary>List<String> and <b>bold</b></summary>',
              'x',
              '</details>',
            ], 0)!
            as OmnibotDetailsBlock;
    expect(block.summary, 'List<String> and <b>bold</b>');
  });

  testWidgets('the end of a stream shows the full nested text', (tester) async {
    const source = '> [!NOTE]\n> keep when a <b\n\nEnd';
    await _stream(tester, source);
    await tester.pumpWidget(_app(source));
    expect(
      find.textContaining('keep when a <b', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('a link in a summary uses the resource callback', (tester) async {
    // Loads the workspace paths; without a host it never answers.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      spePermission,
      (_) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        spePermission,
        null,
      ),
    );
    String? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OmnibotMarkdownBody(
            data:
                '<details><summary>[file](omnibot://workspace/a.txt)</summary>'
                '\nx\n</details>',
            baseStyle: _style,
            onResourceOpen: (_, metadata) async => opened = metadata.path,
          ),
        ),
      ),
    );
    await tester.tap(find.text('file', findRichText: true).last);
    await tester.pump();
    expect(opened, isNotNull);
  });
}
