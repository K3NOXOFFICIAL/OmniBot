package cn.com.omnimind.bot.terminal

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ServiceWatchdogTest {
    private var time = 1_000L
    private val watchdog = ServiceWatchdog(now = { time })
    private val config = WatchdogConfig(enabled = true)

    private fun state(id: String = "a") = watchdog.status(id).state

    /** Fails the service, waits out the backoff and returns how long it was. */
    private fun crashAndRestart(): Long {
        watchdog.onExit("a", 1)
        assertEquals(ServiceState.RESTARTING, state())
        val delay = requireNotNull(watchdog.nextWakeAt()) - time
        time += delay - 1
        assertTrue(watchdog.takeDueRestarts().isEmpty())
        time += 1
        assertEquals(listOf("a"), watchdog.takeDueRestarts())
        assertEquals(ServiceState.RUNNING, state())
        return delay
    }

    @Test
    fun exitRestartsAWatchedServiceAndRecordsIt() {
        watchdog.onStart("a", config)
        assertEquals(5_000L, crashAndRestart())
        val status = watchdog.status("a")
        assertEquals(1, status.restartCount)
        assertEquals(1, status.lastExitCode)
        assertEquals(1_000L, status.lastExitAt)
    }

    @Test
    fun exitWithoutWatchdogStaysStopped() {
        watchdog.onStart("a", config.copy(enabled = false))
        watchdog.onExit("a", 0)
        assertEquals(ServiceState.STOPPED, state())
        assertNull(watchdog.nextWakeAt())
        assertTrue(watchdog.activeWatchedIds().isEmpty())
    }

    @Test
    fun backoffDoublesUpToFiveMinutes() {
        watchdog.onStart("a", config.copy(maxRestarts = 100, windowMs = 86_400_000))
        assertEquals(
            listOf(5_000L, 10_000L, 20_000L, 40_000L, 80_000L, 160_000L, 300_000L, 300_000L),
            List(8) { crashAndRestart() }
        )
    }

    @Test
    fun givesUpAfterMaxRestartsInTheWindow() {
        watchdog.onStart("a", config)
        repeat(5) { crashAndRestart() }
        watchdog.onExit("a", 1)
        assertEquals(ServiceState.GAVE_UP, state())
        assertNull(watchdog.nextWakeAt())
        assertTrue(watchdog.activeWatchedIds().isEmpty())
        watchdog.onStart("a", config)
        assertEquals(5_000L, crashAndRestart())
    }

    @Test
    fun stableRunResetsTheBudgetAndTheBackoff() {
        watchdog.onStart("a", config)
        repeat(5) { crashAndRestart() }
        time += config.windowMs
        assertEquals(5_000L, crashAndRestart())
        assertEquals(10_000L, crashAndRestart())
    }

    @Test
    fun userStopNeverRestarts() {
        watchdog.onStart("a", config)
        watchdog.onUserStop("a")
        watchdog.onExit("a", 137)
        assertEquals(ServiceState.STOPPED, state())
        assertNull(watchdog.nextWakeAt())

        watchdog.onStart("a", config)
        watchdog.onExit("a", 1)
        watchdog.onUserStop("a")
        time += 600_000
        assertTrue(watchdog.takeDueRestarts().isEmpty())

        watchdog.onStart("a", config)
        watchdog.onClosed("a")
        assertEquals(ServiceState.STOPPED, state())
    }

    @Test
    fun deletedServiceNeverRestarts() {
        watchdog.onStart("a", config)
        watchdog.onExit("a", 1)
        watchdog.forget("a")
        time += 600_000
        assertTrue(watchdog.takeDueRestarts().isEmpty())
        watchdog.onExit("a", 1)
        assertNull(watchdog.nextWakeAt())
    }

    @Test
    fun onlyConsecutiveHealthFailuresReachTheThreshold() {
        watchdog.onStart("a", config.copy(hasHealthCheck = true))
        fun check(error: String?): Boolean {
            time = requireNotNull(watchdog.nextWakeAt())
            return watchdog.onHealthResult(watchdog.takeDueHealthChecks().single(), error)
        }
        assertFalse(check("refused"))
        assertEquals(ServiceState.UNHEALTHY, state())
        assertFalse(check("refused"))
        assertFalse(check(null))
        assertEquals(ServiceState.RUNNING, state())
        assertFalse(check("refused"))
        assertFalse(check("refused"))
        assertTrue(check("refused"))
        assertEquals(ServiceState.RESTARTING, state())
        assertEquals("refused", watchdog.status("a").lastHealthError)
    }

    @Test
    fun healthResultOfAnEarlierRunIsIgnored() {
        watchdog.onStart("a", config.copy(hasHealthCheck = true, healthFailureThreshold = 1))
        time += 60_000
        val stale = watchdog.takeDueHealthChecks().single()
        crashAndRestart()
        assertFalse(watchdog.onHealthResult(stale, "refused"))
        assertEquals(ServiceState.RUNNING, state())
    }

    @Test
    fun nearbyHealthChecksShareOneWakeUpAndOthersNeedNone() {
        val checked = config.copy(hasHealthCheck = true)
        watchdog.onStart("a", checked)
        watchdog.onStart("plain", config)
        time += 10_000
        watchdog.onStart("b", checked)
        time = requireNotNull(watchdog.nextWakeAt())
        assertEquals(listOf("a", "b"), watchdog.takeDueHealthChecks().map { it.id })
        assertEquals(time + 60_000, watchdog.nextWakeAt())
    }

    @Test
    fun editedSettingsApplyWithoutStoppingTheService() {
        watchdog.onStart("a", config.copy(enabled = false))
        watchdog.updateConfig("a", config.copy(restartDelayMs = 7_000))
        assertEquals(ServiceState.RUNNING, state())
        assertEquals(setOf("a"), watchdog.activeWatchedIds())
        assertEquals(7_000L, crashAndRestart())
    }

    @Test
    fun givesUpWhenEveryHealthCheckFails() {
        listOf(60_000L, 300_000L).forEach { interval ->
            watchdog.onStart("a", config.copy(hasHealthCheck = true, healthIntervalMs = interval))
            var wakeUps = 0
            while (state() != ServiceState.GAVE_UP) {
                assertTrue("still restarting with checks every $interval ms", ++wakeUps < 100)
                time = requireNotNull(watchdog.nextWakeAt())
                watchdog.takeDueRestarts()
                watchdog.takeDueHealthChecks().forEach { watchdog.onHealthResult(it, "refused") }
            }
            assertEquals(5, watchdog.status("a").restartCount)
        }
    }

    @Test
    fun givesUpWhenTheBackoffIsLongerThanTheWindow() {
        watchdog.onStart("a", config.copy(restartDelayMs = 20_000))
        repeat(5) { crashAndRestart() }
        watchdog.onExit("a", 1)
        assertEquals(ServiceState.GAVE_UP, state())
    }

    @Test
    fun normalExitStopsAndAnUnknownOneRestarts() {
        watchdog.onStart("a", config)
        watchdog.onExit("a", 0)
        assertEquals(ServiceState.STOPPED, state())
        assertEquals(0, watchdog.status("a").lastExitCode)
        assertNull(watchdog.nextWakeAt())
        listOf(null, -9, 1).forEach { code ->
            watchdog.onStart("a", config)
            watchdog.onExit("a", code)
            assertEquals(ServiceState.RESTARTING, state())
        }
    }
}
