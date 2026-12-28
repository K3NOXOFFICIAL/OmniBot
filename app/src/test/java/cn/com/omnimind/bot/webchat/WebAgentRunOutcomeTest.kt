package cn.com.omnimind.bot.webchat

import android.app.Application
import cn.com.omnimind.bot.agent.AgentConversationHistoryRepository
import cn.com.omnimind.bot.agent.runtime.AgentRuntimeManager
import cn.com.omnimind.bot.agent.runtime.NaConversationAccess
import cn.com.omnimind.bot.webchat.WebAgentRunOutcome.*
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.Mockito.mock
import org.mockito.Mockito.mockConstruction
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class WebAgentRunOutcomeTest {
    private val outcomes = CopyOnWriteArrayList<Pair<WebAgentRunOutcome, String?>>()

    /** Runs a prompt that answers with [respond], then sends [events] and waits for [expected]. */
    private fun run(
        vararg events: Map<String, Any?>,
        expected: List<Pair<WebAgentRunOutcome, String?>>,
        respond: () -> Map<String, Any?> = { emptyMap() },
    ) {
        outcomes.clear()
        var listener: ((Map<String, Any?>) -> Unit)? = null
        val manager = mock(AgentRuntimeManager::class.java) { call ->
            if (call.method.name.startsWith("setSupplementalEventListener")) listener = call.getArgument(1)
            if (call.method.name == "handleMethod") respond() else null
        }
        // Only the message database is replaced.
        mockConstruction(ConversationDomainService::class.java).use {
            mockConstruction(AgentConversationHistoryRepository::class.java).use {
                mockConstruction(NaConversationAccess::class.java).use {
                    runBlocking {
                        val bridge = WebAgentRunBridge(RuntimeEnvironment.getApplication(), manager)
                        runCatching {
                            bridge.startRun(
                                "task", 42L, userMessage = "hi", attachments = emptyList(), cwd = null,
                                onOutcome = { outcome, error -> outcomes += outcome to error },
                            )
                        }
                        events.forEach { listener!!(it + ("conversationId" to 42L)) }
                        withTimeout(5_000) { while (outcomes.size < expected.size) delay(10) }
                        // Time for an outcome too many.
                        delay(100)
                    }
                }
            }
        }
        assertEquals(expected, outcomes.toList())
    }

    @Test
    fun `the prompt response decides the outcome`() {
        run(expected = listOf(COMPLETED to null)) { mapOf("completed" to true, "status" to "end_turn") }
        run(expected = listOf(CANCELLED to null)) { mapOf("completed" to true, "status" to "cancelled") }
        run(expected = listOf(FAILED to "no model")) { mapOf("completed" to true, "error" to "no model") }
        run(expected = listOf(FAILED to "offline")) { error("offline") }
        run(expected = listOf(CANCELLED to null)) { throw CancellationException("stopped") }
    }

    @Test
    fun `an approval request is reported before the end and the end only once`() {
        val completed = mapOf("method" to "turn/completed")
        run(
            mapOf("method" to "session/request_permission"), completed, completed,
            mapOf("method" to "session/request_permission"),
            expected = listOf(NEEDS_APPROVAL to null, COMPLETED to null),
        )
        run(completed, expected = listOf(COMPLETED to null)) { mapOf("completed" to true) }
    }

    @Test
    fun `an event can end the run as cancelled or failed`() {
        run(
            mapOf("method" to "turn/completed", "params" to mapOf("turn" to mapOf("status" to "cancelled"))),
            expected = listOf(CANCELLED to null),
        )
        run(
            mapOf("method" to "turn/failed", "params" to mapOf("message" to "quota")),
            expected = listOf(FAILED to "quota"),
        )
    }
}
