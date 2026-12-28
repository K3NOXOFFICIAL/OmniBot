package cn.com.omnimind.bot.terminal

internal enum class ServiceState(val wire: String) {
    STOPPED("stopped"),
    RUNNING("running"),
    UNHEALTHY("unhealthy"),
    RESTARTING("restarting"),
    GAVE_UP("gaveUp")
}

internal data class WatchdogConfig(
    val enabled: Boolean,
    val restartDelayMs: Long = 5_000,
    val maxRestarts: Int = 5,
    val windowMs: Long = 600_000,
    val hasHealthCheck: Boolean = false,
    val healthIntervalMs: Long = 60_000,
    val healthFailureThreshold: Int = 3
)

internal data class ServiceStatus(
    val state: ServiceState = ServiceState.STOPPED,
    val restartCount: Int = 0,
    val lastExitAt: Long? = null,
    val lastExitCode: Int? = null,
    val lastHealthError: String? = null
)

/**
 * Restart, backoff and health decisions for terminal services. It starts nothing and reads
 * no Android state; [now] is monotonic, [wallClock] only stamps what the user sees.
 * Not thread-safe: [ServiceWatchdogRuntime] owns it on the main thread.
 */
internal class ServiceWatchdog(
    private val now: () -> Long,
    private val wallClock: () -> Long = now
) {
    companion object {
        const val MAX_BACKOFF_MS = 300_000L

        /** Checks due this soon join the current batch, so one wake-up serves several services. */
        const val HEALTH_BATCH_SLACK_MS = 15_000L
        private const val MAX_BACKOFF_SHIFT = 20
    }

    data class HealthCheckTicket(val id: String, val run: Long)

    private class Entry(var config: WatchdogConfig) {
        var status = ServiceStatus()
        var run = 0L
        var startedAt = 0L
        var launching = false
        var healthyUntil = 0L
        var attempt = 0
        var restartAt = 0L
        var healthAt = 0L
        var healthFailures = 0

        val up get() = status.state == ServiceState.RUNNING || status.state == ServiceState.UNHEALTHY
        val active get() = up || status.state == ServiceState.RESTARTING
        val checksHealth get() = up && !launching && config.enabled && config.hasHealthCheck
    }

    private val entries = linkedMapOf<String, Entry>()
    private var runs = 0L

    fun status(id: String): ServiceStatus = entries[id]?.status ?: ServiceStatus()

    /** True once the service was started in this process, whatever became of it. */
    fun isKnown(id: String): Boolean = id in entries

    /** Identifies one start of the service, so late events of an earlier one can be told apart. */
    fun run(id: String): Long? = entries[id]?.run

    fun isUp(id: String): Boolean = entries[id]?.up == true

    fun activeWatchedIds(): Set<String> =
        entries.filterValues { it.config.enabled && it.active }.keys.toSet()

    /** The user, the app start or a restore asked for the service: the restart budget is fresh. */
    fun onStart(id: String, config: WatchdogConfig) {
        val previous = status(id)
        val entry = Entry(config)
        entry.status = ServiceStatus(
            lastExitAt = previous.lastExitAt,
            lastExitCode = previous.lastExitCode
        )
        entries[id] = entry
        markUp(entry)
    }

    /** A launch can take a while. Health checks wait until [onLaunched]. */
    fun onLaunching(id: String): Long? {
        val entry = entries[id] ?: return null
        entry.launching = true
        return entry.run
    }

    /** Returns false when [run] is no longer wanted, so its session has to go. */
    fun onLaunched(id: String, run: Long?): Boolean {
        val entry = entries[id]?.takeIf { it.run == run && it.up } ?: return false
        entry.launching = false
        startClocks(entry)
        return true
    }

    /**
     * The process ended by itself, or could not be started ([exitCode] is null). A normal end is
     * the service's own decision; anything else, also an unknown exit code, is a crash.
     */
    fun onExit(id: String, exitCode: Int?) {
        val entry = entries[id]?.takeIf { it.up } ?: return
        entry.status = entry.status.copy(lastExitAt = wallClock(), lastExitCode = exitCode)
        if (exitCode == 0) onUserStop(id) else fail(entry)
    }

    /** The session was closed on purpose, so the service stays down. */
    fun onClosed(id: String) {
        if (isUp(id)) onUserStop(id)
    }

    fun onUserStop(id: String) {
        val entry = entries[id] ?: return
        entry.status = entry.status.copy(state = ServiceState.STOPPED)
    }

    /** Also reaches services without a session: those that launch or wait for a restart. */
    fun onAllClosed() {
        entries.filterValues { it.active }.keys.forEach(::onUserStop)
    }

    fun forget(id: String) {
        entries.remove(id)
    }

    /** Applies edited settings without touching the running process. */
    fun updateConfig(id: String, config: WatchdogConfig) {
        val entry = entries[id] ?: return
        entry.config = config
        entry.healthFailures = 0
        entry.healthAt = now() + config.healthIntervalMs
        if (entry.status.state == ServiceState.UNHEALTHY) {
            entry.status = entry.status.copy(state = ServiceState.RUNNING)
        }
        if (!config.enabled && entry.status.state == ServiceState.RESTARTING) onUserStop(id)
    }

    /** Returns true when the failure used up the threshold and the process must be replaced. */
    fun onHealthResult(ticket: HealthCheckTicket, error: String?): Boolean {
        val entry = entries[ticket.id]?.takeIf { it.run == ticket.run && it.checksHealth } ?: return false
        if (error == null) {
            entry.healthFailures = 0
            entry.healthyUntil = now()
            entry.status = entry.status.copy(state = ServiceState.RUNNING, lastHealthError = null)
            return false
        }
        entry.healthFailures++
        entry.status = entry.status.copy(state = ServiceState.UNHEALTHY, lastHealthError = error)
        if (entry.healthFailures < entry.config.healthFailureThreshold) return false
        fail(entry)
        return true
    }

    /** Services whose backoff has elapsed. They count as started once they are returned. */
    fun takeDueRestarts(): List<String> {
        val due = entries.filterValues {
            it.status.state == ServiceState.RESTARTING && it.restartAt <= now()
        }
        due.values.forEach(::markUp)
        return due.keys.toList()
    }

    fun takeDueHealthChecks(): List<HealthCheckTicket> {
        val time = now()
        val candidates = entries.filterValues { it.checksHealth }
        if (candidates.values.none { it.healthAt <= time }) return emptyList()
        return candidates.filterValues { it.healthAt <= time + HEALTH_BATCH_SLACK_MS }
            .map { (id, entry) ->
                entry.healthAt = time + entry.config.healthIntervalMs
                HealthCheckTicket(id, entry.run)
            }
    }

    /** The next moment that needs a timer, or null when nothing has to wake up. */
    fun nextWakeAt(): Long? = entries.values.mapNotNull {
        when {
            it.status.state == ServiceState.RESTARTING -> it.restartAt
            it.checksHealth -> it.healthAt
            else -> null
        }
    }.minOrNull()

    private fun markUp(entry: Entry) {
        entry.run = ++runs
        startClocks(entry)
        entry.status = entry.status.copy(state = ServiceState.RUNNING)
    }

    private fun startClocks(entry: Entry) {
        entry.startedAt = now()
        entry.healthyUntil = entry.startedAt
        entry.healthFailures = 0
        entry.healthAt = entry.startedAt + entry.config.healthIntervalMs
    }

    private fun fail(entry: Entry) {
        val config = entry.config
        if (!config.enabled) {
            entry.status = entry.status.copy(state = ServiceState.STOPPED)
            return
        }
        val time = now()
        // Only healthy time earns a new budget. Backoff and failing checks can outlast the window.
        val healthyUntil = if (entry.healthFailures > 0) entry.healthyUntil else time
        if (healthyUntil - entry.startedAt >= config.windowMs) entry.attempt = 0
        if (entry.attempt >= config.maxRestarts) {
            entry.status = entry.status.copy(state = ServiceState.GAVE_UP)
            return
        }
        val shift = entry.attempt.coerceAtMost(MAX_BACKOFF_SHIFT)
        entry.restartAt = time + (config.restartDelayMs shl shift).coerceAtMost(MAX_BACKOFF_MS)
        entry.attempt++
        entry.status = entry.status.copy(
            state = ServiceState.RESTARTING,
            restartCount = entry.status.restartCount + 1
        )
    }
}
