import 'package:flutter/material.dart';
import 'package:ui/widgets/omni_segmented_slider.dart';
import 'package:ui/widgets/omni_glass.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:ui/models/scheduled_task.dart';
import 'package:ui/services/agent_runtime_service.dart';
import 'package:ui/services/scheduled_task_scheduler_service.dart';
import 'package:ui/theme/theme_context.dart';
import 'package:ui/l10n/l10n.dart';
import 'package:ui/l10n/legacy_text_localizer.dart';
import 'package:ui/widgets/settings_ui.dart';
import 'package:ui/widgets/settings_detail_sheet.dart';
import 'package:ui/widgets/omni_circle_button.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum _RepeatMode { time, weekdays, interval, cron }

/// 定时任务配置底部弹窗
class ScheduleTaskSheet extends StatefulWidget {
  /// 现有的定时任务（用于编辑）；为空时创建新任务
  final ScheduledTask? existingTask;

  const ScheduleTaskSheet({super.key, this.existingTask});

  @override
  State<ScheduleTaskSheet> createState() => _ScheduleTaskSheetState();

  /// 显示定时任务配置弹窗
  static Future<ScheduledTask?> show({
    required BuildContext context,
    ScheduledTask? existingTask,
  }) {
    return showSettingsDetailSheet<ScheduledTask>(
      context: context,
      isScrollControlled: true,
      builder: (context) => ScheduleTaskSheet(existingTask: existingTask),
    );
  }
}

class _ScheduleTaskSheetState extends State<ScheduleTaskSheet> {
  /// 当前选择的标签页索引 (0: 固定时间, 1: 倒计时)
  int _selectedTabIndex = 0;

  /// 是否每日重复
  bool _repeatDaily = false;

  /// 固定时间
  TimeOfDay _selectedTime = TimeOfDay.now();

  /// 现有任务指定的日期（仅当固定时间带日期时有值）
  DateTime? _fixedDate;

  /// 倒计时分钟数
  int _countdownMinutes = 30;

  /// 执行特权操作前是否询问；用户未切换时保持原值（可能为 null）
  bool? _askBeforePrivilegedActions;

  _RepeatMode _repeatMode = _RepeatMode.time;
  final _intervalController = TextEditingController(text: '60');
  final _cronController = TextEditingController(text: '0 9 * * 1');

  /// Next runs of the recurrence on screen; null while it is not validated.
  List<DateTime>? _preview;
  String? _previewError;
  int _previewRequest = 0;

  /// Empty means the default Agent or model.
  String _agentId = '';
  String _model = '';
  List<AcpAgentProfile> _agents = const [];
  List<String> _models = const [];

  final _titleController = TextEditingController();
  final _promptController = TextEditingController();

  /// PageController for tab switching
  late PageController _pageController;

  @override
  void initState() {
    super.initState();

    final task =
        widget.existingTask ??
        ScheduledTask(
          id: '',
          title: '',
          type: ScheduledTaskType.fixedTime,
          createdAt: 0,
          // Like Agent-created tasks, a new task asks until the user opts out.
          askBeforePrivilegedActions: true,
        );
    _selectedTabIndex = task.type == ScheduledTaskType.fixedTime ? 0 : 1;
    _repeatDaily = task.repeatDaily;
    _askBeforePrivilegedActions = task.askBeforePrivilegedActions;
    _titleController.text = task.title;
    _promptController.text = task.subagentPrompt ?? '';

    if (task.type == ScheduledTaskType.fixedTime) {
      final parsed = ScheduledTask.parseFixedTime(task.fixedTime);
      if (parsed != null) {
        _selectedTime = TimeOfDay.fromDateTime(parsed.at);
        if (parsed.hasDate) _fixedDate = parsed.at;
      }
    } else if (task.type == ScheduledTaskType.countdown) {
      _countdownMinutes = task.countdownMinutes ?? 30;
    }

    final weekday = ScheduledTask.weekdayTime(task.recurrence);
    final interval = ScheduledTask.intervalMinutes(task.recurrence);
    if (weekday != null) {
      _repeatMode = _RepeatMode.weekdays;
      _selectedTime = TimeOfDay(hour: weekday.hour, minute: weekday.minute);
    } else if (interval != null) {
      _repeatMode = _RepeatMode.interval;
      _intervalController.text = '$interval';
    } else if (task.recurrence != null) {
      _repeatMode = _RepeatMode.cron;
      _cronController.text = task.recurrence!;
    }
    _agentId = task.agentId ?? '';
    _model = task.model ?? '';

    _pageController = PageController(initialPage: _selectedTabIndex);
    _refreshPreview();
    _loadAgents();
    _loadModels();
  }

  String? get _recurrence => switch (_repeatMode) {
    _RepeatMode.time => null,
    _RepeatMode.weekdays =>
      '${_selectedTime.minute} ${_selectedTime.hour} * * 1-5',
    _RepeatMode.interval => 'every ${_intervalController.text.trim()}m',
    _RepeatMode.cron => _cronController.text.trim(),
  };

  Future<void> _refreshPreview() async {
    final request = ++_previewRequest;
    final recurrence = _recurrence;
    List<DateTime>? runs;
    String? error;
    if (recurrence != null) {
      try {
        runs = await ScheduledTaskSchedulerService.previewRecurrence(
          recurrence,
        );
      } on PlatformException catch (e) {
        error = LegacyTextLocalizer.isEnglish
            ? e.message ?? 'Invalid schedule'
            : '无效的计划：间隔至少 15 分钟，cron 需为 5 段';
      }
    }
    if (!mounted || request != _previewRequest) return;
    setState(() {
      _preview = runs;
      _previewError = error;
    });
  }

  void _scheduleChanged([VoidCallback? change]) {
    setState(() {
      change?.call();
      _preview = null;
      _previewError = null;
    });
    _refreshPreview();
  }

  Future<void> _loadAgents() async {
    try {
      final catalog = await AgentRuntimeService.listAgents();
      if (!mounted) return;
      setState(() {
        _agents = [
          for (final agent in catalog.agents)
            if (agent.enabled && agent.asksForApproval) agent,
        ];
      });
    } catch (error) {
      debugPrint('Scheduled task agent list not available: $error');
    }
  }

  Future<void> _loadModels() async {
    final agentId = _agentId;
    var models = const <String>[];
    try {
      models = extractAcpModelIds(
        await AgentRuntimeService.listModels(
          agentId: agentId.isEmpty ? _defaultAgentId : agentId,
        ),
      );
    } catch (error) {
      debugPrint('Scheduled task model list not available: $error');
    }
    if (!mounted || _agentId != agentId) return;
    setState(() => _models = models);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _intervalController.dispose();
    _cronController.dispose();
    _titleController.dispose();
    _promptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.omniPalette;
    final textScaler = MediaQuery.textScalerOf(context);
    final pickerHeight =
        (textScaler.scale(36) * 1.35 + textScaler.scale(15) * 1.35 + 40)
            .clamp(200.0, double.infinity)
            .toDouble();
    return SettingsDetailSheet(
      title: widget.existingTask == null
          ? context.l10n.scheduleTaskCreate
          : LegacyTextLocalizer.isEnglish
          ? 'Set scheduled task'
          : '设置定时任务',
      headerAction: OmniCircleButton(
        key: const ValueKey('schedule-task-close'),
        icon: LucideIcons.x,
        size: 40,
        tapTargetSize: MaterialTapTargetSize.padded,
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        onPressed: () => Navigator.pop(context),
      ),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('schedule-task-title'),
            controller: _titleController,
            style: TextStyle(color: palette.textPrimary),
            decoration: InputDecoration(
              labelText: context.l10n.scheduleTaskTitleLabel,
              prefixIcon: Icon(
                LucideIcons.clock,
                size: 20,
                color: palette.accentPrimary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('schedule-task-prompt'),
            controller: _promptController,
            minLines: 2,
            maxLines: 6,
            style: TextStyle(color: palette.textPrimary),
            decoration: InputDecoration(
              labelText: context.l10n.scheduleTaskPromptLabel,
              helperText: widget.existingTask == null
                  ? context.l10n.scheduleTaskPromptRequired
                  : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),
          OmniSegmentedSlider<_RepeatMode>(
            keyPrefix: 'schedule-repeat',
            value: _repeatMode,
            options: [
              for (final (mode, en, zh) in const [
                (_RepeatMode.time, 'Time', '定时'),
                (_RepeatMode.weekdays, 'Weekdays', '工作日'),
                (_RepeatMode.interval, 'Interval', '间隔'),
                (_RepeatMode.cron, 'Cron', 'Cron'),
              ])
                OmniSegmentedOption(value: mode, label: _text(en, zh)),
            ],
            onChanged: (mode) => _scheduleChanged(() => _repeatMode = mode),
          ),
          const SizedBox(height: 12),
          if (_repeatMode == _RepeatMode.time) ...[
            _buildTabSelector(),
            const SizedBox(height: 12),
            SizedBox(
              height: pickerHeight,
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() => _selectedTabIndex = index);
                },
                children: [_buildFixedTimeTab(), _buildCountdownTab()],
              ),
            ),
          ] else if (_repeatMode == _RepeatMode.weekdays)
            SizedBox(height: pickerHeight, child: _buildFixedTimeTab())
          else
            _buildRecurrenceField(),
          if (_recurrence != null) _buildPreview(),
          if (_repeatMode == _RepeatMode.time && _selectedTabIndex == 0)
            Row(
              children: [
                Expanded(
                  child: Text(
                    LegacyTextLocalizer.isEnglish ? 'Repeat daily' : '每日重复执行',
                    style: TextStyle(fontSize: 15, color: palette.textPrimary),
                  ),
                ),
                const SizedBox(width: 12),
                OmniSettingsSwitch(
                  value: _repeatDaily,
                  onToggle: (value) => setState(() => _repeatDaily = value),
                ),
              ],
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.scheduleTaskAskBeforePrivileged,
                  style: TextStyle(fontSize: 15, color: palette.textPrimary),
                ),
              ),
              const SizedBox(width: 12),
              OmniSettingsSwitch(
                key: const ValueKey('schedule-task-ask-privileged'),
                value: _askBeforePrivilegedActions ?? false,
                onToggle: (value) =>
                    setState(() => _askBeforePrivilegedActions = value),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildChoice(
            key: 'schedule-task-agent',
            label: _text('Agent', '智能体'),
            value: _agentId,
            options: {for (final agent in _agents) agent.id: agent.name},
            onChanged: (value) {
              setState(() {
                _agentId = value;
                _model = '';
                _models = const [];
              });
              _loadModels();
            },
          ),
          const SizedBox(height: 12),
          _buildChoice(
            key: 'schedule-task-model',
            label: _text('Model', '模型'),
            value: _model,
            options: {for (final model in _models) model: model},
            onChanged: (value) => setState(() => _model = value),
          ),
        ],
      ),
      footer: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          key: const ValueKey('schedule-task-confirm'),
          onPressed: (_recurrence == null || _preview != null) && _hasPrompt
              ? _onConfirm
              : null,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            backgroundColor: palette.accentPrimary,
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
            shape: const StadiumBorder(),
            elevation: 0,
          ),
          child: Text(
            LegacyTextLocalizer.localize('确认'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
          ),
        ),
      ),
    );
  }

  static const _defaultAgentId = 'xiaowan-acp';

  /// A new task needs a prompt; an edit with an empty field keeps the stored one.
  bool get _hasPrompt =>
      widget.existingTask != null || _promptController.text.trim().isNotEmpty;

  static String _text(String en, String zh) =>
      LegacyTextLocalizer.isEnglish ? en : zh;

  Widget _buildRecurrenceField() {
    final isInterval = _repeatMode == _RepeatMode.interval;
    return TextField(
      key: ValueKey(
        isInterval ? 'schedule-task-interval' : 'schedule-task-cron',
      ),
      controller: isInterval ? _intervalController : _cronController,
      keyboardType: isInterval ? TextInputType.number : TextInputType.text,
      style: TextStyle(color: context.omniPalette.textPrimary),
      decoration: InputDecoration(
        labelText: isInterval
            ? _text('Every (minutes, 15 or more)', '每隔（分钟，至少 15）')
            : _text('Cron: minute hour day month weekday', 'Cron：分 时 日 月 周'),
        errorText: _previewError,
        errorMaxLines: 3,
      ),
      onChanged: (_) => _scheduleChanged(),
    );
  }

  Widget _buildPreview() {
    final localizations = MaterialLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        key: const ValueKey('schedule-task-preview'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _text('Next runs', '接下来的执行时间'),
            style: TextStyle(
              fontSize: 13,
              color: context.omniPalette.textSecondary,
            ),
          ),
          for (final run in _preview ?? const <DateTime>[])
            Text(
              '${localizations.formatMediumDate(run)} '
              '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(run), alwaysUse24HourFormat: true)}',
              style: TextStyle(
                fontSize: 13,
                color: context.omniPalette.textPrimary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChoice({
    required String key,
    required String label,
    required String value,
    required Map<String, String> options,
    required ValueChanged<String> onChanged,
  }) {
    final defaultLabel = _text('Default', '默认');
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              color: context.omniPalette.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        OmniSettingsDropdown<String>(
          key: ValueKey(key),
          value: value,
          selectedLabel: value.isEmpty ? defaultLabel : options[value] ?? value,
          options: [
            OmniSettingsOption(value: '', label: defaultLabel),
            for (final MapEntry(:key, :value) in options.entries)
              OmniSettingsOption(value: key, label: value),
          ],
          onChanged: (value) => onChanged(value ?? ''),
        ),
      ],
    );
  }

  Widget _buildTabSelector() => OmniSegmentedSlider<int>(
    keyPrefix: 'schedule-time-mode',
    value: _selectedTabIndex,
    options: [
      OmniSegmentedOption(
        value: 0,
        label: LegacyTextLocalizer.isEnglish ? 'Fixed time' : '固定时间',
      ),
      OmniSegmentedOption(
        value: 1,
        label: LegacyTextLocalizer.isEnglish ? 'Countdown' : '倒计时',
      ),
    ],
    onChanged: (index) {
      if (_selectedTabIndex == index) return;
      setState(() => _selectedTabIndex = index);
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    },
  );

  /// 构建固定时间选择
  Widget _buildFixedTimeTab() {
    final palette = context.omniPalette;
    return SizedBox(
      height: 200,
      child: CupertinoTheme(
        data: CupertinoThemeData(
          brightness: context.isDarkTheme ? Brightness.dark : Brightness.light,
          primaryColor: palette.accentPrimary,
          textTheme: CupertinoTextThemeData(
            dateTimePickerTextStyle: TextStyle(
              fontSize: 26, // 增大字体
              color: palette.textPrimary,
            ),
          ),
        ),
        child: CupertinoDatePicker(
          backgroundColor: palette.surfacePrimary,
          mode: CupertinoDatePickerMode.time,
          initialDateTime: DateTime(
            DateTime.now().year,
            DateTime.now().month,
            DateTime.now().day,
            _selectedTime.hour,
            _selectedTime.minute,
          ),
          onDateTimeChanged: (DateTime newDateTime) {
            _scheduleChanged(
              () => _selectedTime = TimeOfDay.fromDateTime(newDateTime),
            );
          },
          use24hFormat: true,
          itemExtent: 40, // 增加行高
        ),
      ),
    );
  }

  /// 构建倒计时选择
  Widget _buildCountdownTab() {
    final palette = context.omniPalette;
    return Center(
      child: Row(
        children: [
          _buildCountdownButton(
            icon: LucideIcons.minus,
            tooltip: LegacyTextLocalizer.isEnglish
                ? 'Subtract 5 minutes'
                : '减少 5 分钟',
            onTap: _countdownMinutes > 5
                ? () => setState(() => _countdownMinutes -= 5)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextButton(
              key: const ValueKey('schedule-countdown-input'),
              onPressed: _showCountdownInputDialog,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 16,
                ),
                backgroundColor: palette.surfaceSecondary,
                foregroundColor: palette.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _formatCountdown(_countdownMinutes),
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w300,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    LegacyTextLocalizer.isEnglish ? 'Execute after' : '后执行',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          _buildCountdownButton(
            icon: LucideIcons.plus,
            tooltip: LegacyTextLocalizer.isEnglish
                ? 'Add 5 minutes'
                : '增加 5 分钟',
            onTap: _countdownMinutes < 1440
                ? () => setState(() => _countdownMinutes += 5)
                : null,
          ),
        ],
      ),
    );
  }

  /// 显示倒计时输入对话框
  Future<void> _showCountdownInputDialog() async {
    final minutes = await showOmniGlassCardSheet<int>(
      context: context,
      useRootNavigator: false,
      builder: (_) => _CountdownInputDialog(initialMinutes: _countdownMinutes),
    );

    if (!mounted || minutes == null) return;
    setState(() {
      _countdownMinutes = minutes;
    });
  }

  /// 格式化倒计时显示
  String _formatCountdown(int minutes) {
    final isEnglish = LegacyTextLocalizer.isEnglish;
    if (minutes >= 60) {
      final hours = minutes ~/ 60;
      final mins = minutes % 60;
      if (mins > 0) {
        return '${hours}h ${mins}m';
      }
      return isEnglish ? '${hours}h' : '$hours小时';
    }
    return isEnglish ? '${minutes}m' : '$minutes分钟';
  }

  /// Uses the shared glass control for touch, focus and keyboard activation.
  Widget _buildCountdownButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
  }) => OmniCircleButton(
    icon: icon,
    tooltip: tooltip,
    size: 40,
    tapTargetSize: MaterialTapTargetSize.padded,
    foregroundColor: context.omniPalette.accentPrimary,
    onPressed: onTap,
  );

  /// 固定时间："HH:mm"；一次性任务原有日期仍在未来时保留日期（原生端拒绝过去的日期）
  String _fixedTimeValue() {
    final hour = _selectedTime.hour.toString().padLeft(2, '0');
    final minute = _selectedTime.minute.toString().padLeft(2, '0');
    final date = _fixedDate;
    if (date != null && !_repeatDaily) {
      final at = DateTime(
        date.year,
        date.month,
        date.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );
      if (at.isAfter(DateTime.now())) {
        return at.toIso8601String().substring(0, 16);
      }
    }
    return '$hour:$minute';
  }

  /// 确认创建定时任务
  void _onConfirm() {
    final existing = widget.existingTask;
    final title = _titleController.text.trim();
    final prompt = _promptController.text.trim();
    final task = ScheduledTask(
      id: existing?.id ?? 'ui_${DateTime.now().microsecondsSinceEpoch}',
      title: title.isEmpty ? existing?.title ?? '' : title,
      targetKind: 'subagent',
      subagentConversationId: existing?.subagentConversationId,
      parentConversationId: existing?.parentConversationId,
      parentConversationMode: existing?.parentConversationMode,
      subagentPrompt: prompt.isEmpty ? existing?.subagentPrompt : prompt,
      notificationEnabled: existing?.notificationEnabled ?? true,
      type: _selectedTabIndex == 0
          ? ScheduledTaskType.fixedTime
          : ScheduledTaskType.countdown,
      fixedTime: _selectedTabIndex == 0 ? _fixedTimeValue() : null,
      countdownMinutes: _selectedTabIndex == 1 ? _countdownMinutes : null,
      repeatDaily: _repeatDaily,
      isEnabled: existing?.isEnabled ?? true,
      createdAt: existing?.createdAt ?? DateTime.now().millisecondsSinceEpoch,
      askBeforePrivilegedActions: _askBeforePrivilegedActions,
      recurrence: _recurrence,
      agentId: _agentId.isEmpty ? null : _agentId,
      model: _model.isEmpty ? null : _model,
    );
    if (task.recurrence != null) {
      // 循环任务的下次执行时间由原生调度器计算
      Navigator.pop(context, task);
      return;
    }

    // 计算下次执行时间
    final taskWithNextTime = task.copyWith(
      nextExecutionTime: task.calculateNextExecutionTime(),
    );

    Navigator.pop(context, taskWithNextTime);
  }
}

class _CountdownInputDialog extends StatefulWidget {
  const _CountdownInputDialog({required this.initialMinutes});

  final int initialMinutes;

  @override
  State<_CountdownInputDialog> createState() => _CountdownInputDialogState();
}

class _CountdownInputDialogState extends State<_CountdownInputDialog> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialMinutes.toString());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _close([int? value]) {
    _focusNode.unfocus();
    Navigator.of(context).pop(value);
  }

  void _submit() {
    final minutes = int.tryParse(_controller.text.trim());
    if (minutes == null || minutes <= 0 || minutes > 1440) {
      setState(() {
        _errorText = LegacyTextLocalizer.isEnglish
            ? 'Enter minutes between 1 and 1440'
            : '请输入 1-1440 之间的分钟数';
      });
      return;
    }
    _close(minutes);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.omniPalette;
    final inputBorder = OutlineInputBorder(
      borderSide: BorderSide(color: palette.borderStrong),
    );
    final focusedInputBorder = OutlineInputBorder(
      borderSide: BorderSide(color: palette.accentPrimary),
    );
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _focusNode.unfocus();
      },
      child: OmniGlassAlertDialog(
        backgroundColor: palette.surfacePrimary,
        surfaceTintColor: Colors.transparent,
        title: Text(
          LegacyTextLocalizer.isEnglish ? 'Set countdown' : '设置倒计时',
          style: TextStyle(color: palette.textPrimary),
        ),
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                keyboardType: TextInputType.number,
                style: TextStyle(color: palette.textPrimary),
                decoration: InputDecoration(
                  suffixText: LegacyTextLocalizer.isEnglish ? 'min' : '分钟',
                  suffixStyle: TextStyle(color: palette.textSecondary),
                  border: inputBorder,
                  enabledBorder: inputBorder,
                  focusedBorder: focusedInputBorder,
                  errorBorder: inputBorder.copyWith(
                    borderSide: const BorderSide(color: Colors.redAccent),
                  ),
                  focusedErrorBorder: focusedInputBorder.copyWith(
                    borderSide: const BorderSide(color: Colors.redAccent),
                  ),
                  errorText: _errorText,
                ),
                onChanged: (_) {
                  if (_errorText != null) {
                    setState(() {
                      _errorText = null;
                    });
                  }
                },
                onSubmitted: (_) => _submit(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => _close(),
            child: Text(LegacyTextLocalizer.isEnglish ? 'Cancel' : '取消'),
          ),
          TextButton(
            onPressed: _submit,
            child: Text(LegacyTextLocalizer.isEnglish ? 'OK' : '确定'),
          ),
        ],
      ),
    );
  }
}
