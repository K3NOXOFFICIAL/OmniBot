package cn.com.omnimind.bot.agent

import android.app.Application
import android.content.Intent
import cn.com.omnimind.bot.task.runtime.TaskRuntime
import cn.com.omnimind.bot.task.runtime.TaskRuntimeService
import cn.com.omnimind.bot.util.TaskRuntimeSettings
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.Mockito.mockConstruction
import org.mockito.Mockito.withSettings
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class WorkspaceScheduledTaskReceiverTest {
    private val application = RuntimeEnvironment.getApplication()

    /** Delivers the start command that the app sent last, as Android does later on the main thread. */
    private fun deliverStart(startId: Int) =
        Robolectric.buildService(TaskRuntimeService::class.java, shadowOf(application).nextStartedService)
            .create().startCommand(0, startId)

    @Test
    fun `the broadcast ends at once and the service lives as long as the run`() {
        val running = CountDownLatch(1)
        val finishRun = CountDownLatch(1)
        val blocking = withSettings().defaultAnswer {
            if (it.method.name == "onAlarmTriggered") {
                running.countDown()
                finishRun.await(10, TimeUnit.SECONDS)
            }
            null
        }
        val receiver = WorkspaceScheduledTaskReceiver()
        mockConstruction(WorkspaceScheduledTaskScheduler::class.java, blocking).use {
            receiver.onReceive(
                application,
                Intent(WorkspaceScheduledTaskScheduler.ACTION_SCHEDULED_TASK_TRIGGER)
                    .putExtra(WorkspaceScheduledTaskScheduler.EXTRA_TASK_ID, "daily"),
            )
        }
        assertFalse(shadowOf(receiver).wentAsync())
        assertTrue(running.await(10, TimeUnit.SECONDS))
        val service = deliverStart(1)
        assertFalse(shadowOf(service.get()).isStoppedBySelf)

        finishRun.countDown()
        val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(10)
        while (!shadowOf(service.get()).isStoppedBySelf && System.nanoTime() < deadline) Thread.sleep(10)
        assertTrue(shadowOf(service.get()).isStoppedBySelf)
        service.destroy()
    }

    private fun field(owner: Any, name: String): Any =
        owner.javaClass.getDeclaredField(name).apply { isAccessible = true }.get(owner)!!

    @Test
    fun `a second trigger during a run leaves the first runtime id active`() {
        val activeCount = field(TaskRuntimeSettings, "activeTaskCount") as AtomicInteger
        fun awaitActive(count: Int) {
            val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(10)
            while (activeCount.get() != count && System.nanoTime() < deadline) Thread.sleep(10)
            assertEquals(count, activeCount.get())
        }
        fun runtimeIds() = (field(TaskRuntime, "activeTaskIds") as Set<*>).map { it.toString() }
            .filter { it.startsWith("schedule_overlap") }
        val before = activeCount.get()
        val calls = AtomicInteger()
        val running = CountDownLatch(1)
        val finishRun = CountDownLatch(1)
        val firstBlocks = withSettings().defaultAnswer {
            if (it.method.name == "onAlarmTriggered" && calls.incrementAndGet() == 1) {
                running.countDown()
                finishRun.await(10, TimeUnit.SECONDS)
            }
            null
        }
        val trigger = Intent(WorkspaceScheduledTaskScheduler.ACTION_SCHEDULED_TASK_TRIGGER)
            .putExtra(WorkspaceScheduledTaskScheduler.EXTRA_TASK_ID, "overlap")
        mockConstruction(WorkspaceScheduledTaskScheduler::class.java, firstBlocks).use {
            WorkspaceScheduledTaskReceiver().onReceive(application, trigger)
            assertTrue(running.await(10, TimeUnit.SECONDS))
            val first = runtimeIds().single()
            WorkspaceScheduledTaskReceiver().onReceive(application, trigger)
            awaitActive(before + 1)
            assertEquals(2, calls.get())
            assertEquals(listOf(first), runtimeIds())
        }
        finishRun.countDown()
        awaitActive(before)
        assertEquals(emptyList<String>(), runtimeIds())
    }

    @Test
    fun `a run that fails before the service is up does not stop it before startForeground`() {
        TaskRuntime.start(application, "fast")
        TaskRuntime.finish(application, "fast")
        assertNull(shadowOf(application).nextStoppedService)

        val service = deliverStart(1)
        assertNotNull(shadowOf(service.get()).lastForegroundNotification)
        assertTrue(shadowOf(service.get()).isStoppedBySelf)
        service.destroy()
    }
}
