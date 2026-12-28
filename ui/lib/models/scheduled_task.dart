import 'package:ui/l10n/legacy_text_localizer.dart';

/// 定时任务类型
enum ScheduledTaskType {
  /// 固定时间（如每天8:00）
  fixedTime,

  /// 倒计时（如30分钟后）
  countdown,
}

/// 定时任务模型
class ScheduledTask {
  /// 唯一标识符
  final String id;

  /// 任务标题
  final String title;

  /// 目标类型：subagent
  final String targetKind;

  /// 旧版 subagent 固定线程 conversationId，升级后仅作兼容回填
  final String? subagentConversationId;

  /// subagent 定时任务产生所在的主会话
  final String? parentConversationId;

  /// 主会话模式
  final String? parentConversationMode;

  /// subagent 任务提示词
  final String? subagentPrompt;

  /// 执行完成是否通知
  final bool notificationEnabled;

  /// 定时任务类型
  final ScheduledTaskType type;

  /// 固定时间（仅当type为fixedTime时有效）
  /// 格式: "HH:mm" 或 ISO 日期时间
  final String? fixedTime;

  /// 倒计时分钟数（仅当type为countdown时有效）
  final int? countdownMinutes;

  /// 是否每日重复执行
  final bool repeatDaily;

  /// 是否启用
  final bool isEnabled;

  /// 创建时间
  final int createdAt;

  /// 下次执行时间（毫秒时间戳）
  final int? nextExecutionTime;

  /// 执行特权操作前是否询问；null 表示未知，由原生端保留已存储的值
  final bool? askBeforePrivilegedActions;

  /// `every <N>m` 或 5 段 cron 表达式，由原生端解析；null 表示沿用固定时间/倒计时
  final String? recurrence;

  /// 执行任务的 Agent；null 表示内置 Agent
  final String? agentId;

  /// 执行任务的模型；null 表示该 Agent 当前选择的模型
  final String? model;

  ScheduledTask({
    required this.id,
    required this.title,
    this.targetKind = 'subagent',
    this.subagentConversationId,
    this.parentConversationId,
    this.parentConversationMode,
    this.subagentPrompt,
    this.notificationEnabled = true,
    required this.type,
    this.fixedTime,
    this.countdownMinutes,
    this.repeatDaily = false,
    this.isEnabled = true,
    required this.createdAt,
    this.nextExecutionTime,
    this.askBeforePrivilegedActions,
    this.recurrence,
    this.agentId,
    this.model,
  });

  /// 从JSON创建
  factory ScheduledTask.fromJson(Map<String, dynamic> json) {
    final targetKindFromJson = json['targetKind'] as String? ?? '';

    return ScheduledTask(
      id: json['id'] as String,
      title: json['title'] as String,
      targetKind: targetKindFromJson,
      subagentConversationId: json['subagentConversationId'] as String?,
      parentConversationId:
          (json['parentConversationId'] ?? json['parentConversationID'])
              ?.toString(),
      parentConversationMode: json['parentConversationMode'] as String?,
      subagentPrompt: json['subagentPrompt'] as String?,
      notificationEnabled: json['notificationEnabled'] as bool? ?? true,
      type: ScheduledTaskType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => ScheduledTaskType.fixedTime,
      ),
      fixedTime: json['fixedTime'] as String?,
      countdownMinutes: json['countdownMinutes'] as int?,
      repeatDaily: json['repeatDaily'] as bool? ?? false,
      isEnabled: json['isEnabled'] as bool? ?? true,
      // Older native-created tasks omitted this field. Preserve those tasks
      // with a stable unknown timestamp instead of dropping the entire list.
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      nextExecutionTime: json['nextExecutionTime'] as int?,
      askBeforePrivilegedActions: json['askBeforePrivilegedActions'] as bool?,
      recurrence: json['recurrence'] as String?,
      agentId: json['agentId'] as String?,
      model: json['model'] as String?,
    );
  }

  /// 转换为JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'targetKind': targetKind,
      'subagentConversationId': subagentConversationId,
      'parentConversationId': parentConversationId,
      'parentConversationMode': parentConversationMode,
      'subagentPrompt': subagentPrompt,
      'notificationEnabled': notificationEnabled,
      'type': type.name,
      'fixedTime': fixedTime,
      'countdownMinutes': countdownMinutes,
      'repeatDaily': repeatDaily,
      'isEnabled': isEnabled,
      'createdAt': createdAt,
      'nextExecutionTime': nextExecutionTime,
      'recurrence': recurrence,
      'agentId': agentId,
      'model': model,
      if (askBeforePrivilegedActions != null)
        'askBeforePrivilegedActions': askBeforePrivilegedActions,
    };
  }

  /// 复制并修改
  ScheduledTask copyWith({
    String? id,
    String? title,
    String? targetKind,
    String? subagentConversationId,
    String? parentConversationId,
    String? parentConversationMode,
    String? subagentPrompt,
    bool? notificationEnabled,
    ScheduledTaskType? type,
    String? fixedTime,
    int? countdownMinutes,
    bool? repeatDaily,
    bool? isEnabled,
    int? createdAt,
    int? nextExecutionTime,
    bool? askBeforePrivilegedActions,
    String? recurrence,
    String? agentId,
    String? model,
  }) {
    return ScheduledTask(
      id: id ?? this.id,
      title: title ?? this.title,
      targetKind: targetKind ?? this.targetKind,
      subagentConversationId:
          subagentConversationId ?? this.subagentConversationId,
      parentConversationId: parentConversationId ?? this.parentConversationId,
      parentConversationMode:
          parentConversationMode ?? this.parentConversationMode,
      subagentPrompt: subagentPrompt ?? this.subagentPrompt,
      notificationEnabled: notificationEnabled ?? this.notificationEnabled,
      type: type ?? this.type,
      fixedTime: fixedTime ?? this.fixedTime,
      countdownMinutes: countdownMinutes ?? this.countdownMinutes,
      repeatDaily: repeatDaily ?? this.repeatDaily,
      isEnabled: isEnabled ?? this.isEnabled,
      createdAt: createdAt ?? this.createdAt,
      nextExecutionTime: nextExecutionTime ?? this.nextExecutionTime,
      askBeforePrivilegedActions:
          askBeforePrivilegedActions ?? this.askBeforePrivilegedActions,
      recurrence: recurrence ?? this.recurrence,
      agentId: agentId ?? this.agentId,
      model: model ?? this.model,
    );
  }

  /// 计算下次执行时间
  int calculateNextExecutionTime() {
    final now = DateTime.now();

    if (type == ScheduledTaskType.countdown) {
      // 倒计时类型：当前时间 + 倒计时分钟数
      return now
          .add(Duration(minutes: countdownMinutes ?? 0))
          .millisecondsSinceEpoch;
    } else {
      // 固定时间类型，规则与原生调度器保持一致
      final overdue = now
          .add(const Duration(minutes: 1))
          .millisecondsSinceEpoch;
      final parsed = parseFixedTime(fixedTime, now: now);
      if (parsed == null) return overdue;

      final at = parsed.at;
      if (at.isAfter(now)) return at.millisecondsSinceEpoch;

      // 指定日期的一次性任务已过期：没有下一次，尽快补执行
      if (parsed.hasDate && !repeatDaily) return overdue;

      DateTime onDay(int day) =>
          DateTime(now.year, now.month, day, at.hour, at.minute, at.second);
      final today = onDay(now.day);
      return (today.isAfter(now) ? today : onDay(now.day + 1))
          .millisecondsSinceEpoch;
    }
  }

  /// 解析固定时间："HH:mm"（取 [now] 当天）或 ISO 日期时间（转换为本地时间）
  static ({DateTime at, bool hasDate})? parseFixedTime(
    String? raw, {
    DateTime? now,
  }) {
    final value = raw?.trim() ?? '';
    if (value.contains('T')) {
      final dateTime = DateTime.tryParse(value);
      return dateTime == null ? null : (at: dateTime.toLocal(), hasDate: true);
    }
    final parts = value.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0])?.clamp(0, 23);
    final minute = int.tryParse(parts[1])?.clamp(0, 59);
    if (hour == null || minute == null) return null;
    final day = now ?? DateTime.now();
    return (
      at: DateTime(day.year, day.month, day.day, hour, minute),
      hasDate: false,
    );
  }

  /// 获取显示的时间文本
  String getDisplayTimeText() {
    if (recurrence != null) return _recurrenceText(recurrence!);
    if (type == ScheduledTaskType.countdown) {
      final minutes = countdownMinutes ?? 0;
      if (minutes >= 60) {
        final hours = minutes ~/ 60;
        final mins = minutes % 60;
        if (mins > 0) {
          return LegacyTextLocalizer.localize('$hours小时$mins分钟后');
        }
        return LegacyTextLocalizer.localize('$hours小时后');
      }
      return LegacyTextLocalizer.localize('$minutes分钟后');
    } else {
      final parsed = parseFixedTime(fixedTime);
      if (parsed == null) return '--:--';
      final text = parsed.at.toIso8601String();
      final time = text.substring(11, 16);
      return parsed.hasDate && !repeatDaily
          ? '${text.substring(0, 10)} $time'
          : time;
    }
  }

  static final _weekdayCron = RegExp(r'^(\d{1,2}) (\d{1,2}) \* \* 1-5$');
  static final _interval = RegExp(r'^every (\d+)m$');

  /// 工作日循环的时间；不是工作日循环时为 null
  static ({int hour, int minute})? weekdayTime(String? recurrence) {
    final match = _weekdayCron.firstMatch(recurrence ?? '');
    if (match == null) return null;
    return (hour: int.parse(match[2]!), minute: int.parse(match[1]!));
  }

  /// 间隔循环的分钟数；不是间隔循环时为 null
  static int? intervalMinutes(String? recurrence) =>
      int.tryParse(_interval.firstMatch(recurrence ?? '')?[1] ?? '');

  static String _recurrenceText(String recurrence) {
    final en = LegacyTextLocalizer.isEnglish;
    final weekday = weekdayTime(recurrence);
    if (weekday != null) {
      String two(int value) => value.toString().padLeft(2, '0');
      final time = '${two(weekday.hour)}:${two(weekday.minute)}';
      return en ? 'Weekdays $time' : '工作日 $time';
    }
    final minutes = intervalMinutes(recurrence);
    if (minutes == null) return recurrence;
    if (minutes % 60 == 0) {
      return en ? 'Every ${minutes ~/ 60} h' : '每 ${minutes ~/ 60} 小时';
    }
    return en ? 'Every $minutes min' : '每 $minutes 分钟';
  }

  /// 获取下次执行时间的显示文本
  String getNextExecutionTimeText() {
    final en = LegacyTextLocalizer.isEnglish;
    if (!isEnabled) return en ? 'Paused' : '已暂停';
    if (nextExecutionTime == null) return en ? 'Not set' : '未设置';

    final nextTime = DateTime.fromMillisecondsSinceEpoch(nextExecutionTime!);
    final now = DateTime.now();
    final diff = nextTime.difference(now);

    if (diff.isNegative) return en ? 'Expired' : '已过期';

    if (diff.inDays > 0) {
      return en ? '${diff.inDays}d later' : '${diff.inDays}天后';
    } else if (diff.inHours > 0) {
      return en ? '${diff.inHours}h later' : '${diff.inHours}小时后';
    } else if (diff.inMinutes > 0) {
      return en ? '${diff.inMinutes}m later' : '${diff.inMinutes}分钟后';
    } else {
      return en ? 'Starting soon' : '即将执行';
    }
  }

  @override
  String toString() {
    return 'ScheduledTask(id: $id, title: $title, targetKind: $targetKind, type: $type, fixedTime: $fixedTime, countdownMinutes: $countdownMinutes, repeatDaily: $repeatDaily)';
  }
}
