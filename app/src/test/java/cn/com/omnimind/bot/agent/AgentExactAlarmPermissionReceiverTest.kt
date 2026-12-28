package cn.com.omnimind.bot.agent

import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import org.junit.Assert.assertEquals
import org.junit.Test
import org.mockito.Mockito.*

class AgentExactAlarmPermissionReceiverTest {
    @Test
    fun `permission change reschedules reminders and scheduled tasks`() {
        val context = mock(Context::class.java)
        `when`(context.applicationContext).thenReturn(context)
        val intent = mock(Intent::class.java)
        `when`(intent.action)
            .thenReturn(AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED)
        mockConstruction(AgentAlarmToolService::class.java).use { reminders ->
            mockConstruction(WorkspaceScheduledTaskScheduler::class.java).use { tasks ->
                AgentExactAlarmPermissionReceiver().onReceive(context, intent)
                assertEquals(1, reminders.constructed().size)
                assertEquals(1, tasks.constructed().size)
                verify(tasks.constructed().single()).rescheduleAllEnabled()
            }
        }
    }
}
