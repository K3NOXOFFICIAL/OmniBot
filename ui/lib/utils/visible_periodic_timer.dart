import 'dart:async';

import 'package:flutter/widgets.dart';

/// A periodic timer that runs only while the app is on screen.
///
/// Hiding the app stops the underlying timer, so nothing wakes the CPU in the
/// background. Showing it again calls [onShow] once (the periodic callback by
/// default) and restarts the period. `inactive` still counts as visible: the
/// app stays on screen in split screen or behind the notification shade.
class VisiblePeriodicTimer implements Timer {
  VisiblePeriodicTimer(this._interval, this._onTick, {VoidCallback? onShow})
    : _onShow = onShow {
    _lifecycle = AppLifecycleListener(onStateChange: _handleState);
    if (_isVisible(WidgetsBinding.instance.lifecycleState)) _start();
  }

  final Duration _interval;
  final void Function(Timer timer) _onTick;
  final VoidCallback? _onShow;
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  bool _cancelled = false;
  int _tick = 0;

  @override
  bool get isActive => !_cancelled;

  @override
  int get tick => _tick;

  @override
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _pause();
    _lifecycle.dispose();
  }

  // No state has arrived yet while the first frame is being built.
  static bool _isVisible(AppLifecycleState? state) =>
      state == null ||
      state == AppLifecycleState.resumed ||
      state == AppLifecycleState.inactive;

  void _handleState(AppLifecycleState state) {
    if (!_isVisible(state)) {
      _pause();
    } else if (_timer == null) {
      _resume();
    }
  }

  void _start() {
    _timer = Timer.periodic(_interval, (_) => _fire());
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
  }

  void _resume() {
    _start();
    final onShow = _onShow;
    if (onShow != null) {
      onShow();
    } else {
      _fire();
    }
  }

  void _fire() {
    _tick++;
    _onTick(this);
  }
}
