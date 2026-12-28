import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/services/app_background_service.dart';
import 'package:ui/widgets/app_background_widgets.dart';
import 'package:ui/widgets/baked_wallpaper.dart';

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('baked_wallpaper'));
  tearDown(() => folder.deleteSync(recursive: true));

  AppBackgroundConfig config(String path, {double blur = 8}) =>
      AppBackgroundConfig(
        enabled: true,
        sourceType: AppBackgroundSourceType.local,
        localImagePath: path,
        remoteImageUrl: '',
        blurSigma: blur,
        frostOpacity: 0.2,
        brightness: 0.9,
        focalX: 0.4,
        focalY: -0.3,
        imageScale: 1.4,
      );

  final sceneKey = GlobalKey();
  Widget scene(AppBackgroundConfig config) => MaterialApp(
    home: RepaintBoundary(
      key: sceneKey,
      child: AppBackgroundLayer(
        config: config,
        fallbackColor: const Color(0xFF274060),
      ),
    ),
  );

  Future<String> wallpaper(WidgetTester tester) async {
    final path = '${folder.path}/wallpaper.png';
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final random = math.Random(4);
      for (var i = 0; i < 300; i++) {
        canvas.drawCircle(
          Offset(random.nextDouble() * 500, random.nextDouble() * 700),
          8 + random.nextDouble() * 40,
          Paint()..color = Color(0xFF000000 | random.nextInt(0xFFFFFF)),
        );
      }
      final image = await recorder.endRecording().toImage(500, 700);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(path).writeAsBytesSync(png!.buffer.asUint8List());
      image.dispose();
    });
    return path;
  }

  // The file is decoded, and the bake drawn, outside the fake clock.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(done(), isTrue);
  }

  bool pictureShows(WidgetTester tester) => tester
      .widgetList<RawImage>(find.byType(RawImage))
      .any((image) => image.image != null);

  // The blurs the engine runs on every frame of the page.
  int blurs(WidgetTester tester) =>
      tester.layers.whereType<BackdropFilterLayer>().length;

  Future<void> settle(WidgetTester tester) async {
    await until(tester, () => pictureShows(tester));
    await tester.pump(BakedWallpaper.settle);
    await until(tester, () => blurs(tester) == 0);
  }

  Future<List<int>> pixels(WidgetTester tester) async {
    final boundary =
        sceneKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(
        pixelRatio: tester.view.devicePixelRatio,
      );
      final data = await image.toByteData();
      image.dispose();
      return data!.buffer.asUint8List();
    });
    return bytes!;
  }

  testWidgets('blurs a still wallpaper once and shows the same pixels', (
    tester,
  ) async {
    await tester.pumpWidget(scene(config(await wallpaper(tester))));
    await until(tester, () => pictureShows(tester));
    expect(blurs(tester), 1);
    final live = await pixels(tester);

    await settle(tester);
    expect(blurs(tester), 0);
    final baked = await pixels(tester);

    var worst = 0;
    for (var i = 0; i < live.length; i++) {
      worst = math.max(worst, (live[i] - baked[i]).abs());
    }
    expect(live.toSet().length, greaterThan(50));
    expect(worst, lessThanOrEqualTo(1));
  });

  testWidgets('keeps its image over rebuilds and drops it for another look', (
    tester,
  ) async {
    final path = await wallpaper(tester);
    ui.Image shown() =>
        tester.widget<RawImage>(find.byType(RawImage)).image!;

    await tester.pumpWidget(scene(config(path)));
    await settle(tester);
    final first = shown();
    await tester.pumpWidget(scene(config(path)));
    await settle(tester);
    expect(identical(shown(), first), isTrue);

    // Never a stale image: the new look is live at once.
    await tester.pumpWidget(scene(config(path, blur: 16)));
    expect(blurs(tester), 1);
    await settle(tester);
    expect(blurs(tester), 0);
    expect(first.debugDisposed, isTrue);

    final second = shown();
    await tester.pumpWidget(const SizedBox());
    expect(second.debugDisposed, isTrue);
  });

  testWidgets('leaves an animated picture live', (tester) async {
    final still = await wallpaper(tester);
    final frames = (await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(
        File(still).readAsBytesSync(),
      );
      final frame = await codec.getNextFrame();
      return [frame.image, frame.image.clone()];
    }))!;
    final completer = _Frames();
    await tester.pumpWidget(
      MaterialApp(
        home: BakedWallpaper(
          image: _FramesProvider(completer),
          filterQuality: FilterQuality.low,
          alignment: Alignment.center,
          imageScale: 1,
          blurSigma: 8,
          base: const BoxDecoration(color: Color(0xFF274060)),
          masks: const [BoxDecoration(color: Color(0x22FFFFFF))],
          live: const Text('live'),
        ),
      ),
    );
    completer.show(frames[0]);
    await tester.pump();
    await tester.pump(BakedWallpaper.settle);
    await until(tester, () => find.text('live').evaluate().isEmpty);
    completer.show(frames[1]);
    await tester.pump();
    expect(find.text('live'), findsOneWidget);
  });
}

class _Frames extends ImageStreamCompleter {
  void show(ui.Image image) => setImage(ImageInfo(image: image));
}

class _FramesProvider extends ImageProvider<_FramesProvider> {
  const _FramesProvider(this.completer);

  final ImageStreamCompleter completer;

  @override
  Future<_FramesProvider> obtainKey(ImageConfiguration configuration) async =>
      this;

  @override
  ImageStreamCompleter loadImage(
    _FramesProvider key,
    ImageDecoderCallback decode,
  ) => completer;
}
