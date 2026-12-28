package cn.com.omnimind.bot.assistant

import cn.com.omnimind.bot.agent.runtime.AcpAgentProfileStore
import cn.com.omnimind.bot.webchat.ConversationDomainService
import cn.com.omnimind.bot.webchat.RealtimeEvent
import kotlinx.coroutines.Job
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.mockito.Mockito.mock

class AssistantPolicyTest {
    @Test
    fun `nothing runs before selection and unlock`() {
        assertEquals(AssistantGate.NOT_SELECTED, assistantGate(false, false, true, true))
        assertEquals(AssistantGate.LOCKED, assistantGate(true, true, true, true))
        assertEquals(AssistantGate.LOCKED, assistantGate(true, true, true, false))
        assertEquals(AssistantGate.NEEDS_MICROPHONE, assistantGate(true, false, true, false))
        assertEquals(AssistantGate.READY, assistantGate(true, false, true, true))
    }

    @Test
    fun `a launch nobody asked for waits for a tap before the microphone`() {
        assertEquals(AssistantGate.NEEDS_TAP, assistantGate(true, false, false, true))
        assertEquals(AssistantGate.NEEDS_TAP, assistantGate(true, false, false, false))
    }

    private val shown = mutableListOf<String>()
    private var locked = false
    private val content = AssistantContent(
        isLocked = { locked },
        setText = { shown += "text=$it" },
        speak = { shown += "spoken=$it" },
        setOpenChatVisible = { shown += "chat=$it" },
        setShowWhenLocked = { shown += "overLock=$it" },
    )

    @Test
    fun `content is gone before the window may cover the lock screen`() {
        val turn = Job()
        content.follow(turn)
        content.update("secret")
        shown.clear()

        content.setAwaitingUnlock(true)

        assertTrue(turn.isCancelled)
        assertEquals(setOf("text=", "chat=false"), shown.dropLast(1).toSet())
        assertEquals("overLock=true", shown.last())
    }

    @Test
    fun `updates are dropped while locked or awaiting unlock`() {
        locked = true
        content.update("locked")
        locked = false
        content.setAwaitingUnlock(true)
        content.update("awaiting")
        assertFalse(content.canShow)
        content.setAwaitingUnlock(false)
        content.update("unlocked")
        assertEquals(listOf("text=", "text=unlocked"), shown.filter { it.startsWith("text=") })
    }

    @Test
    fun `outcomes are shown and spoken but never while locked`() {
        content.announce("refused")
        locked = true
        content.announce("secret")
        assertEquals(listOf("text=refused", "spoken=refused"), shown)
    }

    @Test
    fun `run events tell approval, refusal and completion apart`() {
        fun update(vararg data: Pair<String, Any?>) =
            assistantRunUpdate(RealtimeEvent("1", "chat_task_event", mapOf(*data), 0))
        assertEquals(AssistantRunUpdate.ApprovalRequired, update("kind" to "approval_required"))
        assertEquals(AssistantRunUpdate.Failed("refused"), update("kind" to "error", "error" to "refused"))
        assertEquals(AssistantRunUpdate.Completed, update("kind" to "completed"))
        assertEquals(null, update("kind" to "other"))
    }

    @Test
    fun `an assistant conversation names the agent its runs require`() {
        var arguments = emptyList<Any?>()
        val conversations = mock(ConversationDomainService::class.java) { call ->
            if (call.method.name == "createConversation") arguments = call.arguments.toList()
            emptyMap<String, Any?>()
        }
        runBlocking { createAssistantConversation(conversations, "hi") }
        assertEquals(listOf("hi", "agent"), arguments.take(2))
        assertTrue(AcpAgentProfileStore.XIAOWAN_AGENT_ID in arguments)
    }

    private fun message(user: Int, text: String, type: Int = 1) =
        mapOf("user" to user, "type" to type, "content" to mapOf("text" to text))

    @Test
    fun `reply is the newest assistant text of the current turn`() {
        assertEquals("new", latestAssistantReply(listOf(message(2, "card", 2), message(2, "new"), message(1, "q"))))
        assertEquals("", latestAssistantReply(listOf(message(1, "q2"), message(2, "old"), message(1, "q1"))))
    }

    private fun frame(level: Int) = ByteArray(640) { i -> (if (i % 2 == 0) level else level shr 8).toByte() }

    @Test
    fun `utterance ends after a pause and resets on speech`() {
        val detector = SpeechEndpointDetector(silenceMs = 60, noSpeechMs = 200)
        assertFalse(detector.accept(frame(4000)))
        assertFalse(detector.accept(frame(0)))
        assertFalse(detector.accept(frame(0)))
        assertFalse(detector.accept(frame(-4000)))
        assertFalse(detector.accept(frame(0)))
        assertFalse(detector.accept(frame(0)))
        assertTrue(detector.accept(frame(0)))
    }

    @Test
    fun `listening stops when nobody speaks`() {
        val detector = SpeechEndpointDetector(silenceMs = 60, noSpeechMs = 200)
        repeat(9) { assertFalse(detector.accept(frame(10))) }
        assertTrue(detector.accept(frame(10)))
    }
}
