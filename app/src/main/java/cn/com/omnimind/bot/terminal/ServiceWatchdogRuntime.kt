package cn.com.omnimind.bot.terminal

import android.content.Context
import android.os.SystemClock
import cn.com.omnimind.baselib.util.OmniLog
import com.rk.terminal.service.SessionService
import com.termux.terminal.TerminalSession
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * Carries out the decisions of [ServiceWatchdog] for the whole process. Exits arrive from the
 * session itself; one timer serves every pending restart and health check, and it is only armed
 * while there is one. All state lives on the main thread.
 */
internal class ServiceWatchdogRuntime(
    private val context: Context,
    private val launch: suspend (StoredAutoStartTask) -> EmbeddedTerminalRuntime.BackgroundServiceLaunchResult = {
        EmbeddedTerminalRuntime.launchBackgroundServiceSession(
            context = context,
            sessionId = it.sessionId,
            command = it.command,
            workingDirectory = it.workingDirectory
        )
    },
    private val stopSession: suspend (String) -> Unit = {
        ReTerminalSessionBridge.stopSession(context, it)
    }
) : SessionService.HeadlessSessionListener {
    companion object {
        private const val TAG = "ServiceWatchdog"
        private const val MAX_OUTPUT_LENGTH = 2_000

        @Volatile
        private var instance: ServiceWatchdogRuntime? = null

        fun get(context: Context): ServiceWatchdogRuntime = instance ?: synchronized(this) {
            instance ?: ServiceWatchdogRuntime(context.applicationContext).also {
                SessionService.headlessSessionListener = it
                instance = it
            }
        }
    }

    private val store = AutoStartTaskStore(context)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val watchdog = ServiceWatchdog(SystemClock::elapsedRealtime, System::currentTimeMillis)
    private val sessionLocks = mutableMapOf<String, Mutex>()
    private val lastOutputs = mutableMapOf<String, String>()

    /** The run each session was launched for. A session the watchdog closes itself has none. */
    private val sessionRuns = mutableMapOf<String, Long?>()

    /** Services that were active before the process was killed and are not started again yet. */
    private var pendingRestore = store.activeIds()
    private var timer: Job? = null
    private val activeWatched = MutableStateFlow(0)

    /** Watched services that run or wait for a restart. */
    val activeWatchedCount: StateFlow<Int> = activeWatched.asStateFlow()

    suspend fun status(id: String): Pair<ServiceStatus, String?> = onMain {
        watchdog.status(id) to lastOutputs[id]
    }

    suspend fun start(task: StoredAutoStartTask): EmbeddedTerminalAutoStartManager.TaskRunResult = onMain {
        if (watchdog.isUp(task.id)) {
            return@onMain runResult(task, alreadyRunning = true, message = "后台服务已在运行。")
        }
        ServiceWatchdogService.cancelGaveUp(context, task.id)
        lastOutputs.remove(task.id)
        watchdog.onStart(task.id, task.watchdogConfig())
        changed()
        launchSession(task)
    }

    suspend fun stop(task: StoredAutoStartTask) = onMain {
        // The decision comes first, so an exit that arrives meanwhile cannot restart it.
        val run = watchdog.run(task.id)
        pendingRestore = pendingRestore - task.id
        watchdog.onUserStop(task.id)
        ServiceWatchdogService.cancelGaveUp(context, task.id)
        changed()
        closeRun(task, run)
    }

    suspend fun restart(task: StoredAutoStartTask) = onMain {
        stop(task)
        start(task)
    }

    suspend fun delete(task: StoredAutoStartTask) = onMain {
        stop(task)
        watchdog.forget(task.id)
        lastOutputs.remove(task.id)
    }

    suspend fun onTaskSaved(task: StoredAutoStartTask) = onMain {
        watchdog.updateConfig(task.id, task.watchdogConfig())
        changed()
    }

    /** App start: leaves alone what the user stopped or the watchdog gave up on in this process. */
    suspend fun startEnabled() = onMain {
        ensureForeground()
        startAll { task ->
            if (task.watchdog) (task.enabled || task.id in pendingRestore) && !watchdog.isKnown(task.id)
            else task.enabled
        }
    }

    /** After the process was killed: only the watched services that were active before. */
    suspend fun restoreActive() = onMain {
        startAll { it.watchdog && it.id in pendingRestore }
    }

    suspend fun startAfterReboot() = onMain {
        startAll { it.watchdog && it.enabled }
    }

    suspend fun stopAllWatched() = onMain {
        pendingRestore = emptySet()
        val active = watchdog.activeWatchedIds()
        store.load().filter { it.id in active }.forEach { stop(it) }
    }

    override fun onExited(id: String, session: TerminalSession) {
        val task = takeOwner(id) ?: return
        lastOutputs[task.id] = session.getTranscriptText().orEmpty().trim().takeLast(MAX_OUTPUT_LENGTH)
        watchdog.onExit(task.id, session.exitStatus)
        afterFailure(task)
    }

    override fun onClosed(id: String) {
        val task = takeOwner(id) ?: return
        watchdog.onClosed(task.id)
        changed()
    }

    override fun onAllClosed() {
        pendingRestore = emptySet()
        watchdog.onAllClosed()
        changed()
    }

    /** The service whose current run owned the session that just ended. */
    private fun takeOwner(sessionId: String): StoredAutoStartTask? =
        store.load().firstOrNull { it.sessionId == sessionId }
            ?.takeIf { sessionRuns.remove(it.id) == watchdog.run(it.id) }

    private suspend fun startAll(wanted: (StoredAutoStartTask) -> Boolean) {
        store.load().forEach { listed ->
            // An earlier launch can take a while, and the user can change this service meanwhile.
            val task = store.load().firstOrNull { it.id == listed.id } ?: return@forEach
            val disabledMeanwhile = listed.enabled && !task.enabled
            if (!disabledMeanwhile && wanted(task)) startLogged(task)
        }
        pendingRestore = emptySet()
        changed()
    }

    private suspend fun startLogged(task: StoredAutoStartTask) {
        runCatching { start(task) }.onFailure { error ->
            currentCoroutineContext().ensureActive()
            OmniLog.e(TAG, "Failed to start terminal service: ${task.name}", error)
        }
    }

    private suspend fun launchSession(
        task: StoredAutoStartTask
    ): EmbeddedTerminalAutoStartManager.TaskRunResult {
        val run = watchdog.onLaunching(task.id)
        return lock(task.id).withLock {
            sessionRuns[task.id] = run
            val result = try {
                launch(task)
            } catch (error: Exception) {
                if (error is CancellationException && error !is TimeoutCancellationException) {
                    launchCancelled(task, run)
                } else {
                    launchFailed(task, run, error.message ?: error.javaClass.simpleName)
                }
                throw error
            }
            when {
                !result.started && !result.alreadyRunning -> launchFailed(task, run, result.message)
                watchdog.onLaunched(task.id, run) -> armTimer()
                // Stopped or started anew meanwhile. A newer run launches its own session next.
                else -> closeSession(task)
            }
            runResult(task, result.started, result.alreadyRunning, result.message)
        }
    }

    /** Closes the session of [run], unless a later start owns the session by the time it is free. */
    private suspend fun closeRun(task: StoredAutoStartTask, run: Long?) = lock(task.id).withLock {
        if (watchdog.run(task.id) == run) closeSession(task)
    }

    private suspend fun closeSession(task: StoredAutoStartTask) {
        sessionRuns.remove(task.id)
        stopSession(task.sessionId)
    }

    /** Nobody waits for the launch any more. The service did not fail, so nothing restarts it. */
    private fun launchCancelled(task: StoredAutoStartTask, run: Long?) {
        if (watchdog.run(task.id) != run) return
        watchdog.onUserStop(task.id)
        changed()
    }

    private fun launchFailed(task: StoredAutoStartTask, run: Long?, message: String) {
        if (watchdog.run(task.id) != run) return
        lastOutputs[task.id] = message.takeLast(MAX_OUTPUT_LENGTH)
        watchdog.onExit(task.id, null)
        afterFailure(task)
    }

    private fun afterFailure(task: StoredAutoStartTask) {
        if (watchdog.status(task.id).state == ServiceState.GAVE_UP) {
            ServiceWatchdogService.notifyGaveUp(context, task.id, task.name)
        }
        changed()
    }

    private fun changed() {
        val active = watchdog.activeWatchedIds()
        pendingRestore = pendingRestore.filterNot(watchdog::isKnown).toSet()
        store.saveActiveIds(active + pendingRestore)
        val wasIdle = activeWatched.value == 0
        activeWatched.value = active.size
        if (wasIdle) ensureForeground()
        armTimer()
    }

    private fun ensureForeground() {
        if (activeWatched.value > 0) ServiceWatchdogService.start(context)
    }

    private fun armTimer() {
        timer?.cancel()
        val wakeAt = watchdog.nextWakeAt() ?: return
        timer = scope.launch {
            delay((wakeAt - SystemClock.elapsedRealtime()).coerceAtLeast(0))
            // The work must survive the next armTimer(), which cancels this job.
            scope.launch { runDueWork() }
        }
    }

    private suspend fun runDueWork() {
        val tasks = store.load().associateBy { it.id }
        watchdog.takeDueRestarts().forEach { id ->
            val task = tasks[id]
            if (task == null) watchdog.forget(id)
            else scope.launch { runCatching { launchSession(task) } }
        }
        val checks = watchdog.takeDueHealthChecks()
        armTimer()
        checks.mapNotNull { ticket -> tasks[ticket.id]?.let { ticket to it } }
            .map { (ticket, task) ->
                scope.async { Triple(ticket, task, ServiceHealthProbe.check(context, task)) }
            }
            .awaitAll()
            .forEach { (ticket, task, error) ->
                if (watchdog.onHealthResult(ticket, error)) {
                    lastOutputs[task.id] = error.orEmpty()
                    afterFailure(task)
                    closeRun(task, ticket.run)
                }
            }
    }

    private fun lock(id: String) = sessionLocks.getOrPut(id) { Mutex() }

    private fun runResult(
        task: StoredAutoStartTask,
        started: Boolean = false,
        alreadyRunning: Boolean = false,
        message: String
    ) = EmbeddedTerminalAutoStartManager.TaskRunResult(
        taskId = task.id,
        started = started,
        alreadyRunning = alreadyRunning,
        message = message,
        sessionId = task.sessionId
    )

    /** Runs in the scope of the process: a caller that goes away must not cut a launch short. */
    private suspend fun <T> onMain(block: suspend () -> T): T = scope.async { block() }.await()
}
