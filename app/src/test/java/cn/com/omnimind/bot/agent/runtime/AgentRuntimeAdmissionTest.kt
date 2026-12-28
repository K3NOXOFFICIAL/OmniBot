package cn.com.omnimind.bot.agent.runtime

import android.app.Application
import android.content.Context
import android.content.ContextWrapper
import android.content.res.AssetManager
import cn.com.omnimind.baselib.database.DatabaseHelper
import com.ai.assistance.operit.terminal.TerminalManager
import com.ai.assistance.operit.terminal.provider.type.HiddenExecResult
import cn.com.omnimind.bot.webchat.ConversationDomainService
import com.google.gson.Gson
import com.google.gson.JsonNull
import com.google.gson.JsonParser
import com.rk.terminal.runtime.TerminalDistribution
import com.tencent.mmkv.MMKV
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.runBlocking
import kotlin.coroutines.intrinsics.suspendCoroutineUninterceptedOrReturn
import org.junit.After
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.ArgumentMatchers.anyString
import org.mockito.Mockito
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.io.File

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class AgentRuntimeAdmissionTest {
    private val managers = mutableListOf<AgentRuntimeManager>()

    private fun fixture(): Pair<Context, AgentRuntimeManager> {
        val app: Application = RuntimeEnvironment.getApplication()
        com.rk.libcommons.application = app
        DatabaseHelper.init(app)
        val assets = Mockito.mock(AssetManager::class.java)
        Mockito.`when`(assets.open(anyString())).thenAnswer { call ->
            File("src/main/assets", call.getArgument<String>(0)).inputStream()
        }
        val context = object : ContextWrapper(app) {
            override fun getAssets(): AssetManager = assets
            override fun getApplicationContext(): Context = this
        }
        val constructor = AgentRuntimeManager::class.java.getDeclaredConstructor(Context::class.java)
        constructor.isAccessible = true
        return context to constructor.newInstance(context).also(managers::add)
    }

    @After fun closeScopes() {
        managers.forEach { (field(it, "scope") as CoroutineScope).cancel() }
    }

    private fun field(manager: AgentRuntimeManager, name: String): Any? =
        AgentRuntimeManager::class.java.getDeclaredField(name).apply { isAccessible = true }.get(manager)

    /** Stands in for a connected Agent process and records what reaches it. */
    private fun connectedRuntime(
        manager: AgentRuntimeManager, agentId: String, offersOption: Boolean, activeTurn: Boolean, calls: MutableList<String>,
    ) {
        var connected = true
        val runtime = Mockito.mock(LocalAcpRuntime::class.java) { call ->
            when (call.method.name) {
                "isConnected" -> connected
                "hasActiveTurns" -> activeTurn
                "disconnect" -> { connected = false; calls += "disconnect"; Unit }
                "connect" -> { connected = true; calls += "connect"; Unit }
                "prepareRequest" -> {
                    val method = call.getArgument<String>(0)
                    val args = call.getArgument<Map<String, Any?>>(1)
                    val operation: suspend () -> Any? = {
                        val value = args["value"]?.let { " ${args["configId"]}=$it" }.orEmpty()
                        calls += "$method ${args["conversationId"]}$value"
                        check(method == "session/prompt" || offersOption) { "no such option" }
                        emptyMap<String, Any?>()
                    }
                    operation
                }
                else -> Mockito.RETURNS_DEFAULTS.answer(call)
            }
        }
        // connect() reads its default distribution from the instance; a mock has none.
        LocalAcpRuntime::class.java.getDeclaredField("currentDistribution").apply { isAccessible = true }
            .set(runtime, { TerminalDistribution.ubuntu })
        @Suppress("UNCHECKED_CAST")
        (field(manager, "localAcpRuntimes") as MutableMap<String, LocalAcpRuntime>)[agentId] = runtime
    }

    private suspend fun chatWithLimit(domain: ConversationDomainService, agentId: String, limit: Int): Long {
        val chat = domain.createConversation("Chat $limit", "agent", agentId = agentId)
        val id = (chat.getValue("id") as Number).toLong()
        DatabaseHelper.updateConversationPromptThreshold(id, limit)
        return id
    }

    private suspend fun prompt(manager: AgentRuntimeManager, agentId: String, conversationId: Long) =
        manager.handleMethod("session/prompt", mapOf("agentId" to agentId, "conversationId" to conversationId))

    @Test fun eachChatOnARunningAgentGetsItsOwnStoredContextLimitBeforeItsPrompt() = runBlocking {
        val (context, manager) = fixture()
        val domain = ConversationDomainService(context)
        val agent = AcpAgentProfileStore(context).list()
            .first { AcpHarnessAdapters.forProfile(it).configAdapterId == "claude-code" }.id
        val large = chatWithLimit(domain, agent, 512_000)
        val small = chatWithLimit(domain, agent, 200_000)
        val calls = mutableListOf<String>()
        connectedRuntime(manager, agent, offersOption = true, activeTurn = false, calls)
        for (id in listOf(large, small, large)) prompt(manager, agent, id)
        assertEquals(listOf(
            "session/set_config_option $large context_window=512000", "session/prompt $large",
            "session/set_config_option $small context_window=200000", "session/prompt $small",
            "session/prompt $large",
        ), calls)
    }

    @Test fun anAgentWithoutTheOptionReconnectsWithTheLimitOnlyWhileNoTurnIsActive() = runBlocking {
        for (activeTurn in listOf(false, true)) {
            val (context, manager) = fixture()
            val agent = AcpAgentProfileStore(context).list()
                .first { AcpHarnessAdapters.forProfile(it).configAdapterId == "claude-code" }.id
            val id = chatWithLimit(ConversationDomainService(context), agent, 512_000)
            val calls = mutableListOf<String>()
            connectedRuntime(manager, agent, offersOption = false, activeTurn = activeTurn, calls)
            // During a turn of another chat, this one gets its limit in an additional process.
            val additionalCalls = mutableListOf<String>()
            if (activeTurn) connectedRuntime(manager, "$agent#2", offersOption = false, activeTurn = false, additionalCalls)
            prompt(manager, agent, id)
            assertEquals(if (activeTurn) 0 else 1, calls.count { it == "disconnect" })
            assertEquals(if (activeTurn) 0 else 1, calls.count { it == "connect" })
            val served = if (activeTurn) additionalCalls else calls
            assertEquals("session/prompt $id", served.last())
            assertEquals(1, served.count { it == "connect" })
            assertEquals(0, calls.count { activeTurn && it.startsWith("session/prompt") })
            val requested = field(manager, "requestedContextLimits") as Map<*, *>
            assertEquals(if (activeTurn) null else 512_000, requested[agent])
            assertEquals(if (activeTurn) 512_000 else null, requested["$agent#2"])
        }
    }

    @Test fun aChatCreatedBeforeAnyLimitKeepsTheAgentDefaultUntilItsUserChoosesOne() = runBlocking {
        val (context, manager) = fixture()
        val domain = ConversationDomainService(context)
        val agent = AcpAgentProfileStore(context).list()
            .first { AcpHarnessAdapters.forProfile(it).configAdapterId == "claude-code" }.id
        val old = (domain.createConversation("Old", "agent", agentId = agent).getValue("id") as Number).toLong()
        assertEquals(128_000, domain.promptTokenThreshold(old))
        chatWithLimit(domain, agent, 512_000)
        UserContextLimits.remember(context, "chat-model", 512_000)
        assertNotNull(UserContextLimits.latest(context))
        val calls = mutableListOf<String>()
        connectedRuntime(manager, agent, offersOption = false, activeTurn = false, calls)
        prompt(manager, agent, old)
        assertEquals(listOf("session/prompt $old"), calls)

        // The same value chosen by the user is applied.
        domain.updateConversationPromptTokenThreshold(old, 128_000)
        calls.clear()
        prompt(manager, agent, old)
        assertEquals("session/set_config_option $old context_window=128000", calls.first())
    }

    @Test fun anOwnLoginAgentThatIgnoresTheLaunchLimitGetsTheChatLimitAsAnOption() = runBlocking {
        val (context, manager) = fixture()
        val profile = AcpAgentProfileStore(context).list()
            .first { AcpHarnessAdapters.forProfile(it).configAdapterId == "kimi-code" }.copy(ownLogin = true)
        val agent = profile.id
        assertFalse(AcpAgentProfileStore.usesSharedProvider(profile))
        val id = chatWithLimit(ConversationDomainService(context), agent, 512_000)
        // The launch gets the user's default, which equals the chat limit.
        UserContextLimits.remember(context, "chat-model", 512_000)
        // The launch reads and writes its config through the terminal; an empty file stands in.
        val terminal = TerminalManager::class.java.getDeclaredField("INSTANCE").apply { isAccessible = true }
        terminal.set(null, Mockito.mock(TerminalManager::class.java) { call ->
            if (call.method.name == "executeHiddenCommand") HiddenExecResult(output = "", exitCode = 0)
            else Mockito.RETURNS_DEFAULTS.answer(call)
        })
        try {
            suspendCoroutineUninterceptedOrReturn<Any?> { continuation ->
                AgentRuntimeManager::class.java.declaredMethods
                    .first { it.name == "prepareLocalAcpLaunch" && it.parameterCount == 4 }
                    .apply { isAccessible = true }
                    .invoke(manager, profile, AcpLaunchPreparation.PROCESS, profile.id, continuation)
            }
        } finally {
            terminal.set(null, null)
        }
        val calls = mutableListOf<String>()
        connectedRuntime(manager, agent, offersOption = true, activeTurn = false, calls)
        prompt(manager, agent, id)
        assertEquals(listOf("session/set_config_option $id context_window=512000", "session/prompt $id"), calls)
    }

    @Test fun aLimitIsSavedUnderTheModelOfTheConversationAndNewChatsKeepIt() = runBlocking {
        val (context, _) = fixture()
        val domain = ConversationDomainService(context)
        val id = chatWithLimit(domain, "opencode-acp", 128_000)
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).edit().putString(
            "flutter.conversation_model_overrides_v1",
            """{"$id":{"conversationId":$id,"providerProfileId":"p","modelId":"chat-model"}}""",
        ).commit()
        domain.updateConversationPromptTokenThreshold(id, 512_000)
        assertEquals(512_000, UserContextLimits.forModel(context, "chat-model"))
        val next = domain.createConversation("Next", "agent", agentId = "opencode-acp")
        assertEquals(512_000, (next.getValue("promptTokenThreshold") as Number).toInt())
        val remote = domain.createConversation("Remote", "agent", agentId = REMOTE_CODEX_AGENT_ID)
        val remoteId = (remote.getValue("id") as Number).toLong()
        assertTrue(runCatching { domain.updateConversationPromptTokenThreshold(remoteId, 256_000) }.isFailure)
        assertEquals(512_000, domain.promptTokenThreshold(remoteId))
    }

    @Test fun directoryAndMissingIdentityNeverCreateAnAgentTransport() = runBlocking {
        val (_, manager) = fixture()
        val catalog = manager.handleMethod("agent/list", emptyMap()) as Map<*, *>
        assertFalse(catalog.containsKey("selectedAgentId"))
        assertTrue((catalog["agents"] as List<*>).isNotEmpty())
        for (method in listOf("status", "initialize", "session/new")) {
            val error = runCatching { manager.handleMethod(method, emptyMap()) }.exceptionOrNull()
            assertTrue(error?.message.orEmpty().contains("agent_identity_required"))
        }
        assertTrue((field(manager, "localAcpRuntimes") as Map<*, *>).isEmpty())
        assertNull(field(manager, "session"))
    }

    @Test fun remoteCodexGetsThePersonalizationUntilAPromptSucceeds() = runBlocking {
        val (context, manager) = fixture()
        CodexRemoteBridgeConfigStore(context).write(CodexRemoteBridgeConfig(
            enabled = true, bridgeUrl = "http://127.0.0.1:1", cwd = "/remote",
        ))
        val prompts = mutableListOf<List<*>>()
        val session = Mockito.mock(RemoteCodexAppServerSession::class.java) { call ->
            when (call.method.name) {
                "isRunning" -> true
                "sendRequest" -> {
                    prompts += (call.getArgument<Any?>(1) as Map<*, *>)["prompt"] as List<*>
                    if (prompts.size == 1) throw IllegalStateException("connection lost")
                    mapOf("result" to mapOf("stopReason" to "end_turn"))
                }
                else -> Mockito.RETURNS_DEFAULTS.answer(call)
            }
        }
        AgentRuntimeManager::class.java.getDeclaredField("session").apply { isAccessible = true }.set(manager, session)
        val settings = Mockito.mock(MMKV::class.java)
        Mockito.`when`(settings.decodeString("agent_personalization_v1"))
            .thenReturn("""{"global":{"instructions":"Say please."}}""")
        Mockito.mockStatic(MMKV::class.java).use { store ->
            store.`when`<MMKV> { MMKV.defaultMMKV() }.thenReturn(settings)
            for (turn in 1..3) runCatching {
                manager.handleMethod("session/prompt", mapOf("agentId" to REMOTE_CODEX_AGENT_ID,
                    "sessionId" to "remote", "requestId" to "turn-$turn", "text" to "hello"))
            }.onFailure { assertEquals("connection lost", it.message) }
        }
        assertEquals(listOf(2, 2, 1), prompts.map { it.size })
        val block = (prompts[1][1] as Map<*, *>)["text"].toString()
        assertTrue(block.contains("Say please."))

        fun echo(text: String) = withoutPersonalizationEcho(linkedMapOf("method" to "session/update", "params" to mapOf(
            "update" to mapOf("sessionUpdate" to "user_message_chunk", "content" to mapOf("type" to "text", "text" to text)))))
        assertNull(echo(block))
        assertFalse(echo("hello$block").toString().contains("Say please."))
        assertEquals("hello", RemoteHistoryUserContent.extract(prompts[1]).text)
    }

    @Test fun unknownMethodDoesNotLaunchItsExplicitAgentAndRemoteSettingsCannotRedirectLocalStatus() = runBlocking {
        val (context, manager) = fixture()
        CodexRemoteBridgeConfigStore(context).write(CodexRemoteBridgeConfig(
            enabled = true, bridgeUrl = "http://127.0.0.1:1", cwd = "/remote",
        ))
        val error = runCatching {
            manager.handleMethod("session/typo", mapOf("agentId" to "opencode-acp"))
        }.exceptionOrNull()
        assertTrue(error is UnsupportedOperationException)
        val runtime = (field(manager, "localAcpRuntimes") as Map<*, *>)["opencode-acp"] as LocalAcpRuntime
        assertFalse(runtime.isConnected)
        assertFalse(File(context.applicationInfo.dataDir, "local").exists())
        assertNull(field(manager, "session"))
        val status = manager.handleMethod("status", mapOf("agentId" to "xiaowan-acp")) as Map<*, *>
        assertEquals("xiaowan-acp", status["activeAgentId"])
        assertEquals("local", status["runtime"])
        assertNull(field(manager, "session"))
    }

    @Test fun remoteConversationCancellationDoesNotConsultAnUnrelatedLocalSessionIndex() = runBlocking {
        val (context, manager) = fixture()
        val profiles = AcpAgentProfileStore(context)
        val domain = ConversationDomainService(context)
        val local = domain.createConversation("Local", "agent", agentId = "xiaowan-acp")
        profiles.bindSession("same-session-id", "xiaowan-acp")
        AgentSessionBindingRepository(context).ensureBinding(
            "same-session-id", "xiaowan-acp", (local.getValue("id") as Number).toLong(),
        )
        val remote = domain.createConversation("Remote", "agent", agentId = REMOTE_CODEX_AGENT_ID)
        val id = (remote.getValue("id") as Number).toLong()
        val response = manager.handleMethod("session/cancel", mapOf(
            "conversationId" to id, "sessionId" to "same-session-id",
        )) as Map<*, *>
        assertEquals(false, response["cancelled"])
        assertEquals(REMOTE_CODEX_AGENT_ID, profiles.agentIdForConversation(id))
        assertEquals("xiaowan-acp", profiles.agentIdForSession("same-session-id"))
        assertTrue((field(manager, "localAcpRuntimes") as Map<*, *>).isEmpty())
        assertNull(field(manager, "session"))
    }

    @Test fun remoteExtensionsNotificationsAndAuthenticationPreserveOnlyTheirWirePayload() = runBlocking {
        val (context, manager) = fixture()
        CodexRemoteBridgeConfigStore(context).write(CodexRemoteBridgeConfig(
            enabled = true, bridgeUrl = "http://127.0.0.1:1", cwd = "/remote",
        ))
        val connection = EchoConnection()
        val transport = RemoteCodexAppServerSession(this, {}, { connection })
        transport.start("test")
        AgentRuntimeManager::class.java.getDeclaredField("session").apply { isAccessible = true }
            .set(manager, transport)
        try {
            for (params in listOf<Any?>(
                mapOf("agentId" to "vendor-id", "params" to listOf(1, 2)),
                listOf("one", false), "scalar", 7, false, null,
            )) {
                manager.handleMethod("_vendor/call", mapOf("agentId" to REMOTE_CODEX_AGENT_ID, "params" to params))
                val request = connection.writes.last { it["method"]?.asString == "_vendor/call" }
                assertEquals(Gson().toJsonTree(params), request["params"] ?: JsonNull.INSTANCE)
            }
            manager.handleMethod("notifyAcpExtension", mapOf(
                "agentId" to REMOTE_CODEX_AGENT_ID, "method" to "_vendor/changed", "params" to listOf(1, 2),
            ))
            val notification = connection.writes.last()
            assertEquals("_vendor/changed", notification["method"].asString)
            assertFalse(notification.has("id"))
            assertEquals(JsonParser.parseString("[1,2]"), notification["params"])
            for ((hostMethod, wireMethod) in listOf(
                "auth/authenticate" to "authenticate", "auth/logout" to "logout",
                "auth/providers/list" to "providers/list", "auth/providers/set" to "providers/set",
                "auth/providers/disable" to "providers/disable",
            )) {
                manager.handleMethod(hostMethod, mapOf("agentId" to REMOTE_CODEX_AGENT_ID, "methodId" to "login"))
                val request = connection.writes.last { it["method"]?.asString == wireMethod }
                assertEquals(JsonParser.parseString("""{"methodId":"login"}"""), request["params"])
            }
        } finally {
            transport.disconnect()
        }
    }

    private class EchoConnection : RemoteCodexAppServerConnection {
        override val isRunning = true
        val writes = mutableListOf<com.google.gson.JsonObject>()
        private lateinit var stdout: suspend (String) -> Unit
        override suspend fun start(
            onStdoutLine: suspend (String) -> Unit,
            onStderrLine: suspend (String) -> Unit,
            onExit: suspend (Int?) -> Unit,
        ) { stdout = onStdoutLine }
        override suspend fun writeLine(line: String) {
            val request = JsonParser.parseString(line).asJsonObject
            writes += request
            request["id"]?.let { stdout("""{"jsonrpc":"2.0","id":$it,"result":{}}""") }
        }
        override suspend fun close() = Unit
    }
}
