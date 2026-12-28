import 'package:flutter/widgets.dart';

class ChatDrawerGestureGate {
  ChatDrawerGestureGate._();

  static final Set<int> _activePointerIds = <int>{};

  static bool containsPointer(int pointer) =>
      _activePointerIds.contains(pointer);

  static void holdPointer(int pointer) {
    _activePointerIds.add(pointer);
  }

  static void releasePointer(int pointer) {
    _activePointerIds.remove(pointer);
  }
}

class ChatDrawerGestureGuard extends StatelessWidget {
  const ChatDrawerGestureGuard({
    super.key,
    required this.child,
    this.behavior = HitTestBehavior.translucent,
    this.enabled = true,
  });

  final Widget child;
  final HitTestBehavior behavior;

  /// False while [child] has nothing to scroll, so that a swipe on it opens the
  /// drawer as it does beside it.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: behavior,
      onPointerDown: (event) {
        if (enabled) ChatDrawerGestureGate.holdPointer(event.pointer);
      },
      onPointerUp: (event) {
        ChatDrawerGestureGate.releasePointer(event.pointer);
      },
      onPointerCancel: (event) {
        ChatDrawerGestureGate.releasePointer(event.pointer);
      },
      child: child,
    );
  }
}
