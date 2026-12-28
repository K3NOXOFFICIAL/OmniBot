package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.baselib.llm.ModelProviderProfile
import cn.com.omnimind.baselib.llm.OmniOfficialProvider
import cn.com.omnimind.baselib.llm.ProviderModelOption
import com.google.gson.JsonParser
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.mockito.Mockito.CALLS_REAL_METHODS
import org.mockito.Mockito.mock
import org.mockito.Mockito.`when`
import kotlinx.coroutines.runBlocking

class AgentRuntimeManagerConfigTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `remote agents refuse a prompt that needs approval on the phone`() = runBlocking {
        // The constructor opens the database and the terminal; routing needs only the profiles.
        val manager = mock(AgentRuntimeManager::class.java, CALLS_REAL_METHODS)
        AgentRuntimeManager::class.java.getDeclaredField("acpAgentProfileStore")
            .apply { isAccessible = true }
            .set(manager, AcpAgentProfileStore(acpProfileStoreTestContext(folder.root)))

        listOf(REMOTE_CODEX_AGENT_ID, NA_AGENT_ID).forEach { agentId ->
            val error = runCatching {
                manager.handleMethod("session/prompt", mapOf(
                    "agentId" to agentId, "conversationMode" to "agent", "text" to "hi",
                    REQUIRE_APPROVAL_ARG to true,
                ))
            }.exceptionOrNull()
            assertTrue("$agentId: $error", error?.message.orEmpty().contains("needs approval on the phone"))
        }
        requireEnforceableApproval(REMOTE_CODEX_AGENT_ID, emptyMap()) { error(it) }
    }

    @Test
    fun `stopping a conversation names its session, without which nothing is cancelled`() = runBlocking {
        val sent = mutableListOf<Any?>()
        val manager = mock(AgentRuntimeManager::class.java) { call ->
            if (call.method.name == "handleMethod") sent.addAll(listOf(call.arguments[0], call.arguments[1])).let { null }
            else call.callRealMethod()
        }
        fun set(name: String, value: Any) = AgentRuntimeManager::class.java.getDeclaredField(name)
            .apply { isAccessible = true }.set(manager, value)
        val bindings = mock(AgentSessionBindingRepository::class.java)
        `when`(bindings.getBindingByConversationId(42))
            .thenReturn(cn.com.omnimind.baselib.database.AgentSessionBinding(42, "session-42", "/workspace", 1, 1))
        set("bindingRepository", bindings)
        set("sessionConversationIds", java.util.concurrent.ConcurrentHashMap<String, Long>())
        manager.stopConversation(42)
        assertEquals(listOf("session/cancel", mapOf("conversationId" to 42L, "sessionId" to "session-42")), sent)
    }

    @Test
    fun `only unmodified official Agents that ask can run with approval`() {
        val store = AcpAgentProfileStore(acpProfileStoreTestContext(folder.root))
        fun refusal(id: String) = runCatching {
            requireEnforceableApproval(id, mapOf(REQUIRE_APPROVAL_ARG to true), store::requireProfile)
        }.exceptionOrNull()?.message
        fun asking() = store.list().filter { refusal(it.id) == null }.map { it.id }

        val expected = listOf("xiaowan-acp", "claude-code-acp", "codex-acp")
        assertEquals(expected, asking())
        assertEquals(expected, store.list().filter { it.toPayload()["asksForApproval"] == true }.map { it.id })

        val custom = store.save(AcpAgentProfile(id = "", name = "Mine", command = "codex-acp"))
        val setup = store.duplicate("codex-acp")
        listOf("opencode-acp", custom.id, setup.id).forEach {
            assertTrue(it, refusal(it).orEmpty().contains("not known to ask"))
        }
        store.save(store.requireProfile("codex-acp").copy(command = "my-codex"))
        store.save(store.requireProfile("claude-code-acp").copy(environment = mapOf("A" to "b")))
        assertEquals(listOf("xiaowan-acp"), asking())
    }

    @Test
    fun `only commands from the currently bound owned session admit without a turn`() {
        fun admits(session: String? = "current", bound: String? = "current",
                   update: String = "available_commands_update", owns: Boolean = true,
                   turn: String? = null, method: String = "session/update") =
            admitsBoundAcpCommands(method, update, session, bound, turn, owns)
        assertEquals(true, admits())
        assertEquals(false, admits(session = "old"))
        assertEquals(false, admits(bound = null))
        assertEquals(false, admits(session = null, bound = null))
        assertEquals(false, admits(owns = false))
        assertEquals(false, admits(turn = "arbitrary-turn"))
        assertEquals(false, admits(update = "agent_message_chunk"))
        assertEquals(false, admits(method = "other"))
    }

    @Test
    fun `official provider binding resolves when it is absent from persisted profiles`() {
        val officialProfile = ModelProviderProfile(
            id = OmniOfficialProvider.PROFILE_ID,
            name = OmniOfficialProvider.PROFILE_NAME,
            baseUrl = "https://gateway.example",
        )

        assertEquals(
            officialProfile,
            resolveAgentProviderProfile(
                boundProviderProfileId = OmniOfficialProvider.PROFILE_ID,
                configuredProfile = null,
                officialProfile = officialProfile,
            ),
        )
    }

    @Test
    fun `Dispatch Provider falls back to the editing profile without a scene binding`() {
        val editingProfile = ModelProviderProfile(
            id = "editing-provider",
            name = "Editing Provider",
            baseUrl = "https://gateway.example/v1",
        )

        assertEquals(
            editingProfile,
            resolveDispatchAgentProviderProfile(
                boundProviderProfileId = null,
                configuredProfile = null,
                editingProfile = editingProfile,
                officialProfile = null,
            ),
        )
    }

    @Test
    fun `Dispatch binding fallback can create an ephemeral model selection`() {
        val editingProfile = ModelProviderProfile(
            id = "editing-provider",
            name = "Editing Provider",
            baseUrl = "https://gateway.example/v1",
        )

        assertEquals(
            "dispatch-model",
            resolveSharedAgentProviderBinding(
                currentBinding = null,
                editingProfile = editingProfile,
                availableModels = listOf(ProviderModelOption(id = "dispatch-model")),
            )?.modelId,
        )
    }

    @Test
    fun `official provider uses the account bearer token as harness credential`() {
        val officialProfile = ModelProviderProfile(
            id = OmniOfficialProvider.PROFILE_ID,
            name = OmniOfficialProvider.PROFILE_NAME,
            baseUrl = "https://gateway.example",
        )

        assertEquals(
            "account-token",
            resolveAgentProviderApiKey(officialProfile, " account-token "),
        )
    }

    @Test
    fun `custom provider keeps its configured api key`() {
        val customProfile = ModelProviderProfile(
            id = "custom-provider",
            name = "Custom",
            baseUrl = "https://provider.example",
            apiKey = "configured-key",
        )

        assertEquals(
            "configured-key",
            resolveAgentProviderApiKey(customProfile, "account-token"),
        )
    }

    @Test
    fun `persisted model remains usable when provider catalog is offline`() {
        assertEquals(
            "glm-5.1",
            resolveAcpLaunchModelWithBindingFallback(
                providerModelIds = emptyList(),
                boundModel = "glm-5.1",
            )
        )
    }

    @Test
    fun `OpenCode provider sync preserves user MCP configuration`() {
        val config = buildOpenCodeConfigJson(
            model = "omnibot/gpt-5",
            baseUrl = "https://provider.example/v1",
            existingConfigJson = """
                {
                  "mcp": {
                    "filesystem": {
                      "type": "local",
                      "command": ["filesystem-server"]
                    }
                  },
                  "agent": { "custom": { "description": "keep me" } }
                }
            """.trimIndent(),
        )

        val root = JsonParser.parseString(config).asJsonObject
        assertNotNull(root.getAsJsonObject("mcp").getAsJsonObject("filesystem"))
        assertEquals(
            "keep me",
            root.getAsJsonObject("agent").getAsJsonObject("custom")
                .get("description").asString,
        )
        assertEquals("omnibot/gpt-5", root.get("model").asString)
        assertEquals(
            "https://provider.example/v1",
            root.getAsJsonObject("providers").getAsJsonObject("omnibot")
                .getAsJsonObject("settings").get("baseURL").asString,
        )
    }

    @Test
    fun `stale explicit ACP session is not reused after conversation switch`() {
        assertEquals(
            false,
            explicitThreadMatchesConversation(
                explicitThreadId = "old-session",
                requestedConversationId = 41L,
                boundConversationId = 40L,
            )
        )
    }

    @Test
    fun `current conversation keeps its ACP session and session-only calls stay compatible`() {
        assertEquals(
            true,
            explicitThreadMatchesConversation(
                explicitThreadId = "current-session",
                requestedConversationId = 41L,
                boundConversationId = 41L,
            )
        )
        assertEquals(
            true,
            explicitThreadMatchesConversation(
                explicitThreadId = "session-only",
                requestedConversationId = null,
                boundConversationId = null,
            )
        )
    }
}
