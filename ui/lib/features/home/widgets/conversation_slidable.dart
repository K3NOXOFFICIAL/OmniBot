import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:ui/features/home/state/habitual_hand_controller.dart';
import 'package:ui/services/storage_service.dart';

class ConversationSlideAction {
  const ConversationSlideAction({
    required this.onPressed,
    required this.backgroundColor,
    required this.child,
    this.borderRadius = BorderRadius.zero,
  });

  final VoidCallback onPressed;
  final Color backgroundColor;
  final Widget child;
  final BorderRadius borderRadius;
}

class ConversationSlidable extends ConsumerStatefulWidget {
  const ConversationSlidable({
    super.key,
    required this.itemKey,
    required this.groupTag,
    required this.actions,
    required this.onDismissed,
    required this.child,
    this.isBusy = false,
    this.margin = EdgeInsets.zero,
    this.actionExtentRatioPerAction = 0.24,
    this.dismissThreshold,
    this.onFullSwipe,
    this.followHabitualHand = true,
    this.resetAfterFullSwipe = false,
    this.hintsAtActions = false,
  }) : assert(actions.length > 0, 'actions must not be empty');

  final String itemKey;
  final Object groupTag;
  final List<ConversationSlideAction> actions;
  final VoidCallback onDismissed;
  final Widget child;
  final bool isBusy;
  final EdgeInsetsGeometry margin;
  final double actionExtentRatioPerAction;
  final double? dismissThreshold;
  final VoidCallback? onFullSwipe;
  final bool followHabitualHand;
  final bool resetAfterFullSwipe;

  /// Lets the row lean aside once, ever, to show that actions lie behind it.
  final bool hintsAtActions;

  @override
  ConsumerState<ConversationSlidable> createState() =>
      _ConversationSlidableState();
}

class _ConversationSlidableState extends ConsumerState<ConversationSlidable> {
  int _dismissalGeneration = 0;

  void _handleDismissed() {
    // Search results may remain visible after archiving, and a failed action
    // may restore the row before the next frame. Neither can reuse a Slidable
    // controller whose dismissal has already collapsed the row.
    if (widget.resetAfterFullSwipe) {
      setState(() => _dismissalGeneration++);
    }
    (widget.onFullSwipe ?? widget.onDismissed)();
  }

  @override
  Widget build(BuildContext context) {
    final isLeftHanded =
        widget.followHabitualHand && ref.watch(habitualHandProvider).isLeft;
    final totalExtentRatio =
        (widget.actionExtentRatioPerAction * widget.actions.length)
            .clamp(0.0, 1.0)
            .toDouble();
    final resolvedDismissThreshold =
        widget.dismissThreshold ??
        (widget.actions.length > 1
            ? (totalExtentRatio + 0.16).clamp(0.0, 0.95).toDouble()
            : 0.4);
    final effectiveActions = isLeftHanded
        ? widget.actions.reversed.toList(growable: false)
        : widget.actions;
    final actionPane = ActionPane(
      motion: const BehindMotion(),
      extentRatio: totalExtentRatio,
      dismissible: DismissiblePane(
        dismissThreshold: resolvedDismissThreshold,
        closeOnCancel: true,
        motion: const InversedDrawerMotion(),
        onDismissed: _handleDismissed,
      ),
      children: effectiveActions
          .map(
            (action) => CustomSlidableAction(
              onPressed: (_) => action.onPressed(),
              backgroundColor: action.backgroundColor,
              borderRadius: isLeftHanded
                  ? _mirrorBorderRadius(action.borderRadius)
                  : action.borderRadius,
              padding: EdgeInsets.zero,
              child: action.child,
            ),
          )
          .toList(),
    );

    return Container(
      margin: widget.margin,
      child: IgnorePointer(
        ignoring: widget.isBusy,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: widget.isBusy ? 0.72 : 1,
          child: _SwipeHint(
            key: widget.resetAfterFullSwipe
                ? ValueKey((widget.itemKey, _dismissalGeneration))
                : ValueKey<String>(widget.itemKey),
            enabled: widget.hintsAtActions,
            toStart: !isLeftHanded,
            builder: (controller) => Slidable(
              key: ValueKey<String>(widget.itemKey),
              controller: controller,
              groupTag: widget.groupTag,
              closeOnScroll: true,
              startActionPane: isLeftHanded ? actionPane : null,
              endActionPane: isLeftHanded ? null : actionPane,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }

  BorderRadius _mirrorBorderRadius(BorderRadius radius) {
    return BorderRadius.only(
      topLeft: radius.topRight,
      topRight: radius.topLeft,
      bottomLeft: radius.bottomRight,
      bottomRight: radius.bottomLeft,
    );
  }
}

/// Leans the row over by its own controller, once ever.
class _SwipeHint extends StatefulWidget {
  const _SwipeHint({
    super.key,
    required this.enabled,
    required this.toStart,
    required this.builder,
  });

  final bool enabled;
  final bool toStart;
  final Widget Function(SlidableController? controller) builder;

  @override
  State<_SwipeHint> createState() => _SwipeHintState();
}

class _SwipeHintState extends State<_SwipeHint> with TickerProviderStateMixin {
  static const _shownKey = 'conversation_swipe_hint_shown';
  static const _reach = .16;

  // The wait is part of the motion rather than a timer, so that it stands
  // still while another page is shown.
  static final _lean = TweenSequence<double>([
    TweenSequenceItem(tween: ConstantTween(0), weight: 900),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.0,
        end: _reach,
      ).chain(CurveTween(curve: Curves.easeInOutCubic)),
      weight: 380,
    ),
    TweenSequenceItem(tween: ConstantTween(_reach), weight: 160),
    TweenSequenceItem(
      tween: Tween(
        begin: _reach,
        end: 0.0,
      ).chain(CurveTween(curve: Curves.easeInOutCubic)),
      weight: 460,
    ),
  ]);

  // Only a row that hints brings its own; the others leave it to Slidable.
  late final SlidableController? _row = widget.enabled
      ? SlidableController(this)
      : null;
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  )..addListener(_follow);
  double _shown = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_row != null &&
        !_motion.isAnimating &&
        !MediaQuery.disableAnimationsOf(context) &&
        StorageService.getBool(_shownKey, defaultValue: false) != true) {
      _motion.forward(from: 0);
    }
  }

  void _follow() {
    final row = _row!;
    // A finger that took the row over keeps it.
    if ((row.ratio.abs() - _shown).abs() > .01) {
      _motion.stop();
      return;
    }
    final lean = _lean.evaluate(_motion);
    if (_shown == 0 && lean > 0) {
      StorageService.setBool(_shownKey, true);
    }
    _shown = lean;
    row.ratio = widget.toStart ? -lean : lean;
  }

  @override
  void dispose() {
    _motion.dispose();
    _row?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_row);
}
