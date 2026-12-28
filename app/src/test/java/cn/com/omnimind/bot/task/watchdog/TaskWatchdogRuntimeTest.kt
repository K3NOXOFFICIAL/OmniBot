package cn.com.omnimind.bot.task.watchdog

import android.app.AlarmManager
import android.app.Application
import android.content.Context
import android.content.Intent
import cn.com.omnimind.bot.agent.WorkspaceScheduleBootReceiver
import cn.com.omnimind.bot.task.runtime.TaskRuntime
import cn.com.omnimind.bot.task.runtime.TaskRuntimeService
import cn.com.omnimind.bot.util.TaskRuntimeSettings
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class TaskWatchdogRuntimeTest {
    private val application = RuntimeEnvironment.getApplication()
    private val scopes = mutableListOf<CoroutineScope>()
    private val processes = mutableListOf<TaskWatchdogRuntime>()
    private val resumed = CompletableDeferred<WatchedTask>()
    private val stopped = CopyOnWriteArrayList<Long>()
    private val prompt = mapOf(
        "conversationId" to 7, "text" to "build it", "agentId" to "claude", "requestId" to "r1",
        "sandboxPolicy" to mapOf("type" to "workspaceWrite"), "requireApproval" to true,
        "terminalEnvironment" to mapOf("API_KEY" to "secret-value"),
    )

    private fun process(resume: suspend (WatchedTask) -> Unit = { resumed.complete(it) }): TaskWatchdogRuntime {
        val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO).also(scopes::add)
        return TaskWatchdogRuntime(application, scope, resume, { stopped += it }).also { it.update() }
            .also(processes::add)
    }

    private fun preferences() = application.getSharedPreferences("task_watchdog", Context.MODE_PRIVATE)
    private fun stored() = preferences().getString("tasks_v1", null)
    private fun alarm() = shadowOf(application.getSystemService(AlarmManager::class.java)).nextScheduledAlarm

    /** The time until a continuation is over. */
    private fun skipDelay() {
        preferences().edit().putString("tasks_v1", stored()!!.replace(Regex("\"resumeAt\":\\d+"), "\"resumeAt\":1")).commit()
    }

    @After
    fun stop() {
        // The lease is shared by all tests of this process.
        processes.forEach { it.forget(7) }
        scopes.forEach { it.cancel() }
    }

    @Test
    fun `a killed process continues its task with the same rights`() = runBlocking {
        val running = CompletableDeferred<Unit>()
        val first = process()
        scopes.last().launch { first.watch(prompt) { running.complete(Unit); CompletableDeferred<Unit>().await() } }
        withTimeout(10_000) { running.await() }
        assertNotNull(alarm())
        assertFalse(TaskRuntime.isIdle())
        assertFalse("credentials on disk", stored()!!.contains("secret-value"))

        // Nothing of the first process runs any more; its prompt never ends.
        val atDeath = stored()
        first.stopAll()
        scopes.last().cancel()
        preferences().edit().putString("tasks_v1", atDeath).commit()
        process()
        scopes.last().cancel()
        skipDelay()
        process()
        val task = withTimeout(10_000) { resumed.await() }
        assertEquals("build it", task.request)
        assertEquals(mapOf("type" to "workspaceWrite"), task.options["sandboxPolicy"])
        assertEquals(true, task.options["requireApproval"])
        assertFalse("requestId" in task.options)
    }

    @Test
    fun `the lease and the alarm last from the interruption to the end`() = runBlocking {
        val runtime = process()
        val end = mapOf("status" to "error", "error" to "Connection reset")
        assertEquals(end, runtime.watch(prompt) { end })
        assertFalse(TaskRuntime.isIdle())
        assertTrue(TaskRuntimeSettings.hasActiveTasks())
        assertNotNull(alarm())

        runtime.watch(prompt) { mapOf("status" to "end_turn") }
        assertTrue(TaskRuntime.isIdle())
        assertFalse(TaskRuntimeSettings.hasActiveTasks())
        assertNull(alarm())
        assertNull(stored())
    }

    @Test
    fun `a prompt that the app cancelled continues, one that the user stopped does not`() = runBlocking {
        val runtime = process()
        runCatching { runtime.watch(prompt) { throw CancellationException("runtime disconnected") } }
        assertTrue(stored()!!.contains("resumeAt"))
        runCatching { runtime.watch(prompt) { runtime.forget(7); throw CancellationException("stop") } }
        assertNull(stored())
    }

    @Test
    fun `stopping all tasks cancels the running prompt and leaves nothing to continue`() = runBlocking {
        val runtime = process()
        val running = CompletableDeferred<Unit>()
        val end = CompletableDeferred<Map<String, String>>()
        val job = scopes.last().launch { runtime.watch(prompt) { running.complete(Unit); end.await() } }
        withTimeout(10_000) { running.await() }
        runtime.stopAll()
        end.complete(mapOf("status" to "error", "error" to "Connection reset"))
        job.join()
        withTimeout(10_000) { while (stopped.isEmpty()) kotlinx.coroutines.delay(5) }
        assertEquals(listOf(7L), stopped.toList())
        assertNull(stored())
        assertTrue(TaskRuntime.isIdle())
    }

    @Test
    fun `a new message wins over a continuation whose Agent still starts`() = runBlocking {
        process().watch(prompt) { mapOf("error" to "Connection reset") }
        skipDelay()
        val starting = CompletableDeferred<Unit>()
        val cancelled = CompletableDeferred<Unit>()
        lateinit var runtime: TaskWatchdogRuntime
        runtime = process {
            runtime.watch(it.options + mapOf("conversationId" to 7L, "text" to "continue", "resumedByWatchdog" to true)) {
                starting.complete(Unit)
                try { CompletableDeferred<Unit>().await() } finally { cancelled.complete(Unit) }
            }
        }
        withTimeout(10_000) { starting.await() }
        runtime.watch(prompt + ("text" to "something else")) {
            assertTrue(cancelled.isCompleted)
            assertTrue(stored()!!.contains("something else"))
            mapOf("status" to "end_turn")
        }
        assertNull(stored())
    }

    @Test
    fun `stopping a task whose Agent still starts cancels its prompt`() = runBlocking {
        val runtime = process()
        val starting = CompletableDeferred<Unit>()
        val job = scopes.last().launch { runtime.watch(prompt) { starting.complete(Unit); CompletableDeferred<Unit>().await() } }
        withTimeout(10_000) { starting.await() }
        runtime.forget(7, hasTurn = false)
        withTimeout(10_000) { job.join() }
        assertNull(stored())
        assertTrue(TaskRuntime.isIdle())
    }

    @Test
    fun `a second message leaves a continuation alone that already works`() = runBlocking {
        process().watch(prompt) { mapOf("error" to "Connection reset") }
        skipDelay()
        val working = CompletableDeferred<Unit>()
        val finish = CompletableDeferred<Map<String, String>>()
        lateinit var runtime: TaskWatchdogRuntime
        runtime = process {
            runtime.watch(it.options + mapOf("conversationId" to 7L, "text" to "continue", "resumedByWatchdog" to true)) {
                working.complete(Unit)
                finish.await()
            }
        }
        withTimeout(10_000) { working.await() }
        runCatching { runtime.watch(prompt + ("text" to "second"), hasTurn = { true }) { error("already has an active turn") } }
        assertTrue(stored()!!.contains("build it"))
        finish.complete(mapOf("status" to "end_turn"))
        withTimeout(10_000) { while (stored() != null) kotlinx.coroutines.delay(5) }
    }

    @Test
    fun `Stop also works while a new message waits for the old continuation to end`() = runBlocking {
        process().watch(prompt) { mapOf("error" to "Connection reset") }
        skipDelay()
        val starting = CompletableDeferred<Unit>()
        val ending = CompletableDeferred<Unit>()
        val release = CompletableDeferred<Unit>()
        lateinit var runtime: TaskWatchdogRuntime
        runtime = process {
            runtime.watch(it.options + mapOf("conversationId" to 7L, "text" to "continue", "resumedByWatchdog" to true)) {
                starting.complete(Unit)
                try { CompletableDeferred<Unit>().await() } finally {
                    withContext(NonCancellable) { ending.complete(Unit); release.await() }
                }
            }
        }
        withTimeout(10_000) { starting.await() }
        var sent = false
        val message = scopes.last().launch { runtime.watch(prompt) { sent = true; mapOf("status" to "end_turn") } }
        withTimeout(10_000) { ending.await() }
        runtime.forget(7, hasTurn = false)
        release.complete(Unit)
        withTimeout(10_000) { message.join() }
        assertFalse(sent)
        assertNull(stored())
    }

    @Test
    fun `the broadcasts after a reboot and an update ask for the service`() {
        // A new process has no instance; another test of this one can have left its own.
        val instance = TaskWatchdogRuntime::class.java.getDeclaredField("instance").apply { isAccessible = true }
        for (action in listOf(Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED)) {
            instance.set(null, null)
            TaskWatchdogStore(application).save(listOf(WatchedTask(7, "build it", emptyMap(), System.currentTimeMillis())))
            while (shadowOf(application).nextStartedService != null) Unit
            try {
                WorkspaceScheduleBootReceiver().onReceive(application, Intent(action))
                val started = generateSequence { shadowOf(application).nextStartedService }.map { it.component?.className }
                assertTrue(action, TaskRuntimeService::class.java.name in started)
            } finally {
                TaskWatchdogRuntime.get(application).forget(7)
                instance.set(null, null)
            }
        }
    }

    @Test
    fun `a prompt whose caller handles failures is not watched`() = runBlocking {
        val runtime = process()
        runtime.watch(prompt + (AUTO_RESUME_ARG to false)) { args ->
            assertFalse(AUTO_RESUME_ARG in args)
            assertNull(stored())
            mapOf("error" to "Connection reset")
        }
        assertNull(stored())
    }
}
