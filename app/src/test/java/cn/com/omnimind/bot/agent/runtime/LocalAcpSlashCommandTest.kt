@file:OptIn(com.agentclientprotocol.annotations.UnstableApi::class)

package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.baselib.database.AgentSessionBinding
import cn.com.omnimind.bot.agent.AgentScheduleToolBridge
import com.agentclientprotocol.agent.AgentInfo
import com.agentclientprotocol.client.ClientSession
import com.agentclientprotocol.common.Event
import com.agentclientprotocol.model.*
import com.rk.terminal.runtime.TerminalDistribution
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.flow
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.mockito.Mockito.*
import java.util.concurrent.ConcurrentHashMap

class LocalAcpSlashCommandTest {
    @get:Rule val folder = TemporaryFolder()

    @Test fun `rename command commits the name as a manual conversation title`(): Unit = runBlocking {
        val fixture = fixture()
        try {
            assertEquals("end_turn", fixture.prompt("/rename Release plan")["status"])
            verify(fixture.bindings).updateTitle(SESSION, "Release plan", "manual")
            val update = fixture.messages.map { (it["params"] as Map<*, *>)["update"] as Map<*, *> }
                .single { it["sessionUpdate"] == "session_info_update" }
            assertEquals("Release plan", update["title"])
        } finally { fixture.scope.cancel() }
    }

    @Test fun `a rename the Agent did not complete leaves the conversation title`(): Unit = runBlocking {
        val fixture = fixture(StopReason.REFUSAL)
        try {
            fixture.prompt("/rename Release plan")
            assertFalse(mockingDetails(fixture.bindings).invocations.any { it.method.name == "updateTitle" })
        } finally { fixture.scope.cancel() }
    }

    @Test fun `a rename the Agent writes in its reply names the conversation`(): Unit = runBlocking {
        val fixture = fixture(reply = listOf("Done.\n\n/ren", "ame BARQ PROXY PHONE\n"))
        try {
            assertEquals("end_turn", fixture.prompt("continue")["status"])
            verify(fixture.bindings).updateTitle(SESSION, "BARQ PROXY PHONE", "manual")
        } finally { fixture.scope.cancel() }
    }

    @Test fun `a typed rename wins over the reply`(): Unit = runBlocking {
        val fixture = fixture(reply = listOf("/rename Other"))
        try {
            fixture.prompt("/rename Mine")
            verify(fixture.bindings).updateTitle(SESSION, "Mine", "manual")
            verify(fixture.bindings, never()).updateTitle(SESSION, "Other", "manual")
        } finally { fixture.scope.cancel() }
    }

    @Test fun `only the first or last line of a message renames`() {
        fun title(vararg chunks: String) =
            AcpReplyRename().apply { chunks.forEach { append(null, it) } }.title()
        assertEquals("A", title("/rename A\n\nI started."))
        assertEquals("B", title("x".repeat(20_000), "\n/rename B"))
        assertNull(title("Type this:\n```\n/rename A\n```"))
        assertNull(title("Type\n/rename A\nto name it."))
        assertNull(title("Use `/rename A`"))
        assertNull(title("/rename " + "x".repeat(200)))
        val messages = AcpReplyRename()
        messages.append("1", "/rename First")
        messages.append("2", "Working on it.")
        messages.endMessage()
        messages.append("3", "All done.")
        assertEquals("First", messages.title())
    }

    @Test fun `a command stays the first block and the handoff waits for the next prompt`(): Unit = runBlocking {
        val fixture = fixture()
        try {
            fixture.prompt("/goal ship it")
            fixture.prompt("continue")
            assertEquals(
                listOf(
                    listOf(ContentBlock.Text("/goal ship it")),
                    listOf(ContentBlock.Text("handoff"), ContentBlock.Text("continue")),
                ),
                fixture.prompts,
            )
        } finally { fixture.scope.cancel() }
    }

    @Test fun `the handoff is sent again until the Agent answers a prompt`(): Unit = runBlocking {
        val fixture = fixture(failedPrompts = 1)
        try {
            for (text in listOf("one", "two", "three")) runCatching { fixture.prompt(text) }
            assertEquals(
                listOf(
                    listOf(ContentBlock.Text("handoff"), ContentBlock.Text("one")),
                    listOf(ContentBlock.Text("handoff"), ContentBlock.Text("two")),
                    listOf(ContentBlock.Text("three")),
                ),
                fixture.prompts,
            )
        } finally { fixture.scope.cancel() }
    }

    @Test fun `only a rename command with a name yields a title`() {
        assertEquals("New name", acpRenameCommandTitle(" /Rename  New name "))
        for (text in listOf("/rename", "/renamed x", "rename x", "/goal x", "please /rename x")) {
            assertNull(text, acpRenameCommandTitle(text))
        }
        assertFalse(isAcpCommandText("/storage/emulated/0 what is here"))
    }

    private fun fixture(
        stopReason: StopReason = StopReason.END_TURN,
        reply: List<String> = emptyList(),
        failedPrompts: Int = 0,
    ): Fixture {
        val context = acpProfileStoreTestContext(folder.newFolder())
        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Unconfined)
        val bindings = mock(AgentSessionBindingRepository::class.java)
        val store = AcpAgentProfileStore(context)
        store.bindSession(SESSION, AGENT)
        val messages = mutableListOf<Map<String, Any?>>()
        val prompts = mutableListOf<List<ContentBlock>>()
        val runtime = LocalAcpRuntime(
            context, scope, bindings, store,
            ownerAgentId = AGENT,
            currentDistribution = { TerminalDistribution.alpine },
            prepareLaunchEnvironment = { _, _, _ -> PreparedAcpLaunch(emptyMap()) },
            buildHandoffContext = { _, _ -> "handoff" },
            scheduleToolBridge = mock(AgentScheduleToolBridge::class.java),
            recordTokenUsage = {},
            onMessage = { messages += it },
        )
        val option: SessionConfigOption = SessionConfigOption.Select(
            id = SessionConfigId("model"), name = "Model", category = SessionConfigOptionCategory.MODEL,
            currentValue = SessionConfigValueId("m"),
            options = SessionConfigSelectOptions.Flat(listOf(SessionConfigSelectOption(SessionConfigValueId("m"), "m"))),
        )
        val session = mock(ClientSession::class.java) { call ->
            when (call.method.name.substringBefore('-')) {
                "getSessionId" -> if (call.method.returnType == String::class.java) SESSION else SessionId(SESSION)
                "getConfigOptionsSupported" -> true
                "getConfigOptions" -> MutableStateFlow(listOf(option))
                "prompt" -> {
                    prompts += call.getArgument<List<ContentBlock>>(0)
                    flow {
                        if (prompts.size <= failedPrompts) error("Provider unavailable")
                        reply.forEach {
                            emit(Event.SessionUpdateEvent(SessionUpdate.AgentMessageChunk(ContentBlock.Text(it))))
                        }
                        emit(Event.PromptResponseEvent(PromptResponse(stopReason = stopReason)))
                    }
                }
                else -> RETURNS_DEFAULTS.answer(call)
            }
        }
        val connection = mock(AcpRuntimeConnection::class.java)
        `when`(connection.exitSignal).thenReturn(CompletableDeferred())
        `when`(connection.materializesPromptAttachments).thenReturn(true)
        val info = mock(AgentInfo::class.java)
        `when`(info.capabilities).thenReturn(xiaowanAgentCapabilities())
        runtime.setField("agentInfo", info)
        runtime.setField("activeProfile", AcpAgentProfile(id = AGENT, name = AGENT, command = "test"))
        runtime.setField("connection", connection)
        @Suppress("UNCHECKED_CAST")
        (runtime.field("sessions") as ConcurrentHashMap<String, ClientSession>)[SESSION] = session
        store.savePendingHandoff(SESSION, 42L)
        val binding = AgentSessionBinding(42, SESSION, "/workspace", 1, 1)
        runBlocking {
            `when`(bindings.getBindingByConversationId(42)).thenReturn(binding)
            `when`(bindings.getBindingByThreadId(SESSION)).thenReturn(binding)
        }
        return Fixture(runtime, scope, bindings, messages, prompts)
    }

    private class Fixture(
        val runtime: LocalAcpRuntime,
        val scope: CoroutineScope,
        val bindings: AgentSessionBindingRepository,
        val messages: List<Map<String, Any?>>,
        val prompts: List<List<ContentBlock>>,
    ) {
        suspend fun prompt(text: String) = runtime.handleMethod("session/prompt", mapOf(
            "conversationId" to 42L, "requestId" to text, "text" to text,
        )) as Map<*, *>
    }

    private fun LocalAcpRuntime.field(name: String): Any? = javaClass.getDeclaredField(name)
        .apply { isAccessible = true }.get(this)
    private fun LocalAcpRuntime.setField(name: String, value: Any) = javaClass.getDeclaredField(name)
        .apply { isAccessible = true }.set(this, value)

    private companion object {
        const val SESSION = "session-command"
        const val AGENT = "external-acp"
    }
}
