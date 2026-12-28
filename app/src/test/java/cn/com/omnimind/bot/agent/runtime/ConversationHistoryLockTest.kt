package cn.com.omnimind.bot.agent.runtime

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class ConversationHistoryLockTest {
    private val lock = ConversationHistoryLock()

    private suspend fun changes(id: Long, hasTurn: Boolean = false) =
        runCatching { lock.change(id, { hasTurn }) { } }.isSuccess

    @Test
    fun `a change is refused while a prompt of the same conversation runs`() = runBlocking {
        val end = CompletableDeferred<Unit>()
        val prompt = async(start = CoroutineStart.UNDISPATCHED) { lock.prompt(1) { end.await() } }
        assertFalse(changes(1))
        assertTrue(changes(2))
        end.complete(Unit)
        prompt.await()
        assertTrue(changes(1))
        assertFalse("a turn without a known prompt", changes(1, hasTurn = true))
        runCatching { lock.prompt(1) { error("failed") } }
        assertTrue(changes(1))
    }

    @Test
    fun `a prompt waits for a change`() = runBlocking {
        val events = mutableListOf<String>()
        val end = CompletableDeferred<Unit>()
        val change = async(start = CoroutineStart.UNDISPATCHED) { lock.change(1, { false }) { end.await(); events += "change" } }
        val prompt = async(start = CoroutineStart.UNDISPATCHED) { lock.prompt(1) { events += "prompt" } }
        end.complete(Unit)
        change.await()
        prompt.await()
        assertEquals(listOf("change", "prompt"), events)
    }

    @Test
    fun `an Agent with its history on a server is refused`() {
        requireLocalHistory("agent", AcpAgentProfileStore.XIAOWAN_AGENT_ID)
        requireLocalHistory("agent", "opencode-acp")
        requireLocalHistory(null, null)
        for ((mode, agent) in listOf("agent" to REMOTE_CODEX_AGENT_ID, "agent" to NA_AGENT_ID, "openclaw" to null)) {
            assertThrows(IllegalStateException::class.java) { requireLocalHistory(mode, agent) }
        }
    }
}
