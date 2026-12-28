import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:ui/widgets/omnibot_markdown_body.dart';
import 'package:ui/widgets/omnibot_rich_blocks.dart';
import 'package:ui/widgets/omnibot_rich_embeds.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

const _svg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 20">'
    '<rect width="40" height="20" fill="red"/></svg>';
const _html =
    '<!DOCTYPE html><html><head><title>Sales &amp; costs</title></head>'
    '<body><p>Hi</p></body></html>';

Widget _app(String data, {bool streaming = false, Brightness? brightness}) =>
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Scaffold(
        body: SingleChildScrollView(
          child: OmnibotMarkdownBody(
            data: data,
            baseStyle: const TextStyle(fontSize: 14),
            streaming: streaming,
          ),
        ),
      ),
    );

String _fence(String language, String code) => '```$language\n$code\n```';

/// Lets the picture decode, which needs real asynchronous work.
Future<void> _decode(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

Future<void> _streamFence(
  WidgetTester tester,
  String language,
  String code,
  Finder embed,
) async {
  final open = 'Intro\n\n```$language\n$code\n';
  final source = '$open```\n\nEnd';
  for (var end = 1; end <= source.length; end++) {
    await tester.pumpWidget(_app(source.substring(0, end), streaming: true));
    expect(tester.takeException(), isNull, reason: source.substring(0, end));
    expect(
      embed,
      end < open.length + 3 ? findsNothing : findsOneWidget,
      reason: source.substring(0, end),
    );
  }
  await _decode(tester);
  expect(tester.takeException(), isNull);
  expect(embed, findsOneWidget);
  expect(find.byType(OmnibotCodeBlock), findsNothing);
  expect(find.text('End'), findsOneWidget);
}

void main() {
  testWidgets('svg streams as code and becomes a picture', (tester) async {
    await _streamFence(tester, 'svg', _svg, find.byType(SvgPicture));
  });

  testWidgets('html streams as code and becomes a card', (tester) async {
    await _streamFence(tester, 'html', _html, find.text('Open preview'));
    expect(find.text('Sales & costs'), findsOneWidget);
  });

  testWidgets('fences in a list become embeds once they are closed', (
    tester,
  ) async {
    const open =
        '- one\n\n  ```svg\n  $_svg\n  ```\n\n- two\n\n  ```html\n  <p>x</p>';
    await tester.pumpWidget(_app(open, streaming: true));
    await _decode(tester);
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.byType(OmnibotHtmlEmbed), findsNothing);
    expect(find.text('<p>x</p>'), findsOneWidget);
    await tester.pumpWidget(_app('$open\n  ```', streaming: true));
    expect(find.byType(OmnibotHtmlEmbed), findsOneWidget);
    expect(find.text('HTML preview'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  final unsafe = <String, String>{
    'broken': '<svg viewBox="0 0 4 4"><rect',
    'without a size': '<svg><rect width="1" height="1"/></svg>',
    'with a style sheet':
        '<svg viewBox="0 0 4 4"><style>.a{fill:red}</style>'
        '<rect class="a" width="4" height="4"/></svg>',
    'with multiplying references':
        '<svg viewBox="0 0 4 4">${'<use href="#a"/>' * 33}</svg>',
    'too long': '<svg viewBox="0 0 4 4">${' ' * 256 * 1024}</svg>',
  };
  unsafe.forEach((name, code) {
    testWidgets('an svg $name stays code', (tester) async {
      await tester.pumpWidget(_app(_fence('svg', code)));
      await _decode(tester);
      expect(find.byType(OmnibotCodeBlock), findsOneWidget);
      expect(find.byType(SvgPicture), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('an svg loads nothing from the network or files', (tester) async {
    final requests = <String>[];
    final previousHttp = HttpOverrides.current;
    HttpOverrides.global = _HttpRecorder(requests);
    IOOverrides.global = _FileRecorder(requests);
    addTearDown(() {
      HttpOverrides.global = previousHttp;
      IOOverrides.global = null;
    });
    await tester.pumpWidget(
      _app(
        _fence(
          'svg',
          '<svg viewBox="0 0 4 4" xmlns:xlink="http://www.w3.org/1999/xlink">'
              '<image width="4" height="4" href="https://example.com/a.png"/>'
              '<image width="4" height="4" xlink:href="file:///sdcard/a.png"/>'
              '<use href="https://example.com/a.svg#a"/>'
              '<rect width="4" height="4" fill="red"/></svg>',
        ),
      ),
    );
    await _decode(tester);
    HttpOverrides.global = previousHttp;
    IOOverrides.global = null;
    expect(requests, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tall svg is capped', (tester) async {
    await tester.pumpWidget(
      _app(_fence('svg', _svg.replaceFirst('0 0 40 20', '0 0 40 4000'))),
    );
    await _decode(tester);
    expect(tester.getSize(find.byType(SvgPicture)).height, 360);
  });

  testWidgets('a tap opens the svg with zoom and copy', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(_app(_fence('svg', _svg)));
    await _decode(tester);
    await tester.tap(find.byType(SvgPicture));
    await tester.pumpAndSettle();
    final viewer = find.byType(InteractiveViewer);
    expect(viewer, findsOneWidget);
    await tester.drag(viewer, const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(viewer, findsOneWidget, reason: 'panning must not close the sheet');
    await tester.tap(find.byTooltip('Copy source'));
    await tester.pump();
    expect(copied, _svg);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('html code can be shown and hidden', (tester) async {
    await tester.pumpWidget(_app(_fence('html', _html)));
    await tester.tap(find.text('Show code'));
    await tester.pump();
    expect(find.text(_html), findsOneWidget);
    await tester.tap(find.text('Hide code'));
    await tester.pump();
    expect(find.text(_html), findsNothing);
  });

  testWidgets('finished embeds are not rebuilt while later text streams', (
    tester,
  ) async {
    final finished = '${_fence('svg', _svg)}\n\n${_fence('html', _html)}\n\n';
    await tester.pumpWidget(_app('${finished}T', streaming: true));
    await _decode(tester);
    final built = <Type>[];
    debugOnRebuildDirtyWidget = (element, _) =>
        built.add(element.widget.runtimeType);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await tester.pumpWidget(_app('${finished}Text', streaming: true));
    debugOnRebuildDirtyWidget = null;
    expect(built, isNot(contains(OmnibotSvgEmbed)));
    expect(built, isNot(contains(OmnibotHtmlEmbed)));
  });

  group('html sandbox', () {
    late _Platform platform;

    Future<_Controller> open(
      WidgetTester tester,
      String html, {
      Brightness? brightness,
    }) async {
      platform = _Platform();
      final previous = WebViewPlatform.instance;
      WebViewPlatform.instance = platform;
      if (previous != null) {
        addTearDown(() => WebViewPlatform.instance = previous);
      }
      await tester.pumpWidget(
        _app(_fence('html', html), brightness: brightness),
      );
      expect(platform.controllers, isEmpty);
      await tester.tap(find.text('Open preview'));
      await tester.pumpAndSettle();
      return platform.controllers.single;
    }

    testWidgets('locks the page down before it loads', (tester) async {
      final controller = await open(tester, _html);
      expect(controller.modes, [JavaScriptMode.disabled]);
      expect(controller.fileAccess, isFalse);
      expect(controller.contentAccess, isFalse);
      expect(controller.channels, isEmpty);
      expect(controller.calls.last, 'load');
      expect(controller.calls.where((call) => call == 'load'), hasLength(1));
      expect(controller.baseUrl, isNull);
    });

    testWidgets('prevents every navigation', (tester) async {
      final controller = await open(tester, _html);
      for (final url in [
        'https://example.com',
        'about:blank',
        'data:text/html,x',
        'file:///sdcard/a.html',
        'content://media/1',
        'intent://x#Intent;end',
      ]) {
        for (final isMainFrame in [true, false]) {
          expect(
            await controller.delegate!.request!(
              NavigationRequest(url: url, isMainFrame: isMainFrame),
            ),
            NavigationDecision.prevent,
            reason: url,
          );
        }
      }
    });

    for (final html in [
      '<p>fragment</p>',
      _html,
      '<html><head><meta http-equiv="Content-Security-Policy" '
          'content="default-src *"></head><body>x</body></html>',
    ]) {
      testWidgets('puts the policy before $html', (tester) async {
        final document = (await open(tester, html)).document!;
        expect(
          document,
          startsWith(
            '<!DOCTYPE html><html><head>'
            '<meta http-equiv="Content-Security-Policy" content="'
            "default-src 'none'; style-src 'unsafe-inline'; img-src data:; "
            "font-src data:; form-action 'none'; base-uri 'none'\">",
          ),
        );
        expect(document, endsWith(html));
        // The head must still be open where the agent's text starts.
        final prefix = document.substring(0, document.length - html.length);
        expect(prefix, isNot(contains('</head>')));
        expect(prefix, isNot(contains('<body')));
      });
    }

    testWidgets('drops connection hints', (tester) async {
      final controller = await open(
        tester,
        '<LINK rel="preconnect" href="https://example.com"><p>x</p>',
      );
      expect(controller.document!.toLowerCase(), isNot(contains('<link')));
    });

    for (final brightness in Brightness.values) {
      testWidgets('follows the ${brightness.name} theme', (tester) async {
        final controller = await open(tester, _html, brightness: brightness);
        expect(
          controller.background,
          ThemeData(brightness: brightness).colorScheme.surface,
        );
        expect(
          controller.document,
          contains(':root{color-scheme:${brightness.name}}'),
        );
      });
    }
  });

  testWidgets('hostile svg and html neither hang nor fail the page', (
    tester,
  ) async {
    final nested = [
      '<g id="a0"><rect width="1" height="1"/></g>',
      for (var level = 1; level <= 4; level++)
        '<g id="a$level">${'<use href="#a${level - 1}"/>' * 3}</g>',
    ].join();
    final watch = Stopwatch()..start();
    for (final (language, code) in [
      ('svg', '<svg viewBox="0 0 4 4">$nested</svg>'),
      ('svg', '<svg viewBox="0 0 4 4"><g id="a"><use href="#a"/></g></svg>'),
      ('svg', '<svg ' * 40000),
      ('html', '<title>' * 40000),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OmnibotMarkdownBody(
                data: '```$language\n$code\n```',
                baseStyle: const TextStyle(fontSize: 14),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
  });
}

class _HttpRecorder extends HttpOverrides {
  _HttpRecorder(this.requests);

  final List<String> requests;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    requests.add('http');
    return super.createHttpClient(context);
  }
}

base class _FileRecorder extends IOOverrides {
  _FileRecorder(this.requests);

  final List<String> requests;

  @override
  File createFile(String path) {
    requests.add(path);
    return super.createFile(path);
  }
}

class _Platform extends WebViewPlatform {
  final controllers = <_Controller>[];

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) {
    final controller = _Controller();
    controllers.add(controller);
    return controller;
  }

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => _Delegate(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => _WebView(params);
}

/// Records the calls; any call that is not listed here fails the test.
class _Controller extends Fake
    with MockPlatformInterfaceMixin
    implements AndroidWebViewController {
  final calls = <String>[];
  final modes = <JavaScriptMode>[];
  final channels = <String>[];
  bool? fileAccess;
  bool? contentAccess;
  Color? background;
  _Delegate? delegate;
  String? document;
  String? baseUrl;

  @override
  Future<void> setJavaScriptMode(JavaScriptMode mode) async {
    calls.add('mode');
    modes.add(mode);
  }

  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams params) async =>
      channels.add(params.name);

  @override
  Future<void> setAllowFileAccess(bool allow) async {
    calls.add('file');
    fileAccess = allow;
  }

  @override
  Future<void> setAllowContentAccess(bool enabled) async {
    calls.add('content');
    contentAccess = enabled;
  }

  @override
  Future<void> setBackgroundColor(Color color) async => background = color;

  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async {
    calls.add('delegate');
    delegate = handler as _Delegate;
  }

  @override
  Future<void> loadHtmlString(String html, {String? baseUrl}) async {
    calls.add('load');
    document = html;
    this.baseUrl = baseUrl;
  }
}

class _Delegate extends PlatformNavigationDelegate {
  _Delegate(super.params) : super.implementation();

  NavigationRequestCallback? request;

  @override
  Future<void> setOnNavigationRequest(
    NavigationRequestCallback onNavigationRequest,
  ) async => request = onNavigationRequest;
}

class _WebView extends PlatformWebViewWidget {
  _WebView(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
