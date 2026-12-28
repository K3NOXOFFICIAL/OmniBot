package cn.com.omnimind.bot.agent.runtime

import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Test

class IdleDisconnectTest {
    @Test fun `a busy runtime is disconnected only after its turn`(): Unit = runBlocking {
        val busy = ConcurrentHashMap.newKeySet<String>().apply { add("busy") }
        val disconnected = CopyOnWriteArrayList<String>()
        val job = launch(Dispatchers.Default) {
            disconnectWhenIdle(listOf("busy", "idle"), busy::contains, disconnected::add, pollMs = 5)
        }
        withTimeout(5_000) { while (disconnected.isEmpty()) delay(5) }
        delay(50)
        assertEquals(listOf("idle"), disconnected)
        busy.clear()
        withTimeout(5_000) { job.join() }
        assertEquals(listOf("idle", "busy"), disconnected)
    }

    @Test fun `a runtime that got a turn before the disconnect keeps waiting`(): Unit = runBlocking {
        var tries = 0
        withTimeout(5_000) { disconnectWhenIdle(listOf("a"), { false }, { ++tries == 3 }, pollMs = 1) }
        assertEquals(3, tries)
    }
}
