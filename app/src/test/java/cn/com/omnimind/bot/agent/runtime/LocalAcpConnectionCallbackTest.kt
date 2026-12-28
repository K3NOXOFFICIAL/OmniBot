@file:OptIn(com.agentclientprotocol.annotations.UnstableApi::class)

package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.bot.agent.AgentScheduleToolBridge
import cn.com.omnimind.bot.agent.AgentWorkspaceManager
import cn.com.omnimind.bot.agent.AgentPermissionRequester
import cn.com.omnimind.bot.agent.tool.handlers.PrivilegedToolConfirmation
import cn.com.omnimind.baselib.privileged.PrivilegedActionPolicy
import com.agentclientprotocol.client.ClientOperationsFactory
import com.agentclientprotocol.client.ClientSession
import com.agentclientprotocol.client.GlobalElicitationHandler
import com.agentclientprotocol.common.ClientSessionOperations
import com.agentclientprotocol.model.*
import com.agentclientprotocol.transport.StdioTransport
import com.rk.terminal.runtime.TerminalDistribution
import kotlinx.coroutines.*
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.receiveAsFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import org.junit.After
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Assert.assertFalse
import kotlin.coroutines.intrinsics.suspendCoroutineUninterceptedOrReturn
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.async
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.mockito.Mockito.*
import java.util.concurrent.ConcurrentHashMap

class LocalAcpConnectionCallbackTest {
    @get:Rule val folder = TemporaryFolder()
    private val approvalScope = CoroutineScope(SupervisorJob() + Dispatchers.Unconfined)

    @After fun stopApprovalRuntime() = approvalScope.cancel()

    @Test
    fun `the initializing connection can complete an official global client request before ready`() = runBlocking {
        val context = acpProfileStoreTestContext(folder.root)
        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Unconfined)
        val input = Channel<String>(Channel.UNLIMITED)
        val initializeId = CompletableDeferred<String>()
        val elicitationEvent = CompletableDeferred<Map<String, Any?>>()
        val officialResponse = CompletableDeferred<Map<String, Any?>>()
        val runtime = LocalAcpRuntime(
            context, scope, mock(AgentSessionBindingRepository::class.java), AcpAgentProfileStore(context),
            ownerAgentId = AcpAgentProfileStore.XIAOWAN_AGENT_ID,
            currentDistribution = { TerminalDistribution.alpine },
            prepareLaunchEnvironment = { _, _, _ -> PreparedAcpLaunch(emptyMap()) },
            buildHandoffContext = { _, _ -> null },
            scheduleToolBridge = mock(AgentScheduleToolBridge::class.java),
            onMessage = { message ->
                if (message["method"] == "elicitation/create") elicitationEvent.complete(message)
                else error("Initialize must not emit a turn lifecycle event")
            },
        )
        runtime.setField("workspaceManager", mock(AgentWorkspaceManager::class.java))
        mockConstruction(XiaowanAcpConnection::class.java) { connection, _ ->
            `when`(connection.exitSignal).thenReturn(CompletableDeferred())
            `when`(connection.isRunning).thenReturn(true)
            `when`(connection.diagnosticSummary()).thenReturn("")
            `when`(connection.createTransport(scope)).thenReturn(StdioTransport(
                parentScope = scope, ioDispatcher = Dispatchers.Unconfined,
                input = input.receiveAsFlow(),
                output = { line ->
                    val message = Json.parseToJsonElement(line).jsonObject
                    if (message["method"]?.toString() == "\"initialize\"") {
                        initializeId.complete(message["id"].toString())
                        input.send("""{"jsonrpc":"2.0","id":"init-elicitation","method":"elicitation/create","params":{"requestId":${message["id"]},"mode":"form","requestedSchema":{"type":"object","properties":{}},"message":"Confirm initialization"}}""")
                    } else if (message["id"]?.toString() == "\"init-elicitation\"") {
                        officialResponse.complete(message)
                    }
                },
                name = "initialize-global-client-request",
            ))
        }.use { construction ->
            try {
                val connecting = async(start = CoroutineStart.UNDISPATCHED) { runtime.connect() }
                val event = withTimeout(5_000) { elicitationEvent.await() }
                assertFalse(runtime.isConnected)
                assertFalse(connecting.isCompleted)
                val connection = construction.constructed().single()
                assertSame(connection, runtime.field("connection"))
                runtime.handleMethod("respondToServerRequest", mapOf(
                    "requestId" to event["id"], "response" to mapOf("action" to "cancel"),
                ))
                val reply = withTimeout(5_000) { officialResponse.await() }
                assertNull(reply["error"])
                assertEquals("cancel", (reply["result"] as kotlinx.serialization.json.JsonObject)["action"]?.toString()?.trim('"'))
                input.send("""{"jsonrpc":"2.0","id":${initializeId.await()},"result":{"protocolVersion":1,"agentCapabilities":{},"authMethods":[],"agentInfo":{"name":"fixture","version":"1"}}}""")
                withTimeout(5_000) { connecting.await() }
                assertTrue(runtime.isConnected)
                assertSame(connection, runtime.field("connection"))
                assertFalse(runtime.hasActiveTurns())
                runtime.disconnect()
            } finally {
                scope.cancel()
                input.close()
            }
        }
    }

    @Test
    fun `callbacks from a disconnected SDK connection cannot mutate a restored session`() = runBlocking {
        val context = acpProfileStoreTestContext(folder.root)
        val store = AcpAgentProfileStore(context)
        val repository = mock(AgentSessionBindingRepository::class.java)
        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Unconfined)
        val messages = mutableListOf<Map<String, Any?>>()
        val registry = AcpServerRequestOwnerRegistry()
        val runtime = LocalAcpRuntime(
            context, scope, repository, store,
            ownerAgentId = AcpAgentProfileStore.XIAOWAN_AGENT_ID,
            currentDistribution = { TerminalDistribution.alpine },
            prepareLaunchEnvironment = { _, _, _ -> PreparedAcpLaunch(emptyMap()) },
            buildHandoffContext = { _, _ -> null },
            scheduleToolBridge = mock(AgentScheduleToolBridge::class.java),
            serverRequestOwners = registry,
            onMessage = { messages += it },
        )
        val sessionId = "restored-session"
        val oldConnection = mock(AcpRuntimeConnection::class.java)
        runtime.setField("connection", oldConnection)
        val oldOperations = runtime.operations(sessionId)
        val oldGlobalHandler = runtime.globalHandler(oldConnection)
        val lock = runtime.field("sessionMutex") as Mutex
        try {
            // The SDK callback is accepted while current, then queued behind
            // session/new. Disconnect must invalidate it before this queue runs.
            lock.lock()
            oldOperations.notify(SessionUpdate.AvailableCommandsUpdate(
                listOf(AvailableCommand("old-command", "Old commands")),
            ), null)
            assertTrue(messages.isEmpty())
            runtime.disconnect()
            val currentConnection = mock(AcpRuntimeConnection::class.java)
            runtime.setField("connection", currentConnection)
            val currentOperations = runtime.operations(sessionId)
            val currentSession = mock(ClientSession::class.java)
            `when`(currentSession.sessionId).thenReturn(SessionId(sessionId))
            @Suppress("UNCHECKED_CAST")
            (runtime.field("sessions") as ConcurrentHashMap<String, ClientSession>)[sessionId] = currentSession
            store.saveSessionConfiguration(sessionId, mapOf("acp.config:model" to "\"current-model\""))
            lock.unlock()
            yield()

            oldOperations.notify(SessionUpdate.ConfigOptionUpdate(listOf(modelOption("stale-model"))), null)
            oldOperations.notify(SessionUpdate.SessionInfoUpdate(title = "Stale title"), null)
            val tool = SessionUpdate.ToolCallUpdate(toolCallId = ToolCallId("old-tool"))
            val oldApproval = runCatching {
                oldOperations.requestPermissions(tool, emptyList(), null)
            }.exceptionOrNull()
            assertTrue(oldApproval is IllegalStateException)
            val inputRequest = CreateElicitationRequest(
                scope = ElicitationScope.Session(SessionId(sessionId)),
                mode = ElicitationMode.Form(ElicitationSchema()),
                message = "Confirm the current request",
            )
            val oldElicitation = runCatching {
                oldGlobalHandler.createElicitation(inputRequest)
            }.exceptionOrNull()
            assertTrue(oldElicitation is IllegalStateException)
            assertTrue(messages.isEmpty())
            assertEquals(mapOf("acp.config:model" to "\"current-model\""), store.sessionConfiguration(sessionId))
            assertFalse(mockingDetails(repository).invocations.any { it.method.name == "updateTitle" })
            assertTrue((runtime.field("pendingPermissions") as Map<*, *>).isEmpty())
            assertTrue((runtime.field("pendingElicitations") as Map<*, *>).isEmpty())
            assertFalse(runtime.hasActiveTurns())

            // The matching connection still owns the normal SDK paths.
            currentOperations.notify(SessionUpdate.ConfigOptionUpdate(listOf(modelOption("updated-model"))), null)
            currentOperations.notify(SessionUpdate.SessionInfoUpdate(title = "Current title"), null)
            currentOperations.notify(SessionUpdate.AvailableCommandsUpdate(
                listOf(AvailableCommand("current-command", "Current commands")),
            ), null)
            assertEquals("\"updated-model\"", store.sessionConfiguration(sessionId)["acp.config:model"])
            verify(repository).updateTitle(sessionId, "Current title")
            assertEquals(3, messages.count { it["method"] == "session/update" })

            val approval = async(start = CoroutineStart.UNDISPATCHED) {
                currentOperations.requestPermissions(tool, emptyList(), null)
            }
            val request = messages.single { it["method"] == "session/request_permission" }
            val requestId = request["id"]
            assertEquals(AcpAgentProfileStore.XIAOWAN_AGENT_ID, registry.ownerFor(requestId)?.agentId)
            runtime.handleMethod("respondToServerRequest", mapOf(
                "requestId" to requestId,
                "response" to mapOf("decision" to "decline"),
            ))
            assertEquals(RequestPermissionOutcome.Cancelled, approval.await().outcome)
            assertNull(registry.ownerFor(requestId))

            val elicitation = async(start = CoroutineStart.UNDISPATCHED) {
                runtime.globalHandler(currentConnection).createElicitation(inputRequest)
            }
            val input = messages.single { it["method"] == "elicitation/create" }
            runtime.handleMethod("respondToServerRequest", mapOf(
                "requestId" to input["id"],
                "response" to mapOf("action" to "cancel"),
            ))
            assertEquals(ElicitationAction.Cancel, elicitation.await().action)
            assertNull(registry.ownerFor(input["id"]))
            assertFalse(runtime.hasActiveTurns())
        } finally {
            if (lock.isLocked) lock.unlock()
            scope.cancel()
        }
    }

    @Test
    fun `a turn that needs approval asks after an earlier turn was allowed`() = runBlocking {
        val messages = mutableListOf<Map<String, Any?>>()
        val runtime = approvalRuntime() { messages += it }
        val session = FakeModeSession("default")
        val operations = runtime.operations(session.sessionId.value)

        runtime.applyTurnPermissionPolicy(session, mapOf("approvalPolicy" to "never"))
        assertEquals("allow_once", operations.selectedOption())
        assertTrue(messages.isEmpty())

        runtime.applyTurnPermissionPolicy(session, mapOf(REQUIRE_APPROVAL_ARG to true))
        val confirmed = async(start = CoroutineStart.UNDISPATCHED) {
            PrivilegedToolConfirmation.request(
                PrivilegedActionPolicy.ACTION_SHELL_EXEC, "tool",
                AgentPermissionRequester { _, _, _ ->
                    isAllowedAcpPermissionOutcome(Json.encodeToJsonElement(
                        RequestPermissionResponse.serializer(),
                        operations.requestPermissions(approvalTool, approvalOptions, null),
                    ))
                },
                valid = { true }, title = "Run", detail = "id",
            )
        }
        val request = messages.single { it["method"] == "session/request_permission" }
        assertFalse(confirmed.isCompleted)
        runtime.handleMethod("respondToServerRequest", mapOf(
            "requestId" to request["id"], "response" to mapOf("decision" to "decline"),
        ))
        assertFalse(confirmed.await())
    }

    @Test
    fun `replies reach the process that asked when one Agent runs twice`() = runBlocking {
        val registry = AcpServerRequestOwnerRegistry()
        val messages = mutableListOf<Map<String, Any?>>()
        val runtimes = listOf("codex-acp", "codex-acp#2").associateWith { key ->
            approvalRuntime(agentId = "codex-acp", processKey = key, registry = registry) { messages += it }
        }
        fun ask(key: String, sessionId: String?) = async(start = CoroutineStart.UNDISPATCHED) {
            runtimes.getValue(key).extensionRequest(7, sessionId)
        }
        suspend fun reply(requestId: Any?, sessionId: String?) {
            val owner = registry.resolve(requestId, "codex-acp", sessionId)!!
            runtimes.getValue(owner.processKey).handleMethod("respondToServerRequest", mapOf(
                "requestId" to requestId, "agentId" to owner.agentId, "response" to mapOf("ok" to true),
            ))
        }

        val first = ask("codex-acp", "chat-1")
        val second = ask("codex-acp#2", "chat-2")
        assertEquals(listOf("codex-acp", "codex-acp#2"), messages.map { it["_sourceProcessKey"] })
        assertEquals(listOf("codex-acp", "codex-acp"), messages.map { it["_sourceAgentId"] })
        assertEquals(1, messages.map { it["id"].toString() }.distinct().size)
        reply(messages[1]["id"], "chat-2")
        withTimeout(5_000) { second.await() }
        assertFalse(first.isCompleted)
        assertEquals("codex-acp", registry.ownerFor("7")?.processKey)
        reply(messages[0]["id"], "chat-1")
        withTimeout(5_000) { first.await() }

        // Without a session only the id is left to name the process.
        messages.clear()
        val plain = ask("codex-acp", null)
        val additional = ask("codex-acp#2", null)
        assertEquals("7", messages[0]["id"].toString())
        reply(messages[1]["id"], null)
        withTimeout(5_000) { additional.await() }
        assertFalse(plain.isCompleted)
        reply(messages[0]["id"], null)
        withTimeout(5_000) { plain.await() }
        assertNull(registry.ownerFor("7"))
    }

    @Test
    fun `an unanswered required approval is denied and an attended one keeps waiting`() = runBlocking {
        val runtime = approvalRuntime(approvalTimeoutMillis = 50) {}
        val session = FakeModeSession("default")
        val operations = runtime.operations(session.sessionId.value)

        runtime.applyTurnPermissionPolicy(session, mapOf(REQUIRE_APPROVAL_ARG to true))
        assertEquals("reject_once", withTimeout(5_000) { operations.selectedOption() })
        assertTrue((runtime.field("pendingPermissions") as Map<*, *>).isEmpty())

        runtime.applyTurnPermissionPolicy(session, mapOf("approvalPolicy" to "on-request"))
        assertNull(withTimeoutOrNull(300) { operations.selectedOption() })
    }

    @Test
    fun `a turn that needs approval gets a known asking mode or is refused`() = runBlocking {
        val approval = mapOf(REQUIRE_APPROVAL_ARG to true)
        val claude = approvalRuntime() {}
        val codex = approvalRuntime(agentId = "codex-acp") {}

        listOf("bypassPermissions", "acceptEdits", "plan", "somethingNew").forEach { mode ->
            val options = FakeModeSession(mode, "default", asOption = true)
            claude.applyTurnPermissionPolicy(options, approval)
            assertEquals(listOf("default"), options.selected)
            val modes = FakeModeSession(mode, "default")
            claude.applyTurnPermissionPolicy(modes, approval)
            assertEquals("default", modes.selected.last())
        }
        // In "agent" a model reviews the requests, not the user.
        val reviewed = FakeModeSession("agent", "read-only", "agent-full-access")
        codex.applyTurnPermissionPolicy(reviewed, approval)
        assertEquals("read-only", reviewed.selected.last())

        suspend fun assertRefused(runtime: LocalAcpRuntime, session: ClientSession) {
            val error = runCatching { runtime.applyTurnPermissionPolicy(session, approval) }.exceptionOrNull()
            assertTrue("$error", error is IllegalStateException && "needs approval" in error.message.orEmpty())
        }
        listOf(true, false).forEach { asOption ->
            assertRefused(claude, FakeModeSession("bypassPermissions", asOption = asOption))
            assertRefused(claude, FakeModeSession("somethingNew", asOption = asOption))
            assertRefused(codex, FakeModeSession("agent", asOption = asOption))
        }
        assertRefused(claude, FakeModeSession())
        assertRefused(approvalRuntime(agentId = "opencode-acp") {}, FakeModeSession("default"))
    }

    @Test
    fun `an Agent without modes runs with approval only when it is known to ask`() = runBlocking {
        val approval = mapOf(REQUIRE_APPROVAL_ARG to true)
        listOf("xiaowan-acp").forEach { agentId ->
            val runtime = approvalRuntime(agentId = agentId) {}
            runtime.applyTurnPermissionPolicy(FakeModeSession(), approval)
            assertTrue(runCatching {
                runtime.applyTurnPermissionPolicy(FakeModeSession("default"), approval)
            }.isFailure)
        }
    }

    private val approvalTool = SessionUpdate.ToolCallUpdate(toolCallId = ToolCallId("tool"))
    private val approvalOptions = listOf(
        PermissionOption(PermissionOptionId("allow_once"), "Allow", PermissionOptionKind.ALLOW_ONCE),
        PermissionOption(PermissionOptionId("reject_once"), "Reject", PermissionOptionKind.REJECT_ONCE),
    )

    private suspend fun ClientSessionOperations.selectedOption(): String? =
        (requestPermissions(approvalTool, approvalOptions, null).outcome as? RequestPermissionOutcome.Selected)
            ?.optionId?.value

    private fun approvalRuntime(
        approvalTimeoutMillis: Long = 60_000,
        agentId: String = "claude-code-acp",
        processKey: String = agentId,
        registry: AcpServerRequestOwnerRegistry = AcpServerRequestOwnerRegistry(),
        onMessage: suspend (Map<String, Any?>) -> Unit,
    ): LocalAcpRuntime {
        val context = acpProfileStoreTestContext(folder.root)
        return LocalAcpRuntime(
            context, approvalScope, mock(AgentSessionBindingRepository::class.java), AcpAgentProfileStore(context),
            ownerAgentId = agentId,
            processKey = processKey,
            serverRequestOwners = registry,
            currentDistribution = { TerminalDistribution.alpine },
            prepareLaunchEnvironment = { _, _, _ -> PreparedAcpLaunch(emptyMap()) },
            buildHandoffContext = { _, _ -> null },
            scheduleToolBridge = mock(AgentScheduleToolBridge::class.java),
            approvalTimeoutMillis = approvalTimeoutMillis,
            onMessage = onMessage,
        ).also { it.setField("connection", mock(AcpRuntimeConnection::class.java)) }
    }

    /** Like the SDK session, its current mode does not change when the client sets one. */
    private class FakeModeSession(
        vararg modes: String,
        asOption: Boolean = false,
        delegate: ClientSession = mock(ClientSession::class.java),
    ) : ClientSession by delegate {
        val selected = mutableListOf<String>()
        private val current = modes.firstOrNull().orEmpty()
        override val sessionId = SessionId("approval-session")
        override val modesSupported = !asOption && modes.isNotEmpty()
        override val availableModes = modes.map { SessionMode(SessionModeId(it), it) }
        override val currentMode = MutableStateFlow(SessionModeId(current))
        override val configOptionsSupported = asOption
        override val configOptions = MutableStateFlow<List<SessionConfigOption>>(listOf(
            SessionConfigOption.Select(
                id = SessionConfigId("mode"), name = "Mode", category = SessionConfigOptionCategory.MODE,
                currentValue = SessionConfigValueId(current),
                options = SessionConfigSelectOptions.Flat(modes.map {
                    SessionConfigSelectOption(SessionConfigValueId(it), it)
                }),
            ),
        ))

        override suspend fun setMode(
            modeId: SessionModeId,
            _meta: kotlinx.serialization.json.JsonElement?,
        ): SetSessionModeResponse {
            selected += modeId.value
            return SetSessionModeResponse()
        }

        override suspend fun setConfigOption(
            configId: SessionConfigId,
            value: SessionConfigOptionValue,
            _meta: kotlinx.serialization.json.JsonElement?,
        ): SetSessionConfigOptionResponse {
            selected += (value as SessionConfigOptionValue.StringValue).value
            return SetSessionConfigOptionResponse(emptyList())
        }
    }

    private fun modelOption(value: String) = SessionConfigOption.Select(
        id = SessionConfigId("model"), name = "Model", category = SessionConfigOptionCategory.MODEL,
        currentValue = SessionConfigValueId(value),
        options = SessionConfigSelectOptions.Flat(listOf(
            SessionConfigSelectOption(SessionConfigValueId(value), value),
        )),
    )

    private suspend fun LocalAcpRuntime.operations(sessionId: String): ClientSessionOperations {
        val factory = javaClass.getDeclaredMethod("operationsFactory").run {
            isAccessible = true
            invoke(this@operations) as ClientOperationsFactory
        }
        return factory.createClientOperations(SessionId(sessionId), mock(AcpCreatedSessionResponse::class.java))
    }

    private fun LocalAcpRuntime.globalHandler(connection: AcpRuntimeConnection): GlobalElicitationHandler =
        javaClass.getDeclaredMethod("globalElicitationHandler", AcpRuntimeConnection::class.java).run {
            isAccessible = true
            invoke(this@globalHandler, connection) as GlobalElicitationHandler
        }

    private suspend fun LocalAcpRuntime.extensionRequest(id: Int, sessionId: String?): Any? =
        suspendCoroutineUninterceptedOrReturn { continuation ->
            javaClass.declaredMethods.single { it.name == "awaitAgentExtensionRequest" }
                .apply { isAccessible = true }
                .invoke(
                    this, Json.parseToJsonElement("$id"), "_codex/ask",
                    Json.parseToJsonElement(if (sessionId == null) "{}" else """{"sessionId":"$sessionId"}"""),
                    field("connection"), continuation,
                )
        }

    private fun LocalAcpRuntime.setField(name: String, value: Any) {
        javaClass.getDeclaredField(name).apply { isAccessible = true }.set(this, value)
    }

    private fun LocalAcpRuntime.field(name: String): Any? =
        javaClass.getDeclaredField(name).apply { isAccessible = true }.get(this)
}
