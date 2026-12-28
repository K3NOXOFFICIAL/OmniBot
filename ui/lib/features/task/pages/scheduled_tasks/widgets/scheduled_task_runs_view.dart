import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:ui/core/router/go_router_manager.dart';
import 'package:ui/l10n/legacy_text_localizer.dart';
import 'package:ui/models/conversation_model.dart';
import 'package:ui/models/conversation_thread_target.dart';
import 'package:ui/models/scheduled_task_run.dart';
import 'package:ui/services/scheduled_task_scheduler_service.dart';
import 'package:ui/theme/app_colors.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/widgets/omni_glass.dart';

String _text(String en, String zh) => LegacyTextLocalizer.isEnglish ? en : zh;

/// The last runs of one task, or of the finished one-time tasks.
class ScheduledTaskRunsView extends StatefulWidget {
  const ScheduledTaskRunsView({
    super.key,
    required this.title,
    required this.onOpenConversation,
    this.taskId,
  });

  final String title;

  /// Null shows the runs of the finished one-time tasks.
  final String? taskId;
  final ValueChanged<ConversationThreadTarget> onOpenConversation;

  static Future<void> show(
    BuildContext context, {
    required String title,
    String? taskId,
  }) => showOmniGlassCardSheet<void>(
    context: context,
    builder: (sheetContext) => ScheduledTaskRunsView(
      title: title,
      taskId: taskId,
      onOpenConversation: (target) {
        Navigator.pop(sheetContext);
        GoRouterManager.push(GoRouterManager.chatRoute, extra: target);
      },
    ),
  );

  @override
  State<ScheduledTaskRunsView> createState() => _ScheduledTaskRunsViewState();
}

class _ScheduledTaskRunsViewState extends State<ScheduledTaskRunsView> {
  late final Future<List<ScheduledTaskRun>> _runs =
      ScheduledTaskSchedulerService.listRuns(widget.taskId);

  @override
  Widget build(BuildContext context) {
    final palette = context.omniPalette;
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: FutureBuilder<List<ScheduledTaskRun>>(
                future: _runs,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _message(
                      _text('Could not load the runs', '无法加载运行记录'),
                    );
                  }
                  final runs = snapshot.data;
                  if (runs == null) {
                    return const SizedBox(
                      height: 80,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (runs.isEmpty) {
                    return _message(_text('No runs yet', '暂无运行记录'));
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: runs.length,
                    itemBuilder: (context, index) => _buildRun(runs[index]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _message(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, color: context.omniPalette.textSecondary),
    ),
  );

  Widget _buildRun(ScheduledTaskRun run) {
    final palette = context.omniPalette;
    final conversationId = run.conversationId;
    final endedAt = run.endedAt;
    final (label, color) = switch (run.outcome) {
      'completed' => (_text('Completed', '已完成'), palette.accentPrimary),
      'failed' => (_text('Failed', '失败'), AppColors.alertRed),
      'cancelled' => (_text('Cancelled', '已取消'), palette.textSecondary),
      'needs_approval' => (_text('Needs approval', '需要批准'), AppColors.alertRed),
      'interrupted' => (_text('Interrupted', '已中断'), palette.textSecondary),
      'skipped' => (
        _text('Skipped (already running)', '已跳过（任务正在运行）'),
        palette.textSecondary,
      ),
      _ => (_text('Running', '运行中'), palette.accentPrimary),
    };
    final detail = [
      _formatStart(run.startedAt),
      if (endedAt != null) _formatDuration(endedAt.difference(run.startedAt)),
    ].join('  ·  ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: conversationId == null
          ? null
          : () => widget.onOpenConversation(
              ConversationThreadTarget.existing(
                conversationId: conversationId,
                mode: ConversationMode.subagent,
              ),
            ),
      title: Text(
        widget.taskId == null ? '${run.title}  ·  $label' : label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ),
      subtitle: Text(
        run.error == null ? detail : '$detail\n${run.error}',
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: palette.textSecondary),
      ),
      trailing: conversationId == null
          ? null
          : Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: palette.textTertiary,
              semanticLabel: _text('Open conversation', '打开对话'),
            ),
    );
  }
}

String _formatStart(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)} '
      '${two(time.hour)}:${two(time.minute)}';
}

String _formatDuration(Duration duration) {
  // The clock may have been set back during the run.
  final seconds = duration.isNegative ? 0 : duration.inSeconds;
  if (seconds < 60) return _text('$seconds s', '$seconds 秒');
  final minutes = seconds ~/ 60;
  if (minutes < 60) {
    return _text(
      '$minutes min ${seconds % 60} s',
      '$minutes 分 ${seconds % 60} 秒',
    );
  }
  return _text(
    '${minutes ~/ 60} h ${minutes % 60} min',
    '${minutes ~/ 60} 小时 ${minutes % 60} 分',
  );
}
