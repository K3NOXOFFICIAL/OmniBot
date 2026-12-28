package cn.com.omnimind.bot.task.watchdog

import cn.com.omnimind.bot.agent.AgentProcessExitedException
import cn.com.omnimind.bot.agent.AgentRuntimeErrorSupport
import kotlinx.coroutines.CancellationException
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TaskInterruptionTest {
    private fun ended(vararg fields: Pair<String, Any?>) = TaskInterruption.isInterrupted(mapOf(*fields))

    @Test
    fun `finished, stopped and refused tasks do not continue`() {
        assertFalse(ended("status" to "end_turn", "completed" to true))
        assertFalse(ended("status" to "cancelled", "stopReason" to "cancelled"))
        assertFalse(ended("status" to "refusal"))
        assertFalse(TaskInterruption.isInterrupted(CancellationException("stopped")))
        for (kind in listOf(
            AgentRuntimeErrorSupport.PROVIDER_AUTHENTICATION_FAILED,
            AgentRuntimeErrorSupport.PROVIDER_QUOTA_EXCEEDED,
            AgentRuntimeErrorSupport.PROVIDER_MODEL_UNAVAILABLE,
        )) assertFalse(kind, ended("status" to "error", "failureKind" to kind, "error" to "HTTP 503 timeout"))
        assertFalse(ended("status" to "error", "error" to "Invalid API key"))
        assertFalse(ended("status" to "error", "error" to "API Error: 429 {\"code\":\"insufficient_quota\"}"))
        assertFalse(TaskInterruption.isInterrupted(IllegalStateException("Conversation not found")))
    }

    @Test
    fun `a continuation waits for a busy Agent and for one that dies while it starts`() {
        for (error in listOf(
            AgentRuntimeErrorSupport.acpSessionBusy("acp_session_busy: replying in another chat"),
            IllegalStateException("Failed to initialize ACP agent Claude: ACP process exited before initialize completed with code 137"),
        )) {
            assertTrue(TaskInterruption.isInterrupted(error, isResume = true))
            assertFalse("nothing ran yet", TaskInterruption.isInterrupted(error))
        }
    }

    @Test
    fun `a dead process, a lost connection and a prompt limit continue`() {
        assertTrue(ended("status" to "error", "failureKind" to "agent_process_exited", "error" to "code 137"))
        assertTrue(TaskInterruption.isInterrupted(AgentProcessExitedException("code 137")))
        assertTrue(TaskInterruption.isInterrupted(java.net.SocketTimeoutException()))
        assertTrue(ended("status" to "max_turn_requests"))
        assertTrue(ended("status" to "cancelled", TaskInterruption.BY_HOST to true))
        assertTrue(ended("status" to "error", "error" to "Claude usage limit reached. Your limit will reset at 5pm"))
        for (text in listOf(
            "API Error: Connection error.", "Remote ACP bridge disconnected.", "Request timed out.",
            "ChainExhausted: StreamStalled 60s", "API Error: 529 overloaded_error", "HTTP 502",
            "Unable to resolve host \"api.example.com\"", "Software caused connection abort",
        )) assertTrue(text, ended("status" to "error", "error" to text))
    }
}
