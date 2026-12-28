package cn.com.omnimind.bot.terminal

import android.app.Application
import android.os.Looper
import com.termux.terminal.TerminalSession
import java.time.Duration
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.Mockito
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [29], application = Application::class, manifest = Config.NONE)
class ServiceWatchdogRuntimeTest {
    private val context = RuntimeEnvironment.getApplication()
    private val store = AutoStartTaskStore(context)
    private val ui = CoroutineScope(Dispatchers.Main.immediate)
    private val task = StoredAutoStartTask("a", "a", "run", watchdog = true)

    /** One gate per launch; a launch creates its session when the gate opens. */
    private val launches = mutableListOf<CompletableDeferred<Unit>>()
    private val commands = mutableListOf<String>()
    private var gated = false
    private val sessions = mutableSetOf<String>()
    private val runtime: ServiceWatchdogRuntime = newRuntime()

    private fun newRuntime(): ServiceWatchdogRuntime {
        lateinit var created: ServiceWatchdogRuntime
        created = ServiceWatchdogRuntime(
            context,
            launch = {
                val gate = CompletableDeferred<Unit>()
                launches += gate
                commands += it.command
                if (gated) gate.await()
                val fresh = sessions.add(it.sessionId)
                EmbeddedTerminalRuntime.BackgroundServiceLaunchResult(it.sessionId, fresh, !fresh, "", "", "")
            },
            // Like the terminal service, a close reports back before it returns.
            stopSession = { if (sessions.remove(it)) created.onClosed(it) }
        )
        return created
    }

    private fun state(id: String = "a", of: ServiceWatchdogRuntime = runtime): ServiceState {
        var result: ServiceState? = null
        ui.launch { result = of.status(id).first.state }
        return requireNotNull(result)
    }

    private fun pass(seconds: Long) =
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(seconds))

    private fun exit(code: Int, of: ServiceWatchdogRuntime = runtime) {
        val session = Mockito.mock(TerminalSession::class.java)
        Mockito.`when`(session.exitStatus).thenReturn(code)
        sessions.remove(task.sessionId)
        of.onExited(task.sessionId, session)
    }

    @After
    fun tearDown() = ui.cancel()

    @Test
    fun startAfterAStopDuringASlowLaunchEndsRunning() {
        store.save(listOf(task))
        gated = true
        ui.launch { runtime.start(task) }
        ui.launch { runtime.stop(task) }
        ui.launch { runtime.start(task) }
        launches[0].complete(Unit)
        assertEquals("the outdated session is replaced", 2, launches.size)
        launches[1].complete(Unit)
        assertEquals(ServiceState.RUNNING, state())
        assertEquals(setOf(task.sessionId), sessions)
    }

    @Test
    fun stopDuringASlowLaunchLeavesNoSession() {
        store.save(listOf(task))
        gated = true
        ui.launch { runtime.start(task) }
        ui.launch { runtime.stop(task) }
        launches[0].complete(Unit)
        assertEquals(ServiceState.STOPPED, state())
        assertTrue(sessions.isEmpty())
    }

    @Test
    fun healthChecksWaitForASlowLaunch() {
        val checked = task.copy(
            healthType = StoredAutoStartTask.HEALTH_TCP, healthTarget = "1",
            healthIntervalSeconds = 30, healthFailureThreshold = 1
        )
        store.save(listOf(checked))
        gated = true
        ui.launch { runtime.start(checked) }
        pass(300)
        Thread.sleep(300)
        pass(0)
        assertEquals(ServiceState.RUNNING, state())
        launches.single().complete(Unit)
        assertEquals(ServiceState.RUNNING, state())
        assertEquals(setOf(task.sessionId), sessions)
    }

    @Test
    fun aCallerThatGoesAwayDoesNotCancelTheLaunch() {
        store.save(listOf(task))
        gated = true
        val screen: Job = ui.launch { runtime.startEnabled() }
        screen.cancel()
        launches.single().complete(Unit)
        assertEquals(ServiceState.RUNNING, state())
        assertEquals(setOf(task.sessionId), sessions)
    }

    @Test
    fun cancelledLaunchIsNoServiceFailure() {
        store.save(listOf(task))
        gated = true
        ui.launch { runCatching { runtime.start(task) } }
        launches.single().cancel()
        assertEquals(ServiceState.STOPPED, state())
        pass(60)
        assertEquals(1, launches.size)
    }

    @Test
    fun appOpenRestoresWatchedServicesThatWereStartedByHand() {
        store.save(listOf(
            task.copy(enabled = false), task.copy(id = "b"), task.copy(id = "idle", enabled = false)
        ))
        store.saveActiveIds(setOf("a", "b"))
        val restarted = newRuntime()
        gated = true
        ui.launch { restarted.startEnabled() }
        assertEquals("a kill in between loses nothing", setOf("a", "b"), store.activeIds())
        launches[0].complete(Unit)
        launches[1].complete(Unit)
        assertEquals(ServiceState.RUNNING, state("a", restarted))
        assertEquals(ServiceState.RUNNING, state("b", restarted))
        assertEquals(ServiceState.STOPPED, state("idle", restarted))
        assertEquals(setOf("a", "b"), store.activeIds())
    }

    @Test
    fun aKillWhileRestoringKeepsTheRemainingServices() {
        store.save(listOf(task, task.copy(id = "b")))
        store.saveActiveIds(setOf("a", "b"))
        val restarted = newRuntime()
        gated = true
        ui.launch { restarted.restoreActive() }
        assertEquals(1, launches.size)
        assertEquals(setOf("a", "b"), store.activeIds())
    }

    @Test
    fun changesDuringASlowStartApplyToTheServicesAfterIt() {
        val tasks = listOf("a", "deleted", "disabled", "edited", "z").map { task.copy(id = it, command = it) }
        store.save(tasks)
        store.saveActiveIds(setOf("disabled"))
        val restarted = newRuntime()
        gated = true
        ui.launch { restarted.startEnabled() }
        assertEquals(listOf("a"), commands)
        store.save(tasks.filterNot { it.id == "deleted" }.map {
            when (it.id) {
                "disabled" -> it.copy(enabled = false)
                "edited" -> it.copy(command = "new")
                else -> it
            }
        })
        gated = false
        launches.single().complete(Unit)
        assertEquals(listOf("a", "new", "z"), commands)
        assertEquals(setOf("a", "edited", "z"), store.activeIds())
    }

    @Test
    fun onlyACrashRestartsTheService() {
        store.save(listOf(task))
        ui.launch { runtime.start(task) }
        exit(1)
        assertEquals(ServiceState.RESTARTING, state())
        pass(5)
        assertEquals(ServiceState.RUNNING, state())
        exit(0)
        assertEquals(ServiceState.STOPPED, state())
        pass(600)
        assertEquals(2, launches.size)
    }

    @Test
    fun closeAllAlsoStopsAServiceThatWaitsForItsRestart() {
        store.save(listOf(task))
        ui.launch { runtime.start(task) }
        exit(1)
        runtime.onAllClosed()
        assertEquals(ServiceState.STOPPED, state())
        pass(600)
        assertEquals(1, launches.size)
        assertTrue(store.activeIds().isEmpty())
    }
}
