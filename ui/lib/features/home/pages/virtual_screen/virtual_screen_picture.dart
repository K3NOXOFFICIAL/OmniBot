import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Maps a point in a box to display pixels. The picture is centred in the box
/// and keeps its aspect ratio, so the box can have empty bars. A point on a bar
/// gives null, or the nearest display pixel with [clamp].
@visibleForTesting
({int x, int y})? mapToDisplay({
  required Offset point,
  required Size box,
  required Size picture,
  required Size display,
  bool clamp = false,
}) {
  if (box.isEmpty || picture.isEmpty || display.isEmpty) return null;
  final fitted = applyBoxFit(BoxFit.contain, picture, box).destination;
  final rect = Alignment.center.inscribe(fitted, Offset.zero & box);
  if (!clamp && !rect.contains(point)) return null;
  int pixel(double offset, double extent, double pixels) =>
      (offset / extent * pixels).floor().clamp(0, pixels.toInt() - 1);
  return (
    x: pixel(point.dx - rect.left, rect.width, display.width),
    y: pixel(point.dy - rect.top, rect.height, display.height),
  );
}

/// The live picture. With [interactive], touches are sent as display pixels.
class VirtualScreenPicture extends StatefulWidget {
  const VirtualScreenPicture({
    super.key,
    required this.image,
    required this.pictureSize,
    required this.displaySize,
    required this.interactive,
    required this.semanticLabel,
    required this.onTap,
    required this.onSwipe,
  });

  final ImageProvider image;
  final Size pictureSize;
  final Size displaySize;
  final bool interactive;
  final String semanticLabel;
  final void Function(int x, int y, {required bool long}) onTap;
  final void Function(({int x, int y}) from, ({int x, int y}) to, Duration time)
  onSwipe;

  @override
  State<VirtualScreenPicture> createState() => _VirtualScreenPictureState();
}

class _VirtualScreenPictureState extends State<VirtualScreenPicture> {
  PointerDownEvent? _down;
  Timer? _longPress;

  ({int x, int y})? _map(Offset point, {bool clamp = false}) => mapToDisplay(
    point: point,
    box: context.size ?? Size.zero,
    picture: widget.pictureSize,
    display: widget.displaySize,
    clamp: clamp,
  );

  void _reset() {
    _longPress?.cancel();
    _longPress = null;
    _down = null;
  }

  void _onDown(PointerDownEvent event) {
    // A second finger is no tap or swipe.
    if (_down != null) return _reset();
    final start = _map(event.localPosition);
    if (start == null) return;
    _down = event;
    _longPress = Timer(kLongPressTimeout, () {
      _reset();
      widget.onTap(start.x, start.y, long: true);
    });
  }

  bool _moved(PointerEvent event) =>
      (event.localPosition - _down!.localPosition).distance > kTouchSlop;

  void _onMove(PointerMoveEvent event) {
    if (event.pointer == _down?.pointer && _moved(event)) _longPress?.cancel();
  }

  void _onUp(PointerUpEvent event) {
    final down = _down;
    if (down == null || event.pointer != down.pointer) return;
    // After a longer way back to the start, the timer is off: still a swipe.
    final swipe = _moved(event) || !(_longPress?.isActive ?? false);
    _reset();
    final from = _map(down.localPosition);
    if (from == null) return;
    if (!swipe) return widget.onTap(from.x, from.y, long: false);
    final to = _map(event.localPosition, clamp: true);
    if (to != null) widget.onSwipe(from, to, event.timeStamp - down.timeStamp);
  }

  @override
  void didUpdateWidget(VirtualScreenPicture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.interactive) _reset();
  }

  @override
  void dispose() {
    _reset();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final picture = SizedBox.expand(
      child: Image(
        image: widget.image,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        semanticLabel: widget.semanticLabel,
      ),
    );
    if (!widget.interactive) return picture;
    return RawGestureDetector(
      // Wins over the scrolling page, so a swipe goes to the display only.
      gestures: {
        EagerGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              EagerGestureRecognizer.new,
              (_) {},
            ),
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: (_) => _reset(),
        child: picture,
      ),
    );
  }
}
