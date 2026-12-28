import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:ui/models/scheduled_task.dart';
import 'package:ui/models/scheduled_task_run.dart';
import 'package:ui/services/assists_core_service.dart';
import 'package:ui/services/scheduled_task_storage_service.dart';

/// UI adapter for the existing native AlarmManager scheduler.
/// Task admission, ACP execution and recurrence belong to the Kotlin host.
class ScheduledTaskSchedulerService {
  static Future<void> initialize() async {
    try {
      final tasks =
          await ScheduledTaskStorageService.loadScheduledTasksOrThrow();
      await AssistsMessageService.syncWorkspaceScheduledTasks(
        tasks.map((task) => task.toJson()).toList(),
      );
    } catch (error) {
      debugPrint('ScheduledTaskSchedulerService: Initialize error - $error');
    }
  }

  static void scheduleTask(ScheduledTask task) {
    if (!task.isEnabled) {
      cancelTask(task.id);
      return;
    }
    unawaited(
      AssistsMessageService.upsertWorkspaceScheduledTask(task.toJson()),
    );
  }

  /// Saves [task] in the native scheduler, which also writes the shared list.
  /// False when the schedule is rejected, for example a one-shot in the past.
  static Future<bool> saveTask(ScheduledTask task) async =>
      await AssistsMessageService.upsertWorkspaceScheduledTask(task.toJson()) !=
      null;

  /// Starts a run now without changing the schedule. False if one is running.
  static Future<bool> runNow(String taskId) async =>
      await AssistsMessageService.assistCore.invokeMethod<bool>(
        'runWorkspaceScheduledTaskNow',
        {'taskId': taskId},
      ) ??
      false;

  /// Adds a paused copy that asks before privileged actions.
  static Future<void> duplicateTask(String taskId, String title) =>
      AssistsMessageService.assistCore.invokeMethod<void>(
        'duplicateWorkspaceScheduledTask',
        {'taskId': taskId, 'title': title},
      );

  /// Runs of [taskId], newest first. Null lists the finished one-time tasks.
  static Future<List<ScheduledTaskRun>> listRuns(String? taskId) async {
    final runs = await AssistsMessageService.assistCore.invokeListMethod<Map>(
      'listWorkspaceScheduledTaskRuns',
      {'taskId': taskId},
    );
    return [for (final run in runs ?? const <Map>[]) ScheduledTaskRun(run)];
  }

  /// Next runs in local time. Throws a [PlatformException] with the reason
  /// when [recurrence] is not valid.
  static Future<List<DateTime>> previewRecurrence(String recurrence) async {
    final runs = await AssistsMessageService.assistCore.invokeListMethod<int>(
      'previewWorkspaceScheduledTaskRecurrence',
      {'recurrence': recurrence},
    );
    return [
      for (final run in runs ?? const <int>[])
        DateTime.fromMillisecondsSinceEpoch(run),
    ];
  }

  static void cancelTask(String taskId) {
    unawaited(AssistsMessageService.deleteWorkspaceScheduledTask(taskId));
  }

  static void cancelAllTasks() {
    unawaited(AssistsMessageService.syncWorkspaceScheduledTasks(const []));
  }
}
