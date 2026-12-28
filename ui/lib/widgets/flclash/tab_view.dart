// Selection, warp and kept-page gating adapted from FlClash
// lib/pages/home.dart (_HomePageView, slide branch)
// at 7fd417fb9a9a277c6a9339a8ac87f907df7c25f7. The spring, the finger drag and
// the paint-only strip are OmnibotApp's.
// GPL-3.0; see docs/third-party/flclash-NOTICE.md.
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:ui/widgets/flclash/page_activity.dart';

typedef FlClashTabBuilder = Widget Function(
  BuildContext context,
  int index,
  bool active,
);

/// Slides between kept tabs on one spring, by a selection or by the finger.
///
/// Moving only repaints the strip at another offset: no page is built or laid
/// out for it. Nonadjacent destinations lie next to each other for the slide,
/// so intervening pages are never opened. Retargeting keeps the visible pair in
/// place and its speed: it can reverse at any point, or continue to the latest
/// third destination on landing.
class FlClashTabView extends StatefulWidget {
  const FlClashTabView({
    super.key,
    required this.selectedIndex,
    required this.itemCount,
    required this.builder,
    this.scrollDirection = Axis.horizontal,
    this.onDragSelected,
    this.dragPosition,
  }) : assert(selectedIndex >= 0 && selectedIndex < itemCount);

  /// Critically damped: a page never swings past its place.
  static final spring = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 340),
  );

  final int selectedIndex;
  final int itemCount;
  final FlClashTabBuilder builder;
  final Axis scrollDirection;

  /// Lets a finger drag horizontal tabs, answering the one it lets go on.
  final ValueChanged<int>? onDragSelected;

  /// Where the finger holds the strip, in tabs; null while it holds none.
  final ValueNotifier<double?>? dragPosition;

  @override
  State<FlClashTabView> createState() => _FlClashTabViewState();
}

// Of a page: under half a physical pixel on a phone.
const _rest = Tolerance(distance: 3e-4, velocity: 2e-2);
// Pages a second past which a release turns the page however far it came.
const double _flingSpeed = .7;
// How far past the first and last page a drag can pull, in pages.
const double _overdrag = .32;

double _rubberBand(double past) =>
    _overdrag * (1 - 1 / (past.abs() * .55 / _overdrag + 1)) * past.sign;

class _FlClashTabViewState extends State<FlClashTabView>
    with SingleTickerProviderStateMixin {
  late final _activity = FlClashPageActivityController(
    selectedIndex: widget.selectedIndex,
  );
  late final AnimationController _position = AnimationController.unbounded(
    vsync: this,
    value: widget.selectedIndex.toDouble(),
  );
  late final _builtTabs = <int>{widget.selectedIndex};
  late final Map<Type, GestureRecognizerFactory> _gestures = {
    _TabDragRecognizer:
        GestureRecognizerFactoryWithHandlers<_TabDragRecognizer>(
          () => _TabDragRecognizer(debugOwner: this),
          (recognizer) => recognizer
            ..canMove = _canDrag
            ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
            ..onStart = _handleDragStart
            ..onUpdate = _handleDragUpdate
            ..onEnd = _handleDragEnd
            ..onCancel = _handleDragCancel,
        ),
  };

  /// The tab at each place of the strip, while a warp reorders them.
  List<int>? _order;
  ({int from, int to})? _flight;
  int? _toward;
  int _slide = 0;
  double? _finger;
  bool _reducedMotion = false;

  int _placeOf(int index) => _order?.indexOf(index) ?? index;
  int _tabAt(int place) => _order?[place] ?? place;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (reducedMotion != _reducedMotion) {
      _reducedMotion = reducedMotion;
      if (reducedMotion) {
        _jumpTo(widget.selectedIndex);
      }
    }
  }

  @override
  void didUpdateWidget(covariant FlClashTabView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollDirection != widget.scrollDirection) {
      // Settle the latest selection before changing axes, retaining the same
      // kept-alive owners.
      _jumpTo(widget.selectedIndex);
    } else if (oldWidget.selectedIndex != widget.selectedIndex) {
      _toPage(widget.selectedIndex);
    }
  }

  void _toPage(int index) {
    if (_reducedMotion) {
      _jumpTo(index);
      return;
    }
    final flight = _flight;
    if (flight == null) {
      _beginSlide(_position.value.round(), index);
      return;
    }
    _activity.update(selectedIndex: index, transitioning: true);
    // Never round and jump a moving page: both currently visible owners must
    // retain their fractional offset. A third destination is read from
    // selectedIndex on landing, so later taps replace or cancel that request.
    if (_finger == null &&
        (index == flight.from || index == flight.to) &&
        index != _toward) {
      _springTo(index);
    }
  }

  void _jumpTo(int index) {
    ++_slide;
    _releaseFinger();
    _flight = null;
    _toward = null;
    _order = null;
    _builtTabs.add(index);
    _position.value = index.toDouble();
    _activity.update(selectedIndex: index, transitioning: false);
  }

  void _beginSlide(int current, int index) {
    if (current == index) return;
    _flight = (from: current, to: index);
    _toward = index;
    _activity.update(selectedIndex: widget.selectedIndex, transitioning: true);
    // Same warp as FlClash / TabBarView: keep the existing child identities.
    if ((index - current).abs() > 1) {
      final adjacent = index > current ? index - 1 : index + 1;
      setState(() {
        _order = List.generate(widget.itemCount, (item) => item)
          ..[adjacent] = current
          ..[current] = adjacent;
      });
      _position.value = adjacent.toDouble();
    }
    if (_builtTabs.add(index)) {
      final preparation = ++_slide;
      developer.Timeline.instantSync(
        'FlClashTab.prepare',
        arguments: {'index': index},
      );
      // As DeferredPushRouteMixin prepares a pushed route, give only this
      // requested page one layout frame before starting its slide clock.
      // Other tabs that were never opened stay out of the strip.
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && preparation == _slide && _flight != null) {
          _springTo(index);
        }
      });
    } else {
      _springTo(index);
    }
  }

  Future<void> _springTo(int index, {double? velocity}) async {
    final slide = ++_slide;
    _toward = index;
    developer.Timeline.instantSync(
      'FlClashTab.slide',
      arguments: {'index': index},
    );
    final start = _position.value;
    final target = _placeOf(index).toDouble();
    final spring = FlClashTabView.spring;
    // Any faster toward the target, and the spring would carry a page past it.
    final limit =
        math.sqrt(spring.stiffness / spring.mass) * (target - start).abs();
    var speed = velocity ?? _position.velocity;
    if (speed * (target - start) > 0) {
      speed = clampDouble(speed, -limit, limit);
    }
    await _position
        .animateWith(
          SpringSimulation(
            spring,
            start,
            target,
            speed,
            tolerance: _rest,
            snapToEnd: true,
          ),
        )
        .orCancel
        .catchError((Object _) {}, test: (error) => error is TickerCanceled);
    if (!mounted || slide != _slide) return;
    _land(index);
  }

  void _land(int index) {
    setState(() {
      _order = null;
      _flight = null;
      _toward = null;
    });
    _position.value = index.toDouble();
    if (widget.selectedIndex != index) {
      _beginSlide(index, widget.selectedIndex);
    } else {
      _activity.update(selectedIndex: index, transitioning: false);
    }
  }

  double _toLogical(double value) =>
      Directionality.of(context) == TextDirection.rtl ? value : -value;

  double get _extent => context.size!.width;

  bool _canDrag() => widget.itemCount > 1;

  void _handleDragStart(DragStartDetails details) {
    ++_slide;
    _position.stop();
    _finger = _position.value;
    // A caught slide keeps its pair; a drag from rest finds its own.
    _flight ??= (from: widget.selectedIndex, to: widget.selectedIndex);
    _activity.update(selectedIndex: widget.selectedIndex, transitioning: true);
    _tellFinger();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final finger = _finger;
    if (finger == null) return;
    final flight = _flight!;
    final moved = finger + _toLogical(details.primaryDelta!) / _extent;
    _finger = moved;
    final warped = _order != null;
    final from = _placeOf(flight.from);
    final to = _placeOf(flight.to);
    final first = warped ? math.min(from, to) : 0;
    final last = warped ? math.max(from, to) : widget.itemCount - 1;
    final held = clampDouble(moved, first.toDouble(), last.toDouble());
    final position = held + _rubberBand(moved - held);
    if (!warped) {
      final rest = widget.selectedIndex;
      final beside = held > rest
          ? held.ceil()
          : held < rest
          ? held.floor()
          : rest;
      _flight = (from: held > rest ? beside - 1 : beside + 1, to: beside);
      if (beside == rest) _flight = (from: rest, to: rest);
      if (_builtTabs.add(beside)) setState(() {});
    }
    _position.value = position;
    _tellFinger();
  }

  void _tellFinger() {
    final flight = _flight!;
    final from = _placeOf(flight.from);
    // The pair of a warp lies closer together than its tabs in the dock.
    widget.dragPosition?.value = _order == null
        ? _position.value
        : flight.from +
              (_position.value - from) /
                  (_placeOf(flight.to) - from) *
                  (flight.to - flight.from);
  }

  void _handleDragEnd(DragEndDetails details) =>
      _letGo(_toLogical(details.primaryVelocity ?? 0) / _extent);

  void _handleDragCancel() => _letGo(0);

  void _letGo(double velocity) {
    if (_finger == null) return;
    final flight = _flight!;
    _releaseFinger();
    final position = _position.value;
    final from = _placeOf(flight.from);
    final to = _placeOf(flight.to);
    final low = math.min(from, to);
    final high = math.max(from, to);
    final place = switch (velocity) {
      > _flingSpeed => position.ceil(),
      < -_flingSpeed => position.floor(),
      _ => position.round(),
    }.clamp(low, high);
    final index = _tabAt(place);
    if (index != widget.selectedIndex) {
      HapticFeedback.selectionClick();
      widget.onDragSelected?.call(index);
    }
    if (!_reducedMotion) {
      _springTo(index, velocity: velocity);
    } else if (index == widget.selectedIndex) {
      _jumpTo(index);
    }
  }

  void _releaseFinger() {
    if (_finger == null) return;
    _finger = null;
    widget.dragPosition?.value = null;
  }

  @override
  void dispose() {
    _position.dispose();
    _activity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strip = _TabStrip(
      position: _position,
      axis: widget.scrollDirection,
      textDirection: Directionality.of(context),
      places: [
        for (var index = 0; index < widget.itemCount; index++)
          if (_builtTabs.contains(index)) _placeOf(index),
      ],
      children: [
        for (var index = 0; index < widget.itemCount; index++)
          if (_builtTabs.contains(index))
            _KeptTab(
              key: ValueKey(index),
              index: index,
              builder: widget.builder,
            ),
      ],
    );
    return _TabSelection(
      selectedIndex: widget.selectedIndex,
      activity: _activity,
      child: RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        gestures:
            widget.onDragSelected == null ||
                widget.scrollDirection == Axis.vertical
            ? const {}
            : _gestures,
        child: strip,
      ),
    );
  }
}

/// Deeper horizontal gestures, as a row's swipe actions or a wide table, are
/// asked first and keep the drag.
class _TabDragRecognizer extends HorizontalDragGestureRecognizer {
  _TabDragRecognizer({super.debugOwner})
    : super(
        supportedDevices: const {
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
        },
      ) {
    // Alone in the arena, it would win by default and start at once.
    onlyAcceptDragOnThreshold = true;
  }

  ValueGetter<bool>? canMove;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      (canMove?.call() ?? false) && super.isPointerAllowed(event);
}

/// Lays the opened tabs out once, each as large as the strip, and paints the
/// one or two that show at [position].
class _TabStrip extends MultiChildRenderObjectWidget {
  const _TabStrip({
    required this.position,
    required this.axis,
    required this.textDirection,
    required this.places,
    required super.children,
  });

  final Animation<double> position;
  final Axis axis;
  final TextDirection textDirection;
  final List<int> places;

  @override
  MultiChildRenderObjectElement createElement() => _TabStripElement(this);

  @override
  _RenderTabStrip createRenderObject(BuildContext context) => _RenderTabStrip(
    position: position,
    axis: axis,
    textDirection: textDirection,
    places: places,
    devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderTabStrip renderObject) {
    renderObject
      ..position = position
      ..axis = axis
      ..textDirection = textDirection
      ..places = places
      ..devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
  }
}

class _TabStripElement extends MultiChildRenderObjectElement {
  _TabStripElement(super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final strip = renderObject as _RenderTabStrip;
    for (final child in children) {
      if (strip.paintsChild(child.renderObject! as RenderBox)) visitor(child);
    }
  }
}

class _TabParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderTabStrip extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TabParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TabParentData> {
  _RenderTabStrip({
    required Animation<double> position,
    required Axis axis,
    required TextDirection textDirection,
    required List<int> places,
    required double devicePixelRatio,
  }) : _position = position,
       _axis = axis,
       _textDirection = textDirection,
       _places = places,
       _devicePixelRatio = devicePixelRatio;

  Animation<double> _position;
  set position(Animation<double> value) {
    if (value == _position) return;
    if (attached) {
      _position.removeListener(_moved);
      value.addListener(_moved);
    }
    _position = value;
    _moved();
  }

  Axis _axis;
  set axis(Axis value) {
    if (value == _axis) return;
    _axis = value;
    _moved();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    _moved();
  }

  List<int> _places;
  set places(List<int> value) {
    if (listEquals(value, _places)) return;
    _places = value;
    _moved();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    _moved();
  }

  var _shown = <RenderBox>{};

  void _moved() {
    if (!hasSize) return;
    _arrange();
    markNeedsPaint();
  }

  /// Whole physical pixels, so that text keeps its raster as it moves.
  void _arrange() {
    final horizontal = _axis == Axis.horizontal;
    final extent = horizontal ? size.width : size.height;
    final reversed = horizontal && _textDirection == TextDirection.rtl;
    final shift =
        (_position.value * extent * _devicePixelRatio).roundToDouble() /
        _devicePixelRatio;
    final shown = <RenderBox>{};
    var child = firstChild;
    for (final place in _places) {
      if (child == null) break;
      final start = place * extent - shift;
      final offset = reversed ? -start : start;
      final data = child.parentData! as _TabParentData;
      data.offset = horizontal ? Offset(offset, 0) : Offset(0, offset);
      if (start.abs() < extent) shown.add(child);
      child = data.nextSibling;
    }
    if (!setEquals(shown, _shown)) {
      _shown = shown;
      markNeedsSemanticsUpdate();
    }
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TabParentData) {
      child.parentData = _TabParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position.addListener(_moved);
  }

  @override
  void detach() {
    _position.removeListener(_moved);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final page = BoxConstraints.tight(size);
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(page);
    }
    _arrange();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) {
        for (var child = firstChild; child != null; child = childAfter(child)) {
          if (_shown.contains(child)) {
            final data = child.parentData! as _TabParentData;
            context.paintChild(child, offset + data.offset);
          }
        }
      },
      clipBehavior: _shown.length > 1 || _past ? Clip.hardEdge : Clip.none,
      oldLayer: _clip.layer,
    );
  }

  final _clip = LayerHandle<ClipRectLayer>();

  bool get _past => _position.value != _position.value.roundToDouble();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  bool paintsChild(RenderBox child) => _shown.contains(child);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      _shown.forEach(visitor);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _shown) {
      final data = child.parentData! as _TabParentData;
      if (result.addWithPaintOffset(
        offset: data.offset,
        position: position,
        hitTest: (result, position) =>
            child.hitTest(result, position: position),
      )) {
        return true;
      }
    }
    return false;
  }
}

class _TabSelection extends InheritedWidget {
  const _TabSelection({
    required this.selectedIndex,
    required this.activity,
    required super.child,
  });
  final int selectedIndex;
  final FlClashPageActivityController activity;

  @override
  bool updateShouldNotify(_TabSelection oldWidget) =>
      selectedIndex != oldWidget.selectedIndex;
}

class _KeptTab extends StatefulWidget {
  const _KeptTab({super.key, required this.index, required this.builder});
  final int index;
  final FlClashTabBuilder builder;

  @override
  State<_KeptTab> createState() => _KeptTabState();
}

class _KeptTabState extends State<_KeptTab> {
  // A selection reaches every tab, but only two change, and building even
  // those would delay the first frame of the slide. The page learns of it on
  // landing; focus, tickers and pointers below follow at once.
  Widget? _page;
  bool? _pageActive;
  FlClashPageActivityController? _activity;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final activity = context
        .dependOnInheritedWidgetOfExactType<_TabSelection>()!
        .activity;
    if (activity != _activity) {
      _activity?.removeListener(_handleActivity);
      _activity = activity..addListener(_handleActivity);
    }
  }

  void _handleActivity() {
    final activity = _activity!;
    if (mounted &&
        !activity.transitioning &&
        _pageActive != (activity.selectedIndex == widget.index)) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _activity?.removeListener(_handleActivity);
    super.dispose();
  }

  @override
  void didUpdateWidget(_KeptTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.builder != widget.builder ||
        oldWidget.index != widget.index) {
      _page = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Kept children also depend on this scope, so leaving a tab really
    // disables its focus, tickers and PopScopes even when it is offscreen.
    final selection = context
        .dependOnInheritedWidgetOfExactType<_TabSelection>()!;
    final active = selection.selectedIndex == widget.index;
    if (_page == null ||
        (_pageActive != active && !selection.activity.transitioning)) {
      _page = widget.builder(context, widget.index, active);
      _pageActive = active;
    }
    return FlClashPageActivityScope(
      controller: selection.activity,
      index: widget.index,
      isActive: active,
      child: TickerMode(
        enabled: active,
        child: HeroMode(
          enabled: active,
          child: ExcludeFocus(
            excluding: !active,
            child: ExcludeSemantics(
              excluding: !active,
              child: IgnorePointer(
                ignoring: !active,
                child: RepaintBoundary(child: _page),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
