import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/cards/agent_tool_summary_card.dart';
import 'package:ui/features/home/pages/command_overlay/widgets/message_bubble.dart';
import 'package:ui/models/chat_message_model.dart';

Future<String> _pngDataUrl(int width, int height) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(Colors.teal, BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return 'data:image/png;base64,${base64Encode(data!.buffer.asUint8List())}';
}

Future<ui.Image> _decodedTile(
  WidgetTester tester,
  int width,
  int height,
) async {
  final dataUrl = (await tester.runAsync(() => _pngDataUrl(width, height)))!;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MessageBubble(
          key: ValueKey('$width x $height'),
          message: ChatMessageModel(
            id: 'photo-$width',
            type: 1,
            user: 1,
            content: {
              'text': 'photo',
              'attachments': [
                {'name': 'a.png', 'isImage': true, 'dataUrl': dataUrl},
              ],
            },
          ),
        ),
      ),
    ),
  );
  final tile = find.descendant(
    of: find.byType(Hero),
    matching: find.byType(Image),
  );
  await tester.runAsync(
    () =>
        precacheImage(tester.widget<Image>(tile).image, tester.element(tile)),
  );
  await tester.pump();
  return tester
      .widget<RawImage>(
        find.descendant(of: tile, matching: find.byType(RawImage)),
      )
      .image!;
}

void main() {
  testWidgets('tool images decode once, near tile size, across rebuilds', (
    tester,
  ) async {
    final dataUrl = (await tester.runAsync(() => _pngDataUrl(2400, 1200)))!;
    Future<void> pumpCard(String summary) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AgentToolSummaryCard(
            cardData: {
              'cardId': 'shot',
              'status': 'running',
              'toolName': 'image_generation',
              'toolType': 'image',
              'summary': summary,
              'imageDataUrl': dataUrl,
            },
          ),
        ),
      ),
    );
    await pumpCard('a');
    final tile = find.descendant(
      of: find.byType(Hero),
      matching: find.byType(Image),
    );
    Future<Object> cacheKey() =>
        tester.widget<Image>(tile).image.obtainKey(ImageConfiguration.empty);
    await tester.runAsync(
      () =>
          precacheImage(tester.widget<Image>(tile).image, tester.element(tile)),
    );
    await tester.pump();
    final decoded = tester
        .widget<RawImage>(
          find.descendant(of: tile, matching: find.byType(RawImage)),
        )
        .image!;
    expect(decoded.width, lessThan(2400));
    expect(
      decoded.height,
      greaterThanOrEqualTo(136 * tester.view.devicePixelRatio),
    );

    final key = await cacheKey();
    await pumpCard('ab');
    expect(await cacheKey(), key, reason: 'a new key decodes and flashes');
    expect(imageCache.pendingImageCount, 0);
  });

  testWidgets('photo attachments decode near tile size, small ones unchanged', (
    tester,
  ) async {
    final photo = await _decodedTile(tester, 2400, 1200);
    final tilePixels = 84 * tester.view.devicePixelRatio;
    expect(math.max(photo.width, photo.height), lessThan(2400));
    expect(
      math.min(photo.width, photo.height),
      greaterThanOrEqualTo(tilePixels),
      reason: 'the cover-fitted short side must stay sharp',
    );
    expect(photo.width / photo.height, closeTo(2, 0.01));

    final small = await _decodedTile(tester, 40, 20);
    expect((small.width, small.height), (40, 20));
  });

  testWidgets('opening a photo shows its thumbnail until it is decoded', (
    tester,
  ) async {
    await _decodedTile(tester, 2400, 1200);
    await tester.tap(find.byType(Hero));

    // The full-size decode cannot finish while the test clock is faked.
    for (final elapsed in const [0, 100, 1000]) {
      await tester.pump();
      await tester.pump(Duration(milliseconds: elapsed));
      final visible = tester.widgetList<RawImage>(find.byType(RawImage));
      expect(visible, isNotEmpty);
      expect(visible.map((image) => image.image), everyElement(isNotNull));
    }
  });
}
