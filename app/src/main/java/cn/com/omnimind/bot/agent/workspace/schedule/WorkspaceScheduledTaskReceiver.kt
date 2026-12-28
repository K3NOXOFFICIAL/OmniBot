package cn.com.omnimind.bot.agent

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.task.runtime.TaskRuntime
import cn.com.omnimind.bot.util.TaskRuntimeSettings
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import java.util.UUID

class WorkspaceScheduledTaskReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != WorkspaceScheduledTaskScheduler.ACTION_SCHEDULED_TASK_TRIGGER) {
            return
        }
        val taskId = intent.getStringExtra(WorkspaceScheduledTaskScheduler.EXTRA_TASK_ID)
            ?.trim()
            .orEmpty()
        if (taskId.isEmpty()) {
            return
        }
        // The run lasts a whole Agent turn and may wait for an approval, far longer than a
        // broadcast may. The foreground service keeps the process alive instead; the alarm
        // only permits its start from here.
        // The id is unique per trigger: one that overlaps a run must not end the run's protection.
        val runtimeId = "schedule_${taskId}_${UUID.randomUUID()}"
        TaskRuntimeSettings.onTaskStarted(context)
        if (!TaskRuntime.start(context, runtimeId)) {
            OmniLog.w("WorkspaceTaskReceiver", "no foreground runtime for taskId=$taskId")
        }
        val runNow = intent.getBooleanExtra(WorkspaceScheduledTaskScheduler.EXTRA_RUN_NOW, false)
        val scheduler = WorkspaceScheduledTaskScheduler(context)
        CoroutineScope(Dispatchers.IO).launch {
            try {
                scheduler.onAlarmTriggered(taskId, runNow)
            } catch (t: Throwable) {
                OmniLog.e(
                    "WorkspaceTaskReceiver",
                    "trigger failed taskId=$taskId message=${t.message}"
                )
            } finally {
                TaskRuntime.finish(context, runtimeId)
                TaskRuntimeSettings.onTaskFinished(context)
            }
        }
    }
}
