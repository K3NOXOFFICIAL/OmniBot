package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.baselib.llm.ProviderModelOption
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class AdditionalAgentProcessHomeTest {
    @get:Rule
    val directory = TemporaryFolder()

    private val store by lazy { AcpAgentProfileStore(acpProfileStoreTestContext(directory.root)) }

    /** Agent id to the session directory below its primary home, as the process resolves it. */
    private val sessions = mapOf<String, (Map<String, String>) -> String>(
        "codex-acp" to { it.getValue("CODEX_HOME") + "/sessions" },
        "claude-code-acp" to { it.getValue("CLAUDE_CONFIG_DIR") + "/projects" },
        "kimi-code-acp" to { it.getValue("KIMI_CODE_HOME") + "/sessions" },
        "opencode-acp" to { it.getValue("XDG_DATA_HOME") + "/opencode" },
        "pi-acp" to { it.getValue("PI_CODING_AGENT_DIR") + "/sessions" },
    )

    private fun input(profile: AcpAgentProfile, home: String?) = AgentProviderMappingInput(
        agentId = profile.id,
        provider = AgentProviderCredentials("https://example.test/v1", "key", wireApi = "responses"),
        model = "m",
        harnessAdapter = AcpHarnessAdapters.forProfile(profile),
        home = home,
    )

    private fun writes(input: AgentProviderMappingInput) = AgentConfigAdapterRegistry.launchConfigWrites(
        input, AgentConfigAdapterRegistry.map(input), listOf(ProviderModelOption(id = "m")), "",
    ).map { it.path }

    /** The terminal root is a temporary directory here. */
    private fun local(path: String) = File(directory.root, path.removePrefix("/"))

    private fun run(script: String) {
        val process = ProcessBuilder("sh", "-c", script.replace("\"/root/", "\"${directory.root}/root/"))
            .redirectErrorStream(true).start()
        val output = process.inputStream.bufferedReader().readText()
        assertEquals(output, 0, process.waitFor())
    }

    @Test
    fun `an additional process writes its own config and resolves the sessions of the primary`() {
        sessions.forEach { (id, sessionPath) ->
            listOf(store.requireProfile(id), store.duplicate(id)).forEach { profile ->
                val primaryInput = input(profile, profile.setupHome)
                val primaryWrites = writes(primaryInput)
                val primary = AgentConfigAdapterRegistry.map(primaryInput)
                primaryWrites.forEach { local(it).apply { parentFile.mkdirs() }.writeText("primary") }

                val additional = requireNotNull(additionalAgentProcessHome(profile, "${profile.id}-2"))
                val additionalInput = input(profile, additional.home)
                val mapping = AgentConfigAdapterRegistry.map(additionalInput)
                val additionalWrites = writes(additionalInput)
                assertTrue(id, additionalWrites.isNotEmpty())
                repeat(2) { run(additional.prepareScript(additionalWrites, mapping.launchConfigPath)) }
                additionalWrites.forEach { local(it).writeText("additional") }

                primaryWrites.forEach { assertEquals("$id: $it", "primary", local(it).readText()) }
                val defaults = mapOf(
                    "CLAUDE_CONFIG_DIR" to "/root/.claude", "XDG_DATA_HOME" to "/root/.local/share",
                )
                val primarySessions = local(sessionPath(defaults + primary.environment)).apply { mkdirs() }
                val additionalSessions = local(sessionPath(mapping.environment + additional.environment))
                File(additionalSessions, "new-chat").writeText("chat")
                assertEquals(id, "chat", File(primarySessions, "new-chat").readText())
            }
        }
    }

    @Test
    fun `user settings and later files reach the additional home without replacing newer data`() {
        val additional = requireNotNull(additionalAgentProcessHome(store.requireProfile("claude-code-acp"), "c-2"))
        val settings = "${additional.home}/settings.json"
        local("/root/.claude").mkdirs()
        local("/root/.claude/settings.json").writeText("user settings")
        local("/root/.claude.json").writeText("trusted projects")
        run(additional.prepareScript(listOf(settings), settings))
        assertEquals("user settings", local(settings).readText())
        assertEquals("trusted projects", local("${additional.home}/.claude.json").readText())

        local("/root/.claude/CLAUDE.md").writeText("later")
        local("${additional.home}/.claude.json").apply { delete() }.writeText("newer")
        run(additional.prepareScript(listOf(settings), settings))
        assertEquals("later", local("${additional.home}/CLAUDE.md").readText())
        assertEquals("newer", local("${additional.home}/.claude.json").readText())
        assertEquals("trusted projects", local("/root/.claude.json").readText())
    }

    @Test
    fun `a file that an earlier launch linked is written in the additional home only`() {
        val additional = requireNotNull(additionalAgentProcessHome(store.requireProfile("codex-acp"), "codex-acp-2"))
        val config = "${additional.home}/config.toml"
        val auth = "${additional.home}/auth.json"
        local("/root/.codex/thread-writer-locks").mkdirs()
        local("/root/.codex/auth.json").writeText("primary key")
        // A host-managed Provider does not write auth.json, a Provider with a key does.
        run(additional.prepareScript(listOf(config), config))
        assertEquals("primary key", local(auth).readText())
        run(additional.prepareScript(listOf(config, auth), config))
        local(auth).writeText("additional key")
        assertEquals("primary key", local("/root/.codex/auth.json").readText())
        assertFalse(local("${additional.home}/thread-writer-locks").exists())
    }

    @Test
    fun `a primary config path and an unsafe process id are refused`() {
        val codex = store.requireProfile("codex-acp")
        val additional = requireNotNull(additionalAgentProcessHome(codex, "codex-acp-2"))
        assertThrows(IllegalArgumentException::class.java) {
            additional.prepareScript(listOf(CODEX_CONFIG_TOML_PATH), null)
        }
        assertThrows(IllegalArgumentException::class.java) { additionalAgentProcessHome(codex, "../codex") }
    }

    @Test
    fun `agents that serve every chat in one process get no additional process`() {
        listOf("antigravity-acp", AcpAgentProfileStore.XIAOWAN_AGENT_ID).forEach {
            assertNull(it, additionalAgentProcessHome(store.requireProfile(it), "p-2"))
        }
    }
}
