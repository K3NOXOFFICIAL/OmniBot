package cn.com.omnimind.bot.terminal

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.R
import cn.com.omnimind.bot.activity.MainActivity
import com.rk.terminal.service.SessionService
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/** Foreground lease for the watched services; [ServiceWatchdogRuntime] owns their lifecycle. */
class ServiceWatchdogService : Service() {
    companion object {
        private const val TAG = "ServiceWatchdog"
        private const val CHANNEL_ID = "terminal_service_watchdog"
        private const val ALERT_CHANNEL_ID = "terminal_service_watchdog_alerts"
        private const val NOTIFICATION_ID = 2048124
        private const val ALERT_NOTIFICATION_ID = 2048125
        private const val ACTION_WATCH = "cn.com.omnimind.bot.terminal.WATCH_SERVICES"
        private const val ACTION_BOOT = "cn.com.omnimind.bot.terminal.WATCH_SERVICES_AFTER_BOOT"
        private const val ACTION_STOP = "cn.com.omnimind.bot.terminal.STOP_WATCHED_SERVICES"
        private const val ACTION_RESTART = "cn.com.omnimind.bot.terminal.RESTART_SERVICE"
        private const val EXTRA_TASK_ID = "taskId"

        internal fun start(context: Context) = startWith(context, ACTION_WATCH)

        fun startAfterBootIfEnabled(context: Context) {
            if (AutoStartTaskStore(context).startAfterReboot) startWith(context, ACTION_BOOT)
        }

        private fun startWith(context: Context, action: String) {
            runCatching {
                ContextCompat.startForegroundService(context, serviceIntent(context, action))
            }.onFailure { error ->
                // Android can refuse a background start. The next app start asks again.
                OmniLog.w(TAG, "Watchdog foreground service unavailable", error)
            }
        }

        private fun serviceIntent(context: Context, action: String) =
            Intent(context, ServiceWatchdogService::class.java).setAction(action)

        internal fun cancelGaveUp(context: Context, taskId: String) =
            NotificationManagerCompat.from(context).cancel(taskId, ALERT_NOTIFICATION_ID)

        internal fun notifyGaveUp(context: Context, taskId: String, name: String) {
            createChannels(context)
            val restart = PendingIntent.getForegroundService(
                context,
                taskId.hashCode(),
                serviceIntent(context, ACTION_RESTART).putExtra(EXTRA_TASK_ID, taskId),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val notification = NotificationCompat.Builder(context, ALERT_CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(context.getString(R.string.service_watchdog_gave_up_title, name))
                .setContentText(context.getString(R.string.service_watchdog_gave_up_text))
                .setContentIntent(openApp(context))
                .setAutoCancel(true)
                .setOnlyAlertOnce(true)
                .addAction(0, context.getString(R.string.service_watchdog_restart), restart)
                .build()
            if (Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(
                    context, Manifest.permission.POST_NOTIFICATIONS
                ) != PackageManager.PERMISSION_GRANTED) return
            NotificationManagerCompat.from(context).notify(taskId, ALERT_NOTIFICATION_ID, notification)
        }

        private fun openApp(context: Context) = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        private fun createChannels(context: Context) {
            val manager = context.getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    context.getString(R.string.service_watchdog_channel),
                    NotificationManager.IMPORTANCE_LOW
                ).apply { setShowBadge(false) }
            )
            manager.createNotificationChannel(
                NotificationChannel(
                    ALERT_CHANNEL_ID,
                    context.getString(R.string.service_watchdog_alert_channel),
                    NotificationManager.IMPORTANCE_DEFAULT
                )
            )
        }
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var observer: Job? = null
    private val sessionConnection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, service: IBinder?) = Unit
        override fun onServiceDisconnected(name: ComponentName?) = Unit
    }

    override fun onCreate() {
        super.onCreate()
        createChannels(this)
        // Android may refuse a second foreground start from the background. This binding keeps
        // the terminal service alive, so a restart does not depend on its own notification.
        bindService(Intent(this, SessionService::class.java), sessionConnection, Context.BIND_AUTO_CREATE)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val runtime = ServiceWatchdogRuntime.get(this)
        SessionService.hostKeepsForeground = true
        try {
            ServiceCompat.startForeground(
                this,
                NOTIFICATION_ID,
                buildNotification(runtime.activeWatchedCount.value.coerceAtLeast(1)),
                if (Build.VERSION.SDK_INT >= 34) ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE else 0
            )
        } catch (error: RuntimeException) {
            OmniLog.e(TAG, "Unable to keep the watched services in the foreground", error)
            stopSelf()
            return START_NOT_STICKY
        }
        observer?.cancel()
        observer = scope.launch {
            // Not a child of the observer: a newer command must not cancel a launch or a stop.
            scope.launch { runCatching { handle(runtime, intent) }.onFailure {
                OmniLog.e(TAG, "Watchdog command failed: ${intent?.action}", it)
            } }.join()
            runtime.activeWatchedCount.collect { count ->
                if (count > 0) {
                    getSystemService(NotificationManager::class.java)
                        .notify(NOTIFICATION_ID, buildNotification(count))
                } else {
                    // Other terminal sessions may still rely on this service.
                    SessionService.releaseHost()
                    stopSelf(startId)
                }
            }
        }
        return START_STICKY
    }

    private suspend fun handle(runtime: ServiceWatchdogRuntime, intent: Intent?) {
        when (intent?.action) {
            null -> runtime.restoreActive()
            ACTION_BOOT -> runtime.startAfterReboot()
            ACTION_STOP -> runtime.stopAllWatched()
            ACTION_RESTART -> {
                val taskId = intent.getStringExtra(EXTRA_TASK_ID)
                AutoStartTaskStore(this).load().firstOrNull { it.id == taskId }?.let { runtime.start(it) }
            }
        }
    }

    private fun buildNotification(count: Int): Notification {
        val stop = PendingIntent.getForegroundService(
            this,
            NOTIFICATION_ID,
            serviceIntent(this, ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(getString(R.string.service_watchdog_channel))
            .setContentText(resources.getQuantityString(R.plurals.service_watchdog_count, count, count))
            .setContentIntent(openApp(this))
            .setOngoing(true)
            .setSilent(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .addAction(0, getString(R.string.service_watchdog_stop), stop)
            .build()
    }

    override fun onDestroy() {
        scope.cancel()
        SessionService.releaseHost()
        unbindService(sessionConnection)
        super.onDestroy()
    }
}
