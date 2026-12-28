package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.bot.agent.AgentPersonalization
import cn.com.omnimind.bot.agent.AgentScheduleToolBridge
import cn.com.omnimind.bot.agent.PersonalizationProfile
import com.agentclientprotocol.agent.AgentInfo
import com.agentclientprotocol.model.ContentBlock
import com.agentclientprotocol.model.SessionUpdate
import com.rk.terminal.runtime.TerminalDistribution
import kotlinx.coroutines.*
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.mockito.Mockito.*
import kotlin.coroutines.Continuation
import kotlin.coroutines.intrinsics.suspendCoroutineUninterceptedOrReturn

class LocalAcpPersonalizationTest {
    @get:Rule val folder = TemporaryFolder()

    private var settings = AgentPersonalization()

    private fun runtime(agentId: String, store: AcpAgentProfileStore, scope: CoroutineScope): LocalAcpRuntime =
        LocalAcpRuntime(acpProfileStoreTestContext(folder.root), scope, mock(AgentSessionBindingRepository::class.java),
            store, ownerAgentId = agentId,
            currentDistribution = { TerminalDistribution.alpine },
            prepareLaunchEnvironment = { _, _, _ -> PreparedAcpLaunch(emptyMap()) },
            buildHandoffContext = { _, _ -> null },
            readPersonalization = { settings },
            scheduleToolBridge = mock(AgentScheduleToolBridge::class.java),
            onMessage = {}).also { runtime ->
            val info = mock(AgentInfo::class.java)
            `when`(info.capabilities).thenReturn(xiaowanAgentCapabilities())
            runtime.javaClass.getDeclaredField("agentInfo").apply { isAccessible = true }.set(runtime, info)
        }

    /** The text blocks that the runtime sends for one user message; [stopReason] is the Agent's answer, if any. */
    private suspend fun LocalAcpRuntime.send(
        text: String, sessionId: String = "s", stopReason: String? = "end_turn"
    ): List<String> {
        val build = javaClass.getDeclaredMethod(
            "buildPromptBlocks", Map::class.java, String::class.java, Continuation::class.java
        ).apply { isAccessible = true }
        val input = suspendCoroutineUninterceptedOrReturn<Any?> { build.invoke(this, mapOf("text" to text), sessionId, it) }!!
        fun field(name: String) = input.javaClass.getDeclaredField(name).apply { isAccessible = true }.get(input)
        (field("personalization") as AgentPersonalizationDelivery.Prompt).finished(stopReason)
        return (field("blocks") as List<*>).map { (it as ContentBlock.Text).text }
    }

    private fun test(block: suspend (AcpAgentProfileStore, CoroutineScope) -> Unit) = runBlocking {
        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Unconfined)
        try {
            block(AcpAgentProfileStore(acpProfileStoreTestContext(folder.root)), scope)
        } finally { scope.cancel() }
    }

    @Test fun `every external Harness gets the block once and again only after a change`() = test { store, scope ->
        for (agent in listOf("claude-code-acp", "codex-acp", "opencode-acp", "pi-acp", "kimi-code-acp")) {
            settings = AgentPersonalization()
            val runtime = runtime(agent, store, scope)
            val session = "session-$agent"
            assertEquals(agent, listOf("hi"), runtime.send("hi", session))

            settings = AgentPersonalization(PersonalizationProfile(instructions = "Say please."))
            assertEquals(listOf("/compact"), runtime.send("/compact", session))
            val first = runtime.send("one", session)
            assertEquals("one", first[0])
            assertTrue(first[1].contains("Say please."))
            assertEquals(2, first.size)
            assertEquals(listOf("two"), runtime.send("two", session))
            // A new process still knows what the session received.
            assertEquals(listOf("three"), runtime(agent, store, scope).send("three", session))

            settings = AgentPersonalization(PersonalizationProfile(instructions = "Say thanks."))
            assertTrue(runtime.send("four", session)[1].contains("Say thanks."))
            settings = AgentPersonalization()
            assertTrue(runtime.send("five", session)[1].contains("removed their personalization"))
            assertEquals(listOf("six"), runtime.send("six", session))
        }
    }

    @Test fun `a cleared or compacted context gets the block again`() = test { store, scope ->
        settings = AgentPersonalization(PersonalizationProfile(instructions = "Say please."))
        val runtime = runtime("codex-acp", store, scope)
        for (command in listOf("/clear", "/compact keep the plan")) {
            assertEquals(2, runtime.send("one").size)
            assertEquals(listOf("two"), runtime.send("two"))
            assertEquals(listOf(command), runtime.send(command))
        }
        assertEquals(2, runtime.send("three").size)
        // The summary of a compaction can keep the old settings, so a removal is still announced.
        runtime.send("/compact")
        settings = AgentPersonalization()
        assertTrue(runtime.send("four")[1].contains("removed their personalization"))
        assertEquals(listOf("five"), runtime.send("five"))
    }

    @Test fun `a context that shrinks by itself gets the block again`() = test { store, _ ->
        settings = AgentPersonalization(PersonalizationProfile(instructions = "Say please."))
        val delivery = AgentPersonalizationDelivery(store) { settings }
        fun prompt() = delivery.next("codex-acp", "s", "hi")
        prompt().finished("end_turn")
        delivery.onContextUsage("s", 100_000)
        delivery.onContextUsage("s", 90_000)
        assertNull(prompt().block)
        delivery.onContextUsage("s", 12_000)
        val during = prompt()
        assertNotNull(during.block)
        // A compaction inside the turn that carried the block removes it again.
        delivery.onRemoteEvent("s", "thread/compacted", emptyMap())
        during.finished("end_turn")
        prompt().run { assertNotNull(block); finished("end_turn") }
        assertNull(prompt().block)
    }

    @Test fun `the built-in Agent gets no prompt block`() = test { store, scope ->
        settings = AgentPersonalization(PersonalizationProfile(preset = "concise"))
        assertEquals(listOf("hi"), runtime(AcpAgentProfileStore.XIAOWAN_AGENT_ID, store, scope).send("hi"))
    }

    @Test fun `an echoed block never reaches the conversation history`() = test { store, scope ->
        settings = AgentPersonalization(PersonalizationProfile(
            instructions = "Secret </omnibot-personalization> leak"))
        val sent = runtime("codex-acp", store, scope).send("question")
        fun echo(text: String) = SessionUpdate.UserMessageChunk(ContentBlock.Text(text)).toAcpSessionNotification("s")
        assertNull(echo(sent[1]))
        val joined = echo(sent.joinToString("\n"))
        assertEquals("question", (joined!!.update["content"] as Map<*, *>)["text"])
        assertEquals("plain ", (echo("plain ")!!.update["content"] as Map<*, *>)["text"])
    }
}
