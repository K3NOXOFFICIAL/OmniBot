import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/features/home/pages/termux_setting/terminal_action.dart';
import 'package:ui/features/home/pages/termux_setting/terminal_service_dialog.dart';
import 'package:ui/features/home/pages/termux_setting/terminal_service_tile.dart';
import 'package:ui/features/home/pages/termux_setting/terminal_services_controller.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/special_permission.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/utils/ui.dart';
import 'package:ui/widgets/flclash/page_activity.dart';
import 'package:ui/widgets/omni_glass.dart';
import 'package:ui/widgets/settings_ui.dart';

/// Lists the terminal services and lets the user create, edit and control them.
class TerminalServicesSection extends StatefulWidget {
  const TerminalServicesSection({
    super.key,
    required this.controller,
    required this.errorBuilder,
  });

  static const pollInterval = Duration(seconds: 5);

  final TerminalServicesController controller;
  final Widget Function(String message) errorBuilder;

  @override
  State<TerminalServicesSection> createState() =>
      _TerminalServicesSectionState();
}

class _TerminalServicesSectionState extends State<TerminalServicesSection>
    with WidgetsBindingObserver {
  Timer? _pollTimer;
  bool _visible = false;

  TerminalServicesController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tickers are off below an opaque route.
    _visible =
        TickerMode.valuesOf(context).enabled &&
        FlClashPageActivityScope.isActiveOf(context);
    _updatePolling(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _updatePolling(state);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    super.dispose();
  }

  void _updatePolling(AppLifecycleState? state) {
    final resumed = state == null || state == AppLifecycleState.resumed;
    if (!_visible || !resumed) {
      _pollTimer?.cancel();
      _pollTimer = null;
      return;
    }
    if (_pollTimer != null) return;
    unawaited(_controller.poll());
    _pollTimer = Timer.periodic(
      TerminalServicesSection.pollInterval,
      (_) => unawaited(_controller.poll()),
    );
  }

  /// Returns whether [action] succeeded. Its result is shown as a toast.
  Future<bool> _perform(
    Future<String?> Function() action, {
    required String failure,
  }) async {
    if (_controller.busy) return false;
    try {
      final message = await _controller.run(action);
      if (message != null) showToast(message);
      return true;
    } catch (e) {
      showToast(terminalServiceErrorText(e, failure), type: ToastType.error);
      return false;
    }
  }

  Future<void> _openDialog({EmbeddedTerminalAutoStartTask? task}) async {
    final l10n = context.l10n;
    TerminalServiceForm? savedForm;
    Future<bool> save(TerminalServiceForm form) async {
      final saved = await _perform(() async {
        await saveEmbeddedTerminalAutoStartTask(
          id: task?.id,
          name: form.name,
          command: form.command,
          workingDirectory: form.workingDirectory,
          enabled: form.enabled,
          settings: form.settings,
        );
        return task == null
            ? l10n.alpineBootTaskAdded
            : l10n.alpineBootTaskUpdated;
      }, failure: l10n.alpineBootTaskSaveFailed);
      if (saved) savedForm = form;
      return saved;
    }

    await showOmniGlassCardSheet<void>(
      context: context,
      builder: (_) => TerminalServiceDialog(task: task, onSave: save),
    );
    if (task == null || !(savedForm?.startChanged ?? false) || !mounted) return;
    final current = _controller.taskById(task.id);
    if (current == null || !current.state.isRunning) return;
    final restart = await AppDialog.confirm(
      context,
      title: l10n.serviceRestartNowTitle,
      content: l10n.serviceRestartNowDesc(current.name),
      cancelText: l10n.serviceRestartLater,
      confirmText: l10n.serviceRestart,
    );
    if (restart == true) await _restart(current);
  }

  Future<void> _toggle(EmbeddedTerminalAutoStartTask task, bool enabled) {
    final l10n = context.l10n;
    return _perform(() async {
      await saveEmbeddedTerminalAutoStartTask(
        id: task.id,
        name: task.name,
        command: task.command,
        workingDirectory: task.workingDirectory,
        enabled: enabled,
      );
      return enabled ? l10n.alpineBootEnabled : l10n.alpineBootDisabled;
    }, failure: l10n.alpineBootTaskUpdateFailed);
  }

  Future<void> _delete(EmbeddedTerminalAutoStartTask task) async {
    final l10n = context.l10n;
    final confirmed = await AppDialog.confirm(
      context,
      title: l10n.alpineDeleteBootTask,
      content: l10n.alpineDeleteBootTaskMsg(task.name),
      cancelText: context.trLegacy('取消'),
      confirmText: context.trLegacy('删除'),
    );
    if (confirmed != true) return;
    await _perform(() async {
      await deleteEmbeddedTerminalAutoStartTask(task.id);
      return l10n.alpineBootTaskDeleted;
    }, failure: l10n.alpineBootTaskDeleteFailed);
  }

  Future<void> _start(EmbeddedTerminalAutoStartTask task) {
    final l10n = context.l10n;
    return _perform(() async {
      final result = await runEmbeddedTerminalAutoStartTask(task.id);
      return result.message.isNotEmpty
          ? result.message
          : l10n.alpineCommandSent;
    }, failure: l10n.alpineStartFailed);
  }

  Future<void> _stop(EmbeddedTerminalAutoStartTask task) => _perform(() async {
    await stopEmbeddedTerminalAutoStartTask(task.id);
    return null;
  }, failure: context.l10n.serviceStopFailed);

  Future<void> _restart(EmbeddedTerminalAutoStartTask task) =>
      _perform(() async {
        await restartEmbeddedTerminalAutoStartTask(task.id);
        return null;
      }, failure: context.l10n.serviceRestartFailed);

  Future<void> _setStartAfterReboot(bool enabled) => _perform(() async {
    await setEmbeddedTerminalStartAfterReboot(enabled);
    return null;
  }, failure: context.l10n.serviceStartAfterRebootFailed);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final l10n = context.l10n;
      final palette = context.omniPalette;
      final busy = _controller.busy;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.alpineBootTasksDesc,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TerminalAction(
                  onPressed: busy ? null : _openDialog,
                  icon: const Icon(LucideIcons.plus),
                  label: Text(l10n.alpineAddTask),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TerminalAction(
                  onPressed: busy ? null : () => openNativeTerminal(),
                  icon: const Icon(LucideIcons.squareTerminal),
                  label: Text(l10n.alpineOpenTerminal),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ..._buildServices(context),
        ],
      );
    },
  );

  List<Widget> _buildServices(BuildContext context) {
    final l10n = context.l10n;
    final tasks = _controller.tasks;
    final busy = _controller.busy;
    final error = _controller.error;
    if (error != null) {
      return [
        widget.errorBuilder(
          terminalServiceErrorText(error, l10n.alpineBootTasksLoadFailed),
        ),
      ];
    }
    if (tasks.isEmpty) {
      return [
        if (_controller.loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              l10n.alpineNoTasksDesc,
              style: TextStyle(
                color: context.omniPalette.textTertiary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
      ];
    }
    return [
      for (final task in tasks) ...[
        TerminalServiceTile(
          key: ValueKey('terminal-service-${task.id}'),
          task: task,
          busy: busy,
          onToggle: (enabled) => _toggle(task, enabled),
          onStart: () => _start(task),
          onStop: () => _stop(task),
          onRestart: () => _restart(task),
          onEdit: () => _openDialog(task: task),
          onDelete: () => _delete(task),
        ),
        const Divider(height: 20, thickness: 0.6),
      ],
      OmniSettingsTile(
        padding: const EdgeInsets.only(top: 4),
        title: l10n.serviceStartAfterReboot,
        subtitle: l10n.serviceStartAfterRebootDesc,
        translateText: false,
        trailing: OmniSettingsSwitch(
          value: _controller.startAfterReboot,
          enabled: !busy,
          onToggle: _setStartAfterReboot,
        ),
      ),
    ];
  }
}
