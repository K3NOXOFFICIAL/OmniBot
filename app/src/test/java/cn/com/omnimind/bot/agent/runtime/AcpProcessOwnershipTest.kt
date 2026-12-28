package cn.com.omnimind.bot.agent.runtime

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class AcpProcessOwnershipTest {
    @get:Rule
    val proc = TemporaryFolder()

    private fun process(pid: Int, parent: Int, command: String, agentId: String?) {
        val entry = File(proc.root, pid.toString()).apply { mkdirs() }
        File(entry, "stat").writeText("$pid (node) S $parent 0 0")
        File(entry, "cmdline").writeText(command.replace(' ', '\u0000'))
        File(entry, "environ").writeText(
            listOfNotNull("PATH=/bin", agentId?.let { "$ACP_PROCESS_OWNER_ENV=$it" }, "HOME=/root")
                .joinToString("\u0000", postfix = "\u0000"),
        )
    }

    @Test
    fun `stopping one setup leaves another setup with the same command running`() {
        val official = AcpAgentProfile(id = "claude-code-acp", name = "Claude", command = "claude-agent-acp")
        val setup = official.copy(id = "setup-1", baseHarnessId = official.id)
        process(10, 1, "node claude-agent-acp", official.id)
        process(11, 10, "claude", official.id)
        // Orphaned Node child of the setup: the wrapper is already gone.
        process(20, 1, "node claude-agent-acp", setup.id)
        process(21, 20, "claude", setup.id)
        process(30, 1, "vi claude-agent-acp", null)
        process(40, 1, "node claude-agent-acp", "setup-12")

        assertEquals(setOf(10, 11), collectAcpProcessIds(official, proc.root).toSet())
        assertEquals(setOf(20, 21), collectAcpProcessIds(setup, proc.root).toSet())
    }

    @Test
    fun `stopping one process of an Agent leaves its other process running`() {
        val agent = AcpAgentProfile(id = "codex-acp", name = "Codex", command = "codex-acp")
        process(10, 1, "node codex-acp", "codex-acp")
        process(20, 1, "node codex-acp", "codex-acp#2")
        process(21, 20, "codex", "codex-acp#2")

        assertEquals(setOf(10), collectAcpProcessIds(agent, proc.root).toSet())
        assertEquals(setOf(20, 21), collectAcpProcessIds(agent, proc.root, "codex-acp#2").toSet())
    }
}
