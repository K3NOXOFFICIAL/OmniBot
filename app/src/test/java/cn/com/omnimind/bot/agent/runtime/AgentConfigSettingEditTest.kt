package cn.com.omnimind.bot.agent.runtime

import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class AgentConfigSettingEditTest {
    private val original = """
        {
          "zeta": 1.50,
          "env": {
            "TOKEN": "a<b>&"
          },
          "nothing": null,
          "permissions": {
            "allow": [
              "Bash(ls)"
            ],
            "defaultMode": "plan"
          },
          "alpha": 12345678901234567890
        }
    """.trimIndent() + "\n"

    private fun edit(content: String, value: Any?, vararg path: String) =
        withJsonSetting(content, AgentConfigSettingEdit(path.toList(), value), "settings.json")

    @Test
    fun `one change keeps every other byte`() {
        assertEquals(
            original.replace("\"plan\"", "\"default\""),
            edit(original, "default", "permissions", "defaultMode"),
        )
    }

    @Test
    fun `a new key is appended and its reset restores the file`() {
        val changed = edit(original, true, "fastMode")
        assertEquals(original.replace("567890\n", "567890,\n  \"fastMode\": true\n"), changed)
        assertEquals(original, edit(changed, null, "fastMode"))
    }

    @Test
    fun `resetting an unset key leaves the file as it is`() {
        val compact = """{"b":1,"a":2}"""
        assertEquals(compact, edit(compact, null, "sandbox", "enabled"))
        assertEquals(compact, edit(compact, null, "language"))
    }

    @Test
    fun `a file that is not strict JSON is rejected without quoting it`() {
        for (broken in listOf("{\"secret\": ", "// note\n{}", "{} secret", "[]", "{secret: 1}")) {
            val error = assertThrows(IllegalArgumentException::class.java) { edit(broken, true, "fastMode") }
            assertTrue(!error.message.orEmpty().contains("secret"))
        }
        assertThrows(IllegalArgumentException::class.java) {
            edit("""{"sandbox": "on"}""", true, "sandbox", "enabled")
        }
    }

    @Test
    fun `a duplicated setup edits its own file as it is at that moment`() = runBlocking {
        val access = object : AgentConfigFileAccess {
            override suspend fun read(path: String, executorKey: String) =
                if (path == "/root/copy/settings.json") original else error("read $path")
            override suspend fun write(path: String, content: String, executorKey: String) = error("not written here")
        }
        val write = ClaudeCodeConfigAdapter.settingConfigWrites(
            AgentProviderMappingInput(agentId = "copy", provider = null, model = null, home = "/root/copy"),
            AgentConfigSettingEdit(listOf("zeta"), 2),
            access,
        ).single()
        assertEquals("/root/copy/settings.json", write.path)
        assertEquals(original.replace("1.50", "2"), write.content)
    }

    @Test
    fun `only a request with a setting path edits one key`() {
        assertEquals(null, AgentConfigSettingEdit.fromArgs(mapOf("content" to "{}")))
        assertEquals(
            AgentConfigSettingEdit(listOf("a", "b"), null),
            AgentConfigSettingEdit.fromArgs(mapOf("settingPath" to listOf("a", "b"), "settingValue" to null)),
        )
        assertThrows(IllegalArgumentException::class.java) {
            AgentConfigSettingEdit.fromArgs(mapOf("settingPath" to emptyList<String>()))
        }
    }
}
