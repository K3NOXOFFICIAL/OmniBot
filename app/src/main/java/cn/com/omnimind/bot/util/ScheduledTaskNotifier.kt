package cn.com.omnimind.bot.util

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import cn.com.omnimind.baselib.i18n.LocalizedText
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.R
import cn.com.omnimind.bot.activity.MainActivity

/** Notifications of scheduled runs, which the user does not watch. */
object ScheduledTaskNotifier {
    private const val TAG = "ScheduledTaskNotifier"
    private const val CHANNEL_ID = "scheduled_subagent_tasks_v1"

    /** The run waits for the answer, so this ignores the task's completion notification switch. */
    fun notifyApprovalRequired(
        context: Context,
        title: String,
        conversationId: Long,
        conversationMode: String
    ) {
        // A failed notification must not end the event loop of the run.
        runCatching { post(context, title, conversationId, conversationMode) }.onFailure {
            OmniLog.w(TAG, "approval notification failed: ${it.message}")
        }
    }

    private fun post(
        context: Context,
        title: String,
        conversationId: Long,
        conversationMode: String
    ) {
        val notificationManagerCompat = NotificationManagerCompat.from(context)
        if (!notificationManagerCompat.areNotificationsEnabled()) {
            OmniLog.w(TAG, "skip notification: app notifications disabled")
            return
        }
        if (
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            OmniLog.w(TAG, "skip notification: permission denied")
            return
        }
        val defaultTitle = LocalizedText("SubAgent 定时任务", "SubAgent Scheduled Task").resolve(context)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    defaultTitle,
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description = LocalizedText(
                        "SubAgent 定时任务需要你确认时通知",
                        "Notifications for scheduled SubAgent runs that need your approval"
                    ).resolve(context)
                }
            )
        }
        val intent = Intent(context, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            )
            putExtra("route", TaskCompletionNavigator.buildChatRoute(conversationId, conversationMode))
            putExtra("needClear", false)
        }
        // One per run: a later request replaces the notification of the earlier one.
        val notificationId = "scheduled_subagent_$conversationId".hashCode()
        val pendingIntent = PendingIntent.getActivity(
            context,
            notificationId,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag()
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title.ifBlank { defaultTitle })
            .setContentText(
                LocalizedText(
                    "任务需要你的确认，点击处理。",
                    "The task needs your approval. Tap to answer."
                ).resolve(context)
            )
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .build()
        notificationManagerCompat.notify(notificationId, notification)
    }

    private fun immutableFlag(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE
        } else {
            0
        }
    }
}
