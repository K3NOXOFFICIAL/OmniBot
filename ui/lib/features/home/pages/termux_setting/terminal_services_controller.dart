import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ui/services/special_permission.dart';

/// Holds the terminal services of the settings page, so they survive while the
/// section is scrolled out of the list.
class TerminalServicesController extends ChangeNotifier {
  TerminalServicesController({required this.waitUntilReady});

  /// Completes with false once the page is gone.
  final Future<bool> Function() waitUntilReady;

  List<EmbeddedTerminalAutoStartTask> tasks = const [];
  bool startAfterReboot = false;
  bool loading = true;
  bool busy = false;
  Object? error;
  int _request = 0;
  bool _polling = false;
  bool _disposed = false;

  EmbeddedTerminalAutoStartTask? taskById(String id) =>
      tasks.where((task) => task.id == id).firstOrNull;

  Future<void> refresh() async {
    if (!await waitUntilReady()) return;
    final request = ++_request;
    loading = true;
    error = null;
    _notify();
    EmbeddedTerminalAutoStartTaskList? list;
    Object? failure;
    try {
      list = await getEmbeddedTerminalAutoStartTasks();
    } catch (e) {
      failure = e;
    }
    if (!await waitUntilReady() || request != _request) return;
    _apply(list ?? const EmbeddedTerminalAutoStartTaskList(tasks: []));
    loading = false;
    error = failure;
    _notify();
  }

  /// Updates the states in the background. A failed poll keeps the last known
  /// states; [refresh] is the call that reports errors.
  Future<void> poll() async {
    if (loading || busy || _polling) return;
    _polling = true;
    final request = _request;
    try {
      final list = await getEmbeddedTerminalAutoStartTasks();
      if (_disposed || busy || request != _request) return;
      _apply(list);
      error = null;
      _notify();
    } catch (e) {
      debugPrint('Terminal service poll failed: $e');
    } finally {
      _polling = false;
    }
  }

  /// Runs one change at a time and reloads the services after it.
  Future<T> run<T>(Future<T> Function() action) async {
    busy = true;
    _notify();
    try {
      final result = await action();
      await refresh();
      return result;
    } finally {
      busy = false;
      _notify();
    }
  }

  void _apply(EmbeddedTerminalAutoStartTaskList list) {
    tasks = list.tasks;
    startAfterReboot = list.startAfterReboot;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Validation text arrives in the error's details, other errors in its message.
String terminalServiceErrorText(Object error, String fallback) {
  if (error is! PlatformException) return fallback;
  final details = error.details;
  if (details is String && details.trim().isNotEmpty) return details.trim();
  return error.message ?? fallback;
}
