package cn.com.omnimind.bot.task.runtime

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import cn.com.omnimind.baselib.i18n.LocalizedText
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.R
import cn.com.omnimind.bot.activity.MainActivity
import cn.com.omnimind.bot.task.watchdog.TaskWatchdogRuntime

/**
 * Foreground host for user-visible long-running tasks.
 *
 * The service only owns the Android foreground lease. ACP owns turn state and
 * durable conversation history, so this service never reconstructs a runner. After the process
 * was killed Android starts the service again, and [TaskWatchdogRuntime] continues the tasks.
 */
class TaskRuntimeService : Service() {
    companion object {
        private const val TAG = "TaskRuntimeService"
        const val ACTION_START = "cn.com.omnimind.bot.task.runtime.START"
        const val ACTION_STOP_TASKS = "cn.com.omnimind.bot.task.runtime.STOP_TASKS"

        private const val CHANNEL_ID = "task_runtime_execution"
        private const val NOTIFICATION_ID = 2048110

        @Volatile
        private var running: TaskRuntimeService? = null

        internal val isRunning: Boolean get() = running != null

        /**
         * Android crashes the app when a service is stopped between startForegroundService and
         * startForeground. So a task that ends before the service is up leaves the stop to
         * [onStartCommand], and the start id keeps the service for a start still on its way.
         */
        internal fun stopIfIdle() {
            val service = running ?: return
            if (TaskRuntime.isIdle()) service.stopSelf(service.lastStartId)
        }
    }

    @Volatile
    private var lastStartId = 0

    private val notificationManager by lazy {
        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    }
    override fun onCreate() {
        super.onCreate()
        ensureNotificationChannel()
        try {
            ServiceCompat.startForeground(
                this,
                NOTIFICATION_ID,
                buildNotification(),
                if (Build.VERSION.SDK_INT >= 34) ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE else 0,
            )
        } catch (error: RuntimeException) {
            // Android can refuse this for a restart in the background. The watchdog alarm asks again.
            OmniLog.e(TAG, "Unable to keep the tasks in the foreground", error)
            stopSelf()
            return
        }
        running = this
        OmniLog.d(TAG, "Task runtime foreground service created")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        lastStartId = startId
        if (running !== this) return START_NOT_STICKY
        when (intent?.action) {
            null -> OmniLog.i(TAG, "Task runtime restarted after the process was killed")
            ACTION_START -> updateNotification()
            ACTION_STOP_TASKS -> TaskWatchdogRuntime.get(this).stopAll()
            else -> OmniLog.w(TAG, "Ignoring unknown task runtime action=${intent.action}")
        }
        stopIfIdle()
        return START_STICKY
    }

    override fun onDestroy() {
        if (running === this) running = null
        OmniLog.d(TAG, "Task runtime foreground service destroyed")
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun updateNotification() {
        notificationManager.notify(NOTIFICATION_ID, buildNotification())
    }

    private fun buildNotification(): Notification {
        val openAppIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openAppPendingIntent = PendingIntent.getActivity(
            this,
            NOTIFICATION_ID,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag(),
        )
        val stopTasks = PendingIntent.getService(
            this,
            NOTIFICATION_ID,
            Intent(this, TaskRuntimeService::class.java).setAction(ACTION_STOP_TASKS),
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag(),
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(LocalizedText("小万任务执行中", "Omnibot task running").resolve(this))
            .setContentText(LocalizedText("正在后台执行用户发起的任务", "Running your task in the background").resolve(this))
            .setContentIntent(openAppPendingIntent)
            .apply {
                if (TaskWatchdogRuntime.hasTasks()) {
                    addAction(0, LocalizedText("停止任务", "Stop tasks").resolve(this@TaskRuntimeService), stopTasks)
                }
            }
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .build()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        notificationManager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                LocalizedText("任务执行", "Task execution").resolve(this),
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = LocalizedText(
                    "小万在后台执行用户发起的任务",
                    "Omnibot runs tasks you start in the background",
                ).resolve(this@TaskRuntimeService)
                setShowBadge(false)
            },
        )
    }

    private fun immutableFlag(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE
        } else {
            0
        }
}
