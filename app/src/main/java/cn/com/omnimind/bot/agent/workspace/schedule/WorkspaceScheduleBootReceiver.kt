package cn.com.omnimind.bot.agent

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.task.watchdog.TaskWatchdogRuntime
import cn.com.omnimind.bot.terminal.ServiceWatchdogService

class WorkspaceScheduleBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action.orEmpty()
        if (
            action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED &&
            action != Intent.ACTION_TIMEZONE_CHANGED &&
            action != Intent.ACTION_TIME_CHANGED
        ) {
            return
        }
        // App.onCreate did this already, but only the broadcast permits a foreground service.
        runCatching { TaskWatchdogRuntime.restore(context) }
            .onFailure { OmniLog.e("WorkspaceScheduleBootReceiver", "Unable to continue interrupted tasks", it) }
        runCatching {
            WorkspaceMemoryRollupScheduler(context).ensureScheduledIfEnabled()
            WorkspaceScheduledTaskScheduler(context).rescheduleAllEnabled()
            AgentAlarmToolService(context).reschedulePersistedExactRemindersIfPermitted()
        }.onFailure {
            OmniLog.e("WorkspaceScheduleBootReceiver", "reschedule failed: ${it.message}")
        }
        if (action == Intent.ACTION_BOOT_COMPLETED) {
            ServiceWatchdogService.startAfterBootIfEnabled(context)
        }
    }
}
