import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

typedef _Bake = ({
  ui.Image picture,
  double pictureScale,
  FilterQuality quality,
  Alignment alignment,
  double imageScale,
  double blurSigma,
  BoxDecoration base,
  List<BoxDecoration> masks,
  Size size,
  double devicePixelRatio,
});

/// Draws [live], a still wallpaper under a full-screen blur and its masks, from
/// one image of the result.
///
/// Impeller keeps no raster of a layer: a [BackdropFilter] over the wallpaper is
/// blurred again on every frame anything on the page changes. Until the image
/// for what is asked now exists, and for an animated picture, [live] shows.
class BakedWallpaper extends StatefulWidget {
  const BakedWallpaper({
    super.key,
    required this.image,
    required this.filterQuality,
    required this.alignment,
    required this.imageScale,
    required this.blurSigma,
    required this.base,
    required this.masks,
    required this.live,
  });

  final ImageProvider image;
  final FilterQuality filterQuality;
  final Alignment alignment;
  final double imageScale;
  final double blurSigma;

  /// Below the picture, inside the blur.
  final BoxDecoration base;

  /// Over the blur, from the bottom.
  final List<BoxDecoration> masks;
  final Widget live;

  /// How long everything stays as it is before it is baked: past the fade of a
  /// loaded picture, and not on each step of a slider or a pinch.
  static const settle = Duration(milliseconds: 600);

  @override
  State<BakedWallpaper> createState() => _BakedWallpaperState();
}

class _BakedWallpaperState extends State<BakedWallpaper> {
  late final _listener = ImageStreamListener(
    _handleImage,
    // The live picture shows its own error.
    onError: (_, _) {},
  );
  ImageStream? _stream;
  ImageInfo? _info;
  bool _animated = false;

  Timer? _timer;
  _Bake? _wanted;
  _Bake? _bakedFor;
  ui.Image? _baked;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(BakedWallpaper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.image != oldWidget.image) {
      _resolve();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _stream?.removeListener(_listener);
    _info?.dispose();
    _baked?.dispose();
    super.dispose();
  }

  void _resolve() {
    final stream = widget.image.resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) {
      return;
    }
    _stream?.removeListener(_listener);
    _info?.dispose();
    _info = null;
    _animated = false;
    _stream = stream..addListener(_listener);
  }

  void _handleImage(ImageInfo info, bool synchronous) {
    // The listener stays on a baked picture: a second frame shows that it moves.
    _animated = _info != null;
    _info?.dispose();
    _info = info;
    if (!synchronous) {
      setState(() {});
    }
  }

  void _want(_Bake wanted) {
    if (_matches(_wanted, wanted)) {
      return;
    }
    _wanted = wanted;
    _timer?.cancel();
    _timer = Timer(BakedWallpaper.settle, () => unawaited(_bake(wanted)));
  }

  Future<void> _bake(_Bake wanted) async {
    final ui.Image image;
    try {
      image = await _render(wanted);
    } catch (error) {
      debugPrint('Wallpaper stays live, its bake failed: $error');
      return;
    }
    if (!mounted || !identical(_wanted, wanted)) {
      image.dispose();
      return;
    }
    setState(() {
      _baked?.dispose();
      _baked = image;
      _bakedFor = wanted;
    });
  }

  @override
  Widget build(BuildContext context) {
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final info = _info;
        final size = constraints.biggest;
        if (info == null || _animated || size.isEmpty || !size.isFinite) {
          _timer?.cancel();
          _wanted = null;
          return widget.live;
        }
        final wanted = (
          picture: info.image,
          pictureScale: info.scale,
          quality: widget.filterQuality,
          alignment: widget.alignment,
          imageScale: widget.imageScale,
          blurSigma: widget.blurSigma,
          base: widget.base,
          masks: widget.masks,
          size: size,
          devicePixelRatio: devicePixelRatio,
        );
        _want(wanted);
        if (!_matches(_bakedFor, wanted)) {
          return widget.live;
        }
        return ClipRect(
          child: RawImage(
            image: _baked,
            scale: devicePixelRatio,
            fit: BoxFit.none,
            alignment: Alignment.topLeft,
            filterQuality: FilterQuality.low,
          ),
        );
      },
    );
  }
}

bool _matches(_Bake? a, _Bake b) =>
    a != null &&
    // Each listener is given a clone.
    a.picture.isCloneOf(b.picture) &&
    a.pictureScale == b.pictureScale &&
    a.quality == b.quality &&
    a.alignment == b.alignment &&
    a.imageScale == b.imageScale &&
    a.blurSigma == b.blurSigma &&
    a.base == b.base &&
    a.masks.length == b.masks.length &&
    a.masks.indexed.every((mask) => mask.$2 == b.masks[mask.$1]) &&
    a.size == b.size &&
    a.devicePixelRatio == b.devicePixelRatio;

/// The layers of the live wallpaper through the engine once, so that the image
/// holds the pixels it would show.
Future<ui.Image> _render(_Bake bake) async {
  final size = bake.size;
  final ratio = bake.devicePixelRatio;
  ui.Picture record(void Function(Canvas canvas) paint) {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder));
    return recorder.endRecording();
  }

  void decorate(Canvas canvas, BoxDecoration decoration) {
    final painter = decoration.createBoxPainter();
    painter.paint(canvas, Offset.zero, ImageConfiguration(size: size));
    painter.dispose();
  }

  final picture = record((canvas) {
    decorate(canvas, bake.base);
    final origin = bake.alignment.alongSize(size);
    canvas
      ..clipRect(Offset.zero & size)
      ..translate(origin.dx, origin.dy)
      ..scale(bake.imageScale)
      ..translate(-origin.dx, -origin.dy);
    paintImage(
      canvas: canvas,
      rect: Offset.zero & size,
      image: bake.picture,
      scale: bake.pictureScale,
      fit: BoxFit.cover,
      alignment: bake.alignment,
      filterQuality: bake.quality,
    );
  });
  final masks = record((canvas) {
    for (final mask in bake.masks) {
      decorate(canvas, mask);
    }
  });
  final builder = ui.SceneBuilder()
    ..pushTransform(Matrix4.diagonal3Values(ratio, ratio, 1).storage)
    ..addPicture(Offset.zero, picture)
    ..pushClipRect(Offset.zero & size)
    ..pushBackdropFilter(
      ui.ImageFilter.blur(sigmaX: bake.blurSigma, sigmaY: bake.blurSigma),
    )
    ..addPicture(Offset.zero, masks)
    ..pop()
    ..pop()
    ..pop();
  final scene = builder.build();
  try {
    return await scene.toImage(
      (size.width * ratio).ceil(),
      (size.height * ratio).ceil(),
    );
  } finally {
    scene.dispose();
    picture.dispose();
    masks.dispose();
  }
}
