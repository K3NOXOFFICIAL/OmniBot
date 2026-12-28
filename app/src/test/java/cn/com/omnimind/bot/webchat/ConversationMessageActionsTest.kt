package cn.com.omnimind.bot.webchat

import android.app.Application
import android.content.Context
import android.content.ContextWrapper
import android.content.res.AssetManager
import cn.com.omnimind.baselib.database.AgentConversationEntry
import cn.com.omnimind.baselib.database.Conversation
import cn.com.omnimind.baselib.database.DatabaseHelper
import cn.com.omnimind.bot.agent.AgentConversationHistoryRepository
import cn.com.omnimind.bot.agent.runtime.AcpAgentProfileStore
import cn.com.omnimind.bot.agent.runtime.AgentRuntimeManager
import cn.com.omnimind.bot.agent.runtime.AgentSessionBindingRepository
import cn.com.omnimind.bot.agent.runtime.AgentSessionSettings
import cn.com.omnimind.bot.agent.runtime.LocalAcpRuntime
import cn.com.omnimind.bot.agent.runtime.UserContextLimits
import cn.com.omnimind.bot.task.watchdog.TaskWatchdogRuntime
import java.io.File
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.ArgumentMatchers.anyString
import org.mockito.Mockito
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/** Deleting messages with the memory of the Agent, and branching a conversation. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class ConversationMessageActionsTest {
    private lateinit var context: Context
    private lateinit var manager: AgentRuntimeManager
    private lateinit var domain: ConversationDomainService
    private lateinit var profiles: AcpAgentProfileStore
    private lateinit var history: AgentConversationHistoryRepository
    private val instance = AgentRuntimeManager::class.java.getDeclaredField("INSTANCE").apply { isAccessible = true }
    private val forgotten = mutableListOf<String>()
    private var activeSession: String? = null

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
        instance.set(null, null)
        manager = AgentRuntimeManager.getInstance(context)
        domain = ConversationDomainService(context)
        profiles = AcpAgentProfileStore(context)
        history = AgentConversationHistoryRepository(context)
    }

    @After fun tearDown() = instance.set(null, null)

    /** A process of the Agent that has [session] open. */
    private fun process(key: String, session: String) {
        val runtime = Mockito.mock(LocalAcpRuntime::class.java) { call ->
            when (call.method.name) {
                "activeTurnIdForSession" -> "turn".takeIf { activeSession == call.getArgument<String>(0) }
                "ownsSession" -> call.getArgument<String>(0) == session
                "forgetSession" -> { forgotten += "$key ${call.getArgument<String>(0)}"; Unit }
                else -> Mockito.RETURNS_DEFAULTS.answer(call)
            }
        }
        @Suppress("UNCHECKED_CAST")
        val runtimes = AgentRuntimeManager::class.java.getDeclaredField("localAcpRuntimes")
            .apply { isAccessible = true }.get(manager) as MutableMap<String, LocalAcpRuntime>
        runtimes[key] = runtime
    }

    private suspend fun chat(title: String = "Plan", agentId: String = AGENT): Long {
        val id = (domain.createConversation(
            title, "agent", parentConversationId = 900, scheduledTaskId = "task", agentId = agentId,
        ).getValue("id") as Number).toLong()
        listOf("user-1" to "user_message", "reply-1" to "assistant_message", "user-2" to "user_message",
            "reply-2" to "assistant_message").forEachIndexed { index, (entryId, type) ->
            DatabaseHelper.upsertAgentConversationEntry(AgentConversationEntry(
                conversationId = id, conversationMode = "agent", entryId = entryId, entryType = type,
                status = "success", summary = entryId, createdAt = 100L + index, updatedAt = 100L + index,
                payloadJson = """{"id":"$entryId","type":1,"user":${if (type == "user_message") 1 else 2},"content":{"text":"$entryId"}}""",
            ))
        }
        return id
    }

    private suspend fun rows(id: Long) =
        AgentConversationHistoryRepository.entriesForFork(DatabaseHelper.getAgentConversationEntriesAsc(id, "agent"))

    private suspend fun ids(id: Long) = rows(id).map { it.entryId }

    private suspend fun bind(id: Long, session: String, cwd: String = "/workspace/app") {
        AgentSessionBindingRepository(context).ensureBinding(session, AGENT, id, cwd = cwd)
        profiles.bindSession(session, AGENT)
        profiles.saveSessionConfiguration(session, mapOf("acp.config:model" to "\"m1\""))
    }

    private suspend fun forget(id: Long, vararg removed: String) = domain.replaceConversationMessages(
        id, "agent", emptyList(), allowHistoryRemoval = true, removedMessageIds = removed.toList(), forgetAgentContext = true,
    )

    @Test fun deletedMessagesTakeTheSessionThatKnowsThemWithThem() = runBlocking {
        val id = chat()
        bind(id, "session-a")
        process(AGENT, "session-a")
        process("$AGENT#2", "session-a")
        val watchdog = TaskWatchdogRuntime.get(context)
        watchdog.watch(mapOf("conversationId" to id, "text" to "user-1", "agentId" to AGENT)) {
            mapOf("status" to "error", "error" to "Connection reset")
        }
        assertTrue(id in watchdog.conversationIds())

        forget(id, "user-1", "reply-1")

        assertEquals(listOf("user-2", "reply-2"), ids(id))
        assertNull(DatabaseHelper.getAgentSessionBindingByConversationId(id))
        assertEquals(setOf("$AGENT session-a", "$AGENT#2 session-a"), forgotten.toSet())
        assertFalse("the deleted prompt would come back", id in watchdog.conversationIds())
        // A new process reads the same from disk.
        val payload = requireNotNull(ConversationDomainService(context).getConversationPayload(id))
        assertEquals("/workspace/app", payload["agentCwd"])
        assertEquals(AGENT, payload["agentId"])
        assertEquals("/workspace/app", domain.listConversationPayloads().first { it["id"] == id }["agentCwd"])
        assertEquals(AgentSessionSettings("/workspace/app", mapOf("acp.config:model" to "\"m1\"")),
            AcpAgentProfileStore(context).nextSessionSettings(id))

        // A restore that began before, or a client with the old id, cannot bring the session back.
        val bindings = AgentSessionBindingRepository(context)
        assertTrue(runCatching { bindings.ensureBinding("session-a", AGENT, id) }.isFailure)
        assertEquals(id, bindings.ensureBinding("session-b", AGENT, id, cwd = "/workspace/app"))
    }

    @Test fun forgettingWorksWithoutAnyProcessAndWithoutASession() = runBlocking {
        val id = chat()
        bind(id, "session-a")
        forget(id, "reply-2")
        assertEquals(listOf("user-1", "reply-1", "user-2"), ids(id))
        forget(id, "user-2")
        assertEquals(listOf("user-1", "reply-1"), ids(id))
        assertEquals("/workspace/app", domain.getConversationPayload(id)?.get("agentCwd"))
    }

    @Test fun aRunningTurnRefusesBothBeforeAnythingChanges() = runBlocking {
        val id = chat()
        bind(id, "session-a")
        process(AGENT, "session-a")
        activeSession = "session-a"
        val before = DatabaseHelper.getConversationCount()
        assertTrue(runCatching { forget(id, "reply-1") }.exceptionOrNull() is IllegalStateException)
        assertTrue(runCatching { domain.branchConversation(id, "agent", "reply-1") }.exceptionOrNull() is IllegalStateException)
        assertEquals(4, ids(id).size)
        assertEquals("session-a", DatabaseHelper.getAgentSessionBindingByConversationId(id)?.threadId)
        assertEquals(before, DatabaseHelper.getConversationCount())
        assertEquals(emptyList<String>(), forgotten)
    }

    @Test fun anAgentThatKeepsItsHistoryOnAServerRefusesBoth() = runBlocking {
        val id = chat(agentId = "codex-remote")
        val before = DatabaseHelper.getConversationCount()
        assertTrue(runCatching { forget(id, "reply-1") }.exceptionOrNull() is IllegalStateException)
        assertTrue(runCatching { domain.branchConversation(id, "agent", "reply-1") }.exceptionOrNull() is IllegalStateException)
        assertEquals(4, ids(id).size)
        assertEquals(before, DatabaseHelper.getConversationCount())
    }

    @Test fun messagesAndSessionStayTogetherWhenTheChangeFails() = runBlocking {
        val id = chat()
        bind(id, "session-a")
        val failure = runCatching {
            history.replaceThreadMessagesFromUiSnapshot(id, "agent", emptyList(), true, listOf("reply-1")) {
                DatabaseHelper.deleteAgentSessionBindingByConversationId(id)
                error("disk full")
            }
        }
        assertTrue(failure.isFailure)
        assertEquals(4, ids(id).size)
        assertNotNull(DatabaseHelper.getAgentSessionBindingByConversationId(id))
    }

    @Test fun aNormalReplaceKeepsTheSession() = runBlocking {
        val id = chat()
        bind(id, "session-a")
        domain.replaceConversationMessages(id, "agent", emptyList(), true, listOf("reply-2"))
        assertEquals("session-a", DatabaseHelper.getAgentSessionBindingByConversationId(id)?.threadId)
        assertNull(profiles.nextSessionSettings(id))
    }

    @Test fun aBranchContinuesFromTheChosenReplyAndLeavesTheOriginal() = runBlocking {
        val id = chat()
        bind(id, "session-a")
        DatabaseHelper.updateConversationPromptThreshold(id, 128_000)
        UserContextLimits.chosen(context, id, 128_000)
        val cutoff = rows(id)[1].id
        DatabaseHelper.commitConversationContextCheckpoint(id, "Summary", cutoff, 0, 1)
        val source = DatabaseHelper.getConversationById(id)

        val payload = domain.branchConversation(id, "agent", "user-2")

        val branchId = (payload["id"] as Number).toLong()
        val branch = requireNotNull(DatabaseHelper.getConversationById(branchId))
        assertEquals(listOf("user-1", "reply-1", "user-2"), ids(branchId))
        assertTrue(branch.title.startsWith("Plan") && branch.title != "Plan")
        assertEquals(branch.title, payload["title"])
        assertEquals(AGENT, payload["agentId"])
        assertEquals("/workspace/app", payload["agentCwd"])
        assertEquals("agent", branch.mode)
        assertEquals(3, branch.messageCount)
        assertNull(branch.parentConversationId)
        assertNull(branch.scheduledTaskId)
        assertEquals(128_000, branch.promptTokenThreshold)
        assertTrue(UserContextLimits.isChosen(context, branchId, 128_000))
        assertEquals("Summary", branch.contextSummary)
        assertEquals(rows(branchId)[1].id, branch.contextSummaryCutoffEntryDbId)
        assertTrue("a new conversation is on top of the list", branch.updatedAt > requireNotNull(source).updatedAt)
        assertNull(DatabaseHelper.getAgentSessionBindingByConversationId(branchId))
        // Automatic titles come from the Agent or from the title model.
        assertFalse(DatabaseHelper.setConversationTitle(branchId, "Other", "agent"))
        assertFalse(DatabaseHelper.claimConversationTitleGeneration(branchId))

        assertEquals(source, DatabaseHelper.getConversationById(id))
        assertEquals(4, ids(id).size)
        assertEquals("session-a", DatabaseHelper.getAgentSessionBindingByConversationId(id)?.threadId)

        val early = domain.branchConversation(id, "agent", "user-1")
        assertNull("the summary knows a later reply", early["contextSummary"])
        assertNull(early["contextSummaryCutoffEntryDbId"])
    }

    @Test fun aBranchThatFailsLeavesNoConversation() = runBlocking {
        val id = chat()
        val before = DatabaseHelper.getConversationCount()
        assertTrue(runCatching { domain.branchConversation(id, "agent", "unknown") }.exceptionOrNull() is IllegalArgumentException)
        assertTrue(runCatching {
            history.branchConversation(id, "reply-1", Conversation(title = "Half", mode = "agent")) { error("disk full") }
        }.isFailure)
        assertEquals(before, DatabaseHelper.getConversationCount())
    }

    private companion object {
        const val AGENT = "opencode-acp"
    }
}
