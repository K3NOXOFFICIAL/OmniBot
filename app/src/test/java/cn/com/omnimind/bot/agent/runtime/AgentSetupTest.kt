package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.baselib.llm.ProviderModelOption
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class AgentSetupTest {
    @get:Rule
    val directory = TemporaryFolder()

    private val homeKeys = mapOf(
        "claude-code-acp" to "CLAUDE_CONFIG_DIR",
        "codex-acp" to "CODEX_HOME",
        "kimi-code-acp" to "KIMI_CODE_HOME",
        "pi-acp" to "PI_CODING_AGENT_DIR",
        "opencode-acp" to "XDG_DATA_HOME",
    )

    private fun input(profile: AcpAgentProfile) = AgentProviderMappingInput(
        agentId = profile.id,
        provider = AgentProviderCredentials("https://example.test/v1", "key", wireApi = "responses"),
        model = "m",
        harnessAdapter = AcpHarnessAdapters.forProfile(profile),
        home = profile.setupHome,
    )

    @Test
    fun `every duplicable harness shares its runtime and keeps config below its own home`() {
        val store = AcpAgentProfileStore(acpProfileStoreTestContext(directory.root))
        homeKeys.forEach { (id, key) ->
            val official = store.requireProfile(id)
            val setup = store.duplicate(id)
            assertEquals(id, setup.baseHarnessId)
            assertEquals(official.command, setup.command)
            assertEquals(official.officialRuntime, setup.officialRuntime)
            assertNull(official.setupHome)

            val home = requireNotNull(setup.setupHome)
            val mapping = AgentConfigAdapterRegistry.map(input(setup))
            val environment = mergeAcpLaunchEnvironment(
                setup.copy(environment = mapOf(key to "/root/other")), mapping.environment,
            )
            assertTrue("$id: $environment", environment.getValue(key).startsWith(home))
            AgentConfigAdapterRegistry.launchConfigWrites(
                input(setup), mapping, listOf(ProviderModelOption(id = "m")), "",
            ).forEach { assertTrue("$id: ${it.path}", it.path.startsWith("$home/")) }

            val defaults = AgentConfigAdapterRegistry.map(input(official))
            assertFalse(defaults.environment.values.any { "agent-setups" in it })
        }
    }

    @Test
    fun `setups rename and delete without losing their base or copying credentials`() {
        val store = AcpAgentProfileStore(acpProfileStoreTestContext(directory.root))
        store.save(store.requireProfile("claude-code-acp").copy(environment = mapOf("TOKEN" to "secret")))
        val first = store.duplicate("claude-code-acp")
        val second = store.duplicate(first.id)
        assertEquals("claude-code-acp", second.baseHarnessId)
        assertTrue(first.environment.isEmpty())
        assertTrue(first.name != second.name && first.setupHome != second.setupHome)

        val renamed = store.save(AcpAgentProfile(id = first.id, name = "Work", command = "ignored"))
        assertEquals("Work", renamed.name)
        assertEquals("claude-agent-acp", renamed.command)
        assertEquals("claude-code-acp", renamed.baseHarnessId)
        assertEquals(first.setupHome, renamed.setupHome)

        store.delete(first.id)
        assertEquals(listOf(second.id), store.list().filter { it.baseHarnessId != null }.map { it.id })
        assertThrows(IllegalArgumentException::class.java) { store.duplicate("xiaowan-acp") }
        assertThrows(IllegalArgumentException::class.java) { store.duplicate("antigravity-acp") }
    }

    @Test
    fun `own login keeps the shared provider out of a claude setup`() {
        val store = AcpAgentProfileStore(acpProfileStoreTestContext(directory.root))
        val setup = store.duplicate("claude-code-acp")
        assertTrue(AcpAgentProfileStore.usesSharedProvider(setup))
        val own = store.setOwnLogin(setup.id, true)
        assertFalse(AcpAgentProfileStore.usesSharedProvider(own))
        assertEquals(true, own.toPayload()["ownLogin"])

        val input = input(own).copy(provider = null)
        val mapping = AgentConfigAdapterRegistry.map(input)
        val stale = own.copy(environment = mapOf("ANTHROPIC_API_KEY" to "old", "LANG" to "C"))
        assertEquals(
            mapOf("CLAUDE_CONFIG_DIR" to own.setupHome, "LANG" to "C"),
            mergeAcpLaunchEnvironment(stale, mapping.environment),
        )
        assertTrue(AgentConfigAdapterRegistry.launchConfigWrites(
            input, mapping, listOf(ProviderModelOption(id = "m")), "",
        ).isEmpty())
        val cleaned = requireNotNull(ClaudeCodeConfigAdapter.withoutModelCatalog(
            input, """{"availableModels":["m"],"theme":"dark"}""",
        ))
        assertEquals("""{"theme":"dark"}""", cleaned.content)
        assertEquals("${own.setupHome}/settings.json", cleaned.path)
        assertNull(ClaudeCodeConfigAdapter.withoutModelCatalog(input, cleaned.content))
    }

    @Test
    fun `own login survives edits and stays with its setup`() {
        val store = AcpAgentProfileStore(acpProfileStoreTestContext(directory.root))
        val setup = store.duplicate("claude-code-acp")
        store.setOwnLogin(setup.id, true)
        assertTrue(store.save(AcpAgentProfile(id = setup.id, name = "Work", command = "x")).ownLogin)
        assertFalse(store.requireProfile("claude-code-acp").ownLogin)
        assertFalse(store.duplicate(setup.id).ownLogin)

        val official = store.setOwnLogin("claude-code-acp", true)
        assertTrue(official.ownLogin)
        assertTrue(store.save(official.copy(ownLogin = false)).ownLogin)
        assertFalse(store.setOwnLogin("claude-code-acp", false).ownLogin)
        assertThrows(IllegalArgumentException::class.java) { store.setOwnLogin("codex-acp", true) }
    }

    @Test
    fun `claude login script runs the official cli in the setup home`() {
        val store = AcpAgentProfileStore(acpProfileStoreTestContext(directory.root))
        val setup = store.duplicate("claude-code-acp")
        val script = claudeLoginScript(setup)
        assertTrue(script, "export CLAUDE_CONFIG_DIR='${setup.setupHome}'\n" in script)
        assertTrue(script, script.endsWith("exec claude auth login\n"))
        assertFalse("CLAUDE_CONFIG_DIR" in claudeLoginScript(store.requireProfile("claude-code-acp")))
        assertThrows(IllegalArgumentException::class.java) {
            claudeLoginScript(store.requireProfile("codex-acp"))
        }
    }

    @Test
    fun `shared installation is removed only after its last duplicate`() = runBlocking {
        val store = AcpAgentProfileStore(acpProfileStoreTestContext(directory.root))
        val setup = store.duplicate("codex-acp")
        val removed = mutableListOf<String>()
        val uninstaller = ManagedAgentUninstaller(
            ManagedAcpPreparationGate(), store::list, { "ubuntu" }, {},
            { profile, _, _ ->
                removed += profile.id
                ManagedAgentUninstallReport(true, false, false, emptyList(), null)
            },
            { _, _, _ -> },
        )
        val failure = runCatching { uninstaller.uninstall("codex-acp", "ubuntu") }.exceptionOrNull()
        assertEquals("agent_uninstall_in_use", (failure as ManagedAgentUninstallException).failureKind)
        assertTrue(removed.isEmpty())
        store.delete(setup.id)
        assertTrue(uninstaller.uninstall("codex-acp", "ubuntu").ok)
        assertEquals(listOf("codex-acp"), removed)
    }
}
