package cn.com.omnimind.bot.terminal

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Test

class StoredAutoStartTaskTest {
    private val task = StoredAutoStartTask(id = "Ab-1", name = " web ", command = " run ")

    @Test
    fun tasksStoredBeforeTheWatchdogKeepTheirBehaviour() {
        val old = """[{"id":"Ab-1","name":"web","command":"run","workingDirectory":"/root","enabled":false}]"""
        val loaded = StoredAutoStartTask.decodeList(old).single()
        assertEquals(
            StoredAutoStartTask("Ab-1", "web", "run", "/root", enabled = false), loaded
        )
        assertFalse(loaded.watchdogConfig().enabled)
        assertFalse(loaded.watchdogConfig().hasHealthCheck)
        assertEquals("autostart_ab1", loaded.sessionId)
        assertEquals(WatchdogConfig(enabled = false), loaded.watchdogConfig())
    }

    @Test
    fun watchdogSettingsSurviveStorage() {
        val stored = task.copy(
            watchdog = true, restartDelaySeconds = 9, maxRestarts = 2, windowMinutes = 3,
            healthType = "http", healthTarget = "http://127.0.0.1:80/", healthIntervalSeconds = 30,
            healthFailureThreshold = 4
        )
        assertEquals(listOf(stored), StoredAutoStartTask.decodeList(StoredAutoStartTask.encodeList(listOf(stored))))
    }

    @Test
    fun validationTrimsTextAndAcceptsTheLimits() {
        val valid = task.copy(healthType = "tcp", healthTarget = " 65535 ", healthIntervalSeconds = 30).validated()
        assertEquals("web", valid.name)
        assertEquals("run", valid.command)
        assertEquals("65535", valid.healthTarget)
    }

    @Test
    fun validationRejectsUnusableValues() {
        listOf(
            task.copy(name = " "),
            task.copy(command = ""),
            task.copy(restartDelaySeconds = 0),
            task.copy(restartDelaySeconds = 301),
            task.copy(maxRestarts = 0),
            task.copy(windowMinutes = 0),
            task.copy(healthIntervalSeconds = 29),
            task.copy(healthFailureThreshold = 0),
            task.copy(healthType = "tcp", healthTarget = "65536"),
            task.copy(healthType = "http", healthTarget = "ftp://host"),
            task.copy(healthType = "command", healthTarget = " "),
            task.copy(healthType = "ping")
        ).forEach { invalid ->
            assertThrows(invalid.toString(), IllegalArgumentException::class.java) { invalid.validated() }
        }
    }
}
