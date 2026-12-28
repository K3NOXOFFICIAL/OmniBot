package cn.com.omnimind.bot.agent.runtime

import android.app.Application
import android.content.Context
import android.content.ContextWrapper
import android.content.res.AssetManager
import cn.com.omnimind.baselib.database.DatabaseHelper
import cn.com.omnimind.baselib.llm.ModelProviderConfigStore
import cn.com.omnimind.bot.webchat.ConversationDomainService
import com.google.gson.Gson
import com.rk.terminal.runtime.TerminalDistribution
import com.tencent.mmkv.MMKV
import java.io.File
import java.lang.reflect.Proxy
import kotlin.coroutines.intrinsics.suspendCoroutineUninterceptedOrReturn
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.ArgumentMatchers.anyString
import org.mockito.MockedStatic
import org.mockito.Mockito
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/** One Agent process serves many conversations. None of them may change what another one runs on. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class ConversationProviderIsolationTest {
    private lateinit var context: Context
    private lateinit var manager: AgentRuntimeManager
    private lateinit var mmkv: MockedStatic<MMKV>
    private var previousSecrets: Any? = null
    @Volatile private var activeTurn = false
    /** Session of the running reply of each process. */
    private val replies = java.util.concurrent.ConcurrentHashMap<String, String>()
    /** Sessions that each process has open. */
    private val open = java.util.concurrent.ConcurrentHashMap<String, Set<String>>()
    private var duringRequest: suspend () -> Unit = {}
    private var refusedModel: String? = null
    private var listed: Map<String, Any?> = emptyMap()
    private val calls = java.util.concurrent.CopyOnWriteArrayList<String>()

    private val secretStore = ModelProviderConfigStore::class.java.getDeclaredField("secretStore")
        .apply { isAccessible = true }

    @Before fun setUp() {
        val app: Application = RuntimeEnvironment.getApplication()
        com.rk.libcommons.application = app
        DatabaseHelper.init(app)
        val assets = Mockito.mock(AssetManager::class.java)
        Mockito.`when`(assets.open(anyString())).thenAnswer { call ->
            File("src/main/assets", call.getArgument<String>(0)).inputStream()
        }
        context = object : ContextWrapper(app) {
            override fun getAssets(): AssetManager = assets
            override fun getApplicationContext(): Context = this
        }
        previousSecrets = secretStore.get(null)
        val secrets = mutableMapOf<Any?, Any?>()
        secretStore.set(null, Proxy.newProxyInstance(javaClass.classLoader, arrayOf(secretStore.type)) { _, method, args ->
            // Kotlin adds the module name to an internal method.
            when (method.name.substringBefore('$').substringBefore('-')) {
                "isAvailable" -> true
                "readProfile" -> secrets[args[0]]
                "writeProfile" -> { secrets[args[0]] = args[1]; null }
                else -> null
            }
        })
        val profiles = Gson().toJson(listOf("one", "two").map {
            mapOf("id" to it, "name" to it, "baseUrl" to "https://$it.invalid/v1", "apiKey" to "key-$it")
        })
        val stored = mutableMapOf<String, Any?>(
            "model_provider_profiles_v1" to profiles,
            "scene_model_binding_map_v1" to
                """{"scene.dispatch.model":{"sceneId":"scene.dispatch.model","providerProfileId":"one","modelId":"m1"}}""",
        )
        val settings = Mockito.mock(MMKV::class.java) { call ->
            when (call.method.name) {
                "encode" -> { stored[call.getArgument(0)] = call.getArgument(1); true }
                "decodeString" -> stored[call.getArgument<String>(0)]
                "decodeBool" -> stored[call.getArgument<String>(0)] ?: true
                else -> Mockito.RETURNS_DEFAULTS.answer(call)
            }
        }
        mmkv = Mockito.mockStatic(MMKV::class.java)
        mmkv.`when`<MMKV> { MMKV.defaultMMKV() }.thenReturn(settings)
        val constructor = AgentRuntimeManager::class.java.getDeclaredConstructor(Context::class.java)
        manager = constructor.apply { isAccessible = true }.newInstance(context)
        assertEquals("key-two", ModelProviderConfigStore.getProfile("two")?.apiKey)
        assertEquals(AgentModelSelection("one", "m1"), AgentDispatchConfiguration.selection())
    }

    @After fun tearDown() {
        (field("scope") as CoroutineScope).cancel()
        mmkv.close()
        secretStore.set(null, previousSecrets)
    }

    private fun field(name: String): Any? =
        AgentRuntimeManager::class.java.getDeclaredField(name).apply { isAccessible = true }.get(manager)

    @Suppress("UNCHECKED_CAST")
    private fun <T> map(name: String) = field(name) as MutableMap<String, T>

    private fun agent(configAdapterId: String) = AcpAgentProfileStore(context).list()
        .first { AcpHarnessAdapters.forProfile(it).configAdapterId == configAdapterId }.id

    /** A process that was launched with [providers]; a reconnect launches it for the asking conversation. */
    private fun running(agentId: String, vararg providers: String) {
        map<LaunchedProviders>("launchedProviders")[agentId] =
            LaunchedProviders(AgentModelSelection("one", "m1"), providers.toSet())
        process(agentId, connected = true) { activeTurn }
    }

    /** The next additional process of the Agent. Its calls carry the number of the process. */
    private fun additional(agentId: String, number: Int = 2): String =
        "$agentId#$number".also { process(it, connected = false, prefix = "#$number ") { false } }

    private fun process(key: String, connected: Boolean, prefix: String = "", isReplying: () -> Boolean) {
        var isConnected = connected
        val runtime = Mockito.mock(LocalAcpRuntime::class.java) { call ->
            when (call.method.name) {
                "isConnected" -> isConnected
                "hasActiveTurns" -> isReplying() || replies.containsKey(key)
                "activeTurnIdForSession" -> "turn".takeIf { replies[key] == call.getArgument<String>(0) }
                "ownsSession" -> call.getArgument<String>(0) in open[key].orEmpty()
                "releaseSession" -> { open[key] = open[key].orEmpty() - call.getArgument<String>(0); calls += "${prefix}release"; Unit }
                "disconnect" -> { isConnected = false; calls += "${prefix}disconnect"; Unit }
                "connect" -> {
                    isConnected = true
                    val selection = map<AgentModelSelection>("requestedSelections").remove(key)
                    map<LaunchedProviders>("launchedProviders")[key] =
                        LaunchedProviders(selection, setOfNotNull(selection?.providerProfileId))
                    map<Int>("requestedContextLimits")[key]?.let { limit ->
                        (field("contextLimits") as AppliedContextLimits).launched(key, limit.takeIf { it > 0 })
                    }
                    calls += "${prefix}connect ${selection?.providerProfileId}"
                    Unit
                }
                "prepareRequest" -> {
                    val method = call.getArgument<String>(0)
                    val args = call.getArgument<Map<String, Any?>>(1)
                    val operation: suspend () -> Any? = {
                        calls += "$prefix$method ${args[CONVERSATION_MODEL_ARG] ?: args["value"]}"
                        duringRequest()
                        check(refusedModel == null || args["value"] != refusedModel) { "unknown model" }
                        check(args["configId"] != "context_window") { "unknown option" }
                        if (method == "session/list") listed else emptyMap<String, Any?>()
                    }
                    operation
                }
                else -> Mockito.RETURNS_DEFAULTS.answer(call)
            }
        }
        LocalAcpRuntime::class.java.getDeclaredField("currentDistribution").apply { isAccessible = true }
            .set(runtime, { TerminalDistribution.ubuntu })
        map<LocalAcpRuntime>("localAcpRuntimes")[key] = runtime
    }

    /** [first] is in the middle of a reply on Provider one, in the primary process. */
    private suspend fun replying(agentId: String, first: Long) {
        AgentSessionBindingRepository(context).ensureBinding("first", agentId, first)
        running(agentId, "one")
        open[agentId] = setOf("first")
        replies[agentId] = "first"
    }

    private suspend fun chat(agentId: String): Long =
        (ConversationDomainService(context).createConversation("Chat", "agent", agentId = agentId).getValue("id") as Number)
            .toLong()

    private fun choose(vararg choices: Pair<Long, AgentModelSelection>) {
        val json = Gson().toJson(choices.associate { (id, choice) ->
            "$id" to mapOf("providerProfileId" to choice.providerProfileId, "modelId" to choice.modelId)
        })
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).edit()
            .putString("flutter.conversation_model_overrides_v1", json).commit()
    }

    private suspend fun send(agentId: String, conversationId: Long, method: String = "session/prompt", vararg args: Pair<String, Any?>) =
        manager.handleMethod(method, mapOf("agentId" to agentId, "conversationId" to conversationId) + args)

    @Test fun messagesCannotBeDeletedWhileAPromptOfTheirChatRuns() = runBlocking {
        val agent = agent("claude-code")
        val (first, second) = List(2) { chat(agent) }
        running(agent, "one")
        val idle = mutableListOf<Boolean>()
        duringRequest = { listOf(first, second).mapTo(idle) { id -> runCatching { manager.whileIdle(id) {} }.isSuccess } }
        send(agent, first)
        assertEquals(listOf(false, true), idle)
        manager.whileIdle(first) {}
    }

    @Test fun theNextSessionOfAChatWithoutARecordKeepsItsModel() = runBlocking {
        val agent = agent("claude-code")
        val chat = chat(agent)
        running(agent, "one")
        AcpAgentProfileStore(context).saveNextSessionSettings(
            chat, AgentSessionSettings(null, mapOf("host.providerProfileId" to "one", "host.modelId" to "chosen")),
        )
        send(agent, chat)
        assertEquals("session/prompt chosen", calls.last())
    }

    @Test fun openingAnotherChatNeverReplacesTheProcess() = runBlocking {
        val agent = agent("claude-code")
        val other = chat(agent)
        choose(other to AgentModelSelection("two", "m2"))
        running(agent, "one")
        send(agent, other, "session/load")
        assertEquals(listOf("session/load null"), calls)
    }

    @Test fun anEditedProviderReachesOnlyAnIdleAgentThatRunsOnIt() = runBlocking {
        val agent = agent("claude-code")
        running(agent, "one")
        manager.invalidateSharedProviderRuntime("two")
        activeTurn = true
        manager.invalidateSharedProviderRuntime("one")
        assertEquals(emptyList<String>(), calls)
        // The edit takes effect by itself when the reply has ended.
        activeTurn = false
        withTimeout(10_000) { while (calls.isEmpty()) delay(50) }
        assertEquals(listOf("disconnect"), calls)
    }

    @Test fun aChatWithoutARecordNeverTakesTheProviderThatAnotherChatLaunched() = runBlocking {
        val agent = agent("claude-code")
        val web = chat(agent)
        AgentSessionBindingRepository(context).ensureBinding("web", agent, web)
        // Every accepted option also stores the model name, and "default" is the launch model of that process.
        AcpAgentProfileStore(context).saveSessionConfiguration("web", mapOf("acp.config:model" to "\"default\""))
        running(agent, "one", "two")
        map<LaunchedProviders>("launchedProviders")[agent] =
            LaunchedProviders(AgentModelSelection("two", "m2"), setOf("one", "two"))
        send(agent, web)
        send(agent, web, "session/set_config_option", "configId" to "model", "value" to "m5")
        send(agent, web)
        assertEquals(
            listOf(
                "session/set_config_option m1", "session/prompt m1", "session/set_config_option m5",
                "session/set_config_option m5", "session/prompt m5",
            ),
            calls,
        )
    }

    @Test fun aRefusedModelGetsItsOwnLaunchOnlyWhileNoReplyRuns() = runBlocking {
        val agent = agent("claude-code")
        val other = chat(agent)
        choose(other to AgentModelSelection("one", "m9"))
        refusedModel = "m9"
        running(agent, "one")
        send(agent, other)
        assertEquals(
            listOf("session/set_config_option m9", "disconnect", "connect one", "session/prompt m9"), calls,
        )
        calls.clear()
        choose(other to AgentModelSelection("one", "m8"))
        refusedModel = "m8"
        activeTurn = true
        AgentSessionBindingRepository(context).ensureBinding("bound", agent, other)
        additional(agent)
        send(agent, other)
        assertEquals(listOf("session/set_config_option m8", "#2 connect one", "#2 session/prompt m8"), calls)
    }

    @Test fun anotherProviderRunsBesideAReplyWithoutTouchingItsProcess() = runBlocking {
        for (adapter in listOf("claude-code", "codex", "kimi-code", "open-code", "pi")) {
            val agent = agent(adapter)
            val (first, second) = List(2) { chat(agent) }
            choose(first to AgentModelSelection("one", "m1"), second to AgentModelSelection("two", "m2"))
            AgentSessionBindingRepository(context).ensureBinding("second-$agent", agent, second)
            AgentSessionBindingRepository(context).ensureBinding("first-$agent", agent, first)
            running(agent, "one")
            val key = additional(agent)
            open[agent] = setOf("first-$agent", "second-$agent")
            replies[agent] = "first-$agent"
            calls.clear()
            send(agent, second)
            assertEquals(adapter, listOf("#2 connect two", "#2 release", "#2 session/prompt m2").map {
                if (it == "#2 release") "release" else it
            }, calls)
            assertEquals(setOf("first-$agent"), open[agent])
            assertEquals("one", map<LaunchedProviders>("launchedProviders")[agent]?.selection?.providerProfileId)

            // It stays there, and a change of the model there reaches that process only.
            open[key] = setOf("second-$agent")
            calls.clear()
            send(agent, second, "session/set_config_option", "configId" to "model", "value" to "m3")
            send(agent, second)
            assertTrue(calls.toString(), calls.isNotEmpty() && calls.all { it.startsWith("#2 ") })
            assertTrue(calls.toString(), calls.none { "connect" in it })
        }
    }

    @Test fun aLaunchLimitOfAnotherChatRunsBesideAReply() = runBlocking {
        val agent = agent("claude-code")
        val (first, limited) = List(2) { chat(agent) }
        DatabaseHelper.updateConversationPromptThreshold(limited, 32_000)
        UserContextLimits.remember(context, "m1", 32_000)
        replying(agent, first)
        additional(agent)
        send(agent, limited)
        assertEquals(
            listOf("session/set_config_option 32000", "#2 connect one", "#2 session/prompt m1"), calls,
        )
        val limits = field("contextLimits") as AppliedContextLimits
        assertEquals(null, limits.launchLimit(agent))
        assertEquals(32_000, limits.launchLimit("$agent#2"))
    }

    @Test fun requestsOfAChatReachTheProcessThatHasItsSession() = runBlocking {
        val agent = agent("claude-code")
        val (first, second) = List(2) { chat(agent) }
        choose(first to AgentModelSelection("one", "m1"), second to AgentModelSelection("two", "m2"))
        AgentSessionBindingRepository(context).ensureBinding("second", agent, second)
        replying(agent, first)
        val key = additional(agent)
        send(agent, second)
        open[key] = setOf("second")
        replies[key] = "second"
        calls.clear()
        for (method in listOf("session/cancel", "_session/steering", "session/close")) {
            send(agent, first, method, "sessionId" to "first")
            send(agent, second, method, "sessionId" to "second")
        }
        assertEquals(
            listOf("session/cancel", "_session/steering", "session/close").flatMap { listOf("$it null", "#2 $it null") },
            calls,
        )
    }

    @Test fun chatsThatChooseAtTheSameMomentNeverShareAWrongProcess() = runBlocking {
        val agent = agent("claude-code")
        val (first, second) = List(2) { chat(agent) }
        choose(first to AgentModelSelection("one", "m1"), second to AgentModelSelection("two", "m2"))
        // The mocked settings belong to this thread; AgentProcessReservationsTest covers several threads.
        repeat(20) {
            running(agent, "none")
            additional(agent)
            calls.clear()
            kotlinx.coroutines.coroutineScope {
                for (id in listOf(first, second)) launch { send(agent, id) }
            }
            for ((provider, model) in listOf("one" to "m1", "two" to "m2")) {
                val prompt = calls.singleOrNull { it.endsWith("session/prompt $model") }
                    ?: throw AssertionError("No single prompt for $model: $calls")
                val prefix = prompt.substringBefore("session/prompt")
                assertEquals(calls.toString(), "${prefix}connect $provider", calls.take(calls.indexOf(prompt))
                    .lastOrNull { it.startsWith("${prefix}connect") })
            }
        }
    }

    @Test fun aProcessThatAnotherChatLaunchedFirstIsNotUsedWithItsProvider() = runBlocking {
        val agent = agent("claude-code")
        val (first, second) = List(2) { chat(agent) }
        choose(first to AgentModelSelection("one", "m1"), second to AgentModelSelection("two", "m2"))
        running(agent, "one")
        additional(agent)
        val lock = kotlinx.coroutines.sync.Mutex(locked = true)
        map<kotlinx.coroutines.sync.Mutex>("launchLocks")[agent] = lock
        val prompt = launch { send(agent, first) }
        @Suppress("UNCHECKED_CAST")
        val reservations = field("processReservations") as AgentProcessReservations<AgentProcessLaunch>
        withTimeout(10_000) { while (reservations.usersOf(agent) == 0) delay(5) }
        // While the prompt waits for the lock, the process ends and starts again for the other chat.
        map<LaunchedProviders>("launchedProviders")[agent] =
            LaunchedProviders(AgentModelSelection("two", "m2"), setOf("two"))
        lock.unlock()
        prompt.join()
        assertEquals("session/prompt m1", calls.last().substringAfter("#2 "))
        val number = if (calls.last().startsWith("#2 ")) "$agent#2" else agent
        assertEquals("one", map<LaunchedProviders>("launchedProviders")[number]?.selection?.providerProfileId)
        assertEquals(0, reservations.usersOf(agent) + reservations.usersOf("$agent#2"))
    }

    @Test fun theSessionListShowsAReplyInAnAdditionalProcess() = runBlocking {
        val agent = agent("claude-code")
        running(agent, "one")
        process("$agent#2", connected = true, prefix = "#2 ") { false }
        replies["$agent#2"] = "second"
        listed = mapOf("threads" to listOf("first", "second").map { mapOf("threadId" to it, "active" to false) })
        val result = manager.handleMethod("session/list", mapOf("agentId" to agent)) as Map<*, *>
        val states = (result["threads"] as List<*>).associate { (it as Map<*, *>)["threadId"] to it["active"] }
        assertEquals(mapOf<Any?, Any?>("first" to false, "second" to true), states)
    }

    @Test fun anAdditionalProcessIsStoppedWithItsAgentAndWhenIdle() = runBlocking {
        val agent = agent("claude-code")
        val key = "$agent#2"
        suspend fun start() {
            running(agent, "one")
            process(key, connected = true, prefix = "#2 ") { false }
            map<LaunchedProviders>("launchedProviders")[key] =
                LaunchedProviders(AgentModelSelection("two", "m2"), setOf("two"))
            calls.clear()
        }
        start()
        manager.invalidateSharedProviderRuntime("two")
        assertEquals(listOf("#2 disconnect"), calls)
        start()
        manager.invalidateMcpConfiguration()
        assertEquals(setOf("disconnect", "#2 disconnect"), calls.toSet())
        start()
        suspendCoroutineUninterceptedOrReturn<Any?> { continuation ->
            AgentRuntimeManager::class.java.declaredMethods.single { it.name == "disconnectProcesses" }
                .apply { isAccessible = true }.invoke(manager, agent, continuation)
        }
        assertEquals(setOf("disconnect", "#2 disconnect"), calls.toSet())

        suspend fun stop() = suspendCoroutineUninterceptedOrReturn<Any?> { continuation ->
            AgentRuntimeManager::class.java.declaredMethods.single { it.name == "stopAdditionalProcess" }
                .apply { isAccessible = true }.invoke(manager, key, continuation)
        }
        start()
        replies[key] = "busy"
        assertEquals(false, stop())
        assertEquals(emptyList<String>(), calls)
        replies.clear()
        assertEquals(true, stop())
        assertEquals(listOf("#2 disconnect"), calls)
        assertEquals(setOf(agent), map<LocalAcpRuntime>("localAcpRuntimes").keys.toSet())
    }

    @Test fun anIdleProcessStopsOnlyAfterTheWholePause() = runBlocking {
        var polls = 0
        var stops = 0
        stopAfterIdle(
            isBusy = { ++polls == 2 },
            uses = { if (polls >= 4) 1 else 0 },
            stop = { ++stops == 1 },
            idleMs = 3, pollMs = 1,
        )
        // Busy at poll 2 and a short use noticed at poll 4 both start the pause again.
        assertEquals(1, stops)
        assertTrue("$polls", polls >= 7)
    }

    @Test fun aContextLimitOfOneChatDoesNotReachAChatWithoutOne() = runBlocking {
        val agent = agent("claude-code")
        val (limited, plain) = List(2) { chat(agent) }
        DatabaseHelper.updateConversationPromptThreshold(limited, 32_000)
        UserContextLimits.remember(context, "m1", 32_000)
        running(agent, "one")
        (field("contextLimits") as AppliedContextLimits).launched(agent, 32_000)
        send(agent, limited)
        assertEquals(listOf("session/prompt m1"), calls)
        calls.clear()
        send(agent, plain)
        assertEquals(listOf("disconnect", "connect one", "session/prompt m1"), calls)
        assertEquals(0, map<Int>("requestedContextLimits")[agent])
    }

    @Test fun anEventOfAnAdditionalProcessReachesFlutterWithoutItsProcessKey() = runBlocking {
        val agent = agent("claude-code")
        val key = "$agent#2"
        val events = java.util.concurrent.CopyOnWriteArrayList<Map<String, Any?>>()
        manager.setEventListener { events += it }
        suspend fun receive() {
            suspendCoroutineUninterceptedOrReturn<Any?> { continuation ->
                AgentRuntimeManager::class.java.declaredMethods.single { it.name == "handleServerMessage" }
                    .apply { isAccessible = true }
                    .invoke(manager, mapOf(
                        "jsonrpc" to "2.0", "method" to "_agent/notice", "params" to mapOf("text" to "hello"),
                        "_sourceAgentId" to agent, "_sourceProcessKey" to key,
                    ), continuation)
            }
            org.robolectric.shadows.ShadowLooper.idleMainLooper()
        }
        // Only the process that sent the event counts, not another one of the Agent.
        running(agent, "one")
        receive()
        assertEquals(0, events.size)

        map<LocalAcpRuntime>("localAcpRuntimes")[key] = map<LocalAcpRuntime>("localAcpRuntimes").getValue(agent)
        receive()
        assertTrue(events.isNotEmpty())
        assertTrue(events.none { event -> "_source" in event.toString() || key in event.toString() })
    }

    @Test fun aModelNamedAtSessionStartStaysTheModelOfThatChat() = runBlocking {
        val agent = agent("claude-code")
        val web = chat(agent)
        AgentSessionBindingRepository(context).ensureBinding("web", agent, web)
        running(agent, "one", "two")
        send(agent, web, "session/new", "model" to "m7")
        send(agent, web)
        assertEquals(listOf("session/new m7", "session/set_config_option m7", "session/prompt m7"), calls)
    }
}
