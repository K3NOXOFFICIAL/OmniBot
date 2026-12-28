import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/features/home/pages/termux_setting/terminal_action.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/services/special_permission.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/flclash/liquid_glass.dart';
import 'package:ui/widgets/settings_ui.dart';

/// One terminal service with its state and the actions that fit the state.
class TerminalServiceTile extends StatelessWidget {
  const TerminalServiceTile({
    super.key,
    required this.task,
    required this.busy,
    required this.onToggle,
    required this.onStart,
    required this.onStop,
    required this.onRestart,
    required this.onEdit,
    required this.onDelete,
  });

  static const _failureLines = 4;

  final EmbeddedTerminalAutoStartTask task;
  final bool busy;
  final ValueChanged<bool> onToggle;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onRestart;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.omniPalette;
    final state = task.state;
    final workingDirectory = task.workingDirectory ?? '';
    final (stateLabel, stateTone) = switch (state) {
      EmbeddedTerminalServiceState.stopped => (
        l10n.serviceStateStopped,
        OmniStatusTone.neutral,
      ),
      EmbeddedTerminalServiceState.running => (
        l10n.alpineRunning,
        OmniStatusTone.success,
      ),
      EmbeddedTerminalServiceState.unhealthy => (
        l10n.serviceStateUnhealthy,
        OmniStatusTone.warning,
      ),
      EmbeddedTerminalServiceState.restarting => (
        l10n.serviceStateRestarting,
        OmniStatusTone.info,
      ),
      EmbeddedTerminalServiceState.gaveUp => (
        l10n.serviceStateGaveUp,
        OmniStatusTone.error,
      ),
    };
    final stopped = state == EmbeddedTerminalServiceState.stopped;
    final gaveUp = state == EmbeddedTerminalServiceState.gaveUp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.name,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OmniStatusTag(label: stateLabel, tone: stateTone),
                      if (task.restartCount > 0)
                        OmniStatusTag(
                          label: l10n.serviceRestartCount(task.restartCount),
                          tone: OmniStatusTone.neutral,
                        ),
                      OmniStatusTag(
                        label: task.enabled
                            ? l10n.alpineBootOnAppOpen
                            : l10n.alpineNotEnabled,
                        tone: OmniStatusTone.neutral,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            OmniSettingsSwitch(
              value: task.enabled,
              enabled: !busy,
              onToggle: onToggle,
            ),
          ],
        ),
        const SizedBox(height: 10),
        _box(
          context,
          border: palette.borderSubtle,
          children: [
            Text(
              task.command,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.6,
              ),
            ),
            if (workingDirectory.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                l10n.alpineWorkDirValue(workingDirectory),
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
        if (gaveUp) ...[const SizedBox(height: 10), _buildFailure(context)],
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Wrap(
                spacing: 4,
                children: [
                  if (stopped)
                    _action(LucideIcons.play, l10n.alpineStartNow, onStart),
                  if (!stopped && !gaveUp)
                    _action(LucideIcons.square, l10n.serviceStop, onStop),
                  if (!stopped)
                    _action(
                      LucideIcons.rotateCw,
                      l10n.serviceRestart,
                      onRestart,
                    ),
                ],
              ),
            ),
            _iconAction(LucideIcons.pencil, l10n.alpineEdit, onEdit),
            _iconAction(LucideIcons.trash2, context.trLegacy('删除'), onDelete),
          ],
        ),
      ],
    );
  }

  Widget _iconAction(IconData icon, String tooltip, VoidCallback onPressed) =>
      IconButton(
        tooltip: tooltip,
        onPressed: busy ? null : onPressed,
        icon: Icon(icon, size: 18),
      );

  Widget _action(IconData icon, String label, VoidCallback onPressed) =>
      TerminalAction(
        inline: true,
        onPressed: busy ? null : onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );

  Widget _buildFailure(BuildContext context) {
    final l10n = context.l10n;
    final palette = context.omniPalette;
    final exitCode = task.lastExitCode;
    final reason = task.lastHealthError.isNotEmpty
        ? task.lastHealthError
        : task.lastOutput;
    final lines = reason.split('\n');
    final tail = lines
        .skip(lines.length > _failureLines ? lines.length - _failureLines : 0)
        .join('\n');
    return _box(
      context,
      border: Theme.of(context).colorScheme.error.withValues(alpha: 0.4),
      children: [
        Text(
          exitCode == null
              ? l10n.serviceGaveUpDesc
              : '${l10n.serviceGaveUpDesc} ${l10n.serviceExitCode(exitCode)}',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            height: 1.5,
          ),
        ),
        if (tail.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            tail,
            maxLines: _failureLines * 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 11,
              height: 1.5,
            ),
          ),
        ],
      ],
    );
  }

  Widget _box(
    BuildContext context, {
    required Color border,
    required List<Widget> children,
  }) {
    final palette = context.omniPalette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: LiquidGlassScope.of(context)
            ? palette.textPrimary.withValues(alpha: 0.05)
            : palette.surfaceSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}
