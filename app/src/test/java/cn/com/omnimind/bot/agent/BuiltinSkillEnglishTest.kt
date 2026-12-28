package cn.com.omnimind.bot.agent

import com.google.gson.JsonParser
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.nio.file.Files

class BuiltinSkillEnglishTest {
    private val builtinRoot = File("src/main/assets/builtin_skills")
    private val han = Regex("\\p{IsHan}")

    @Test
    fun everyBuiltinSkillHasAnEnglishDescription() {
        val skills = JsonParser.parseString(File(builtinRoot, "manifest.json").readText())
            .asJsonObject.getAsJsonArray("skills")
        val missing = skills.map { it.asJsonObject }.filter { skill ->
            val english = skill.get("descriptionEn")?.asString.orEmpty()
            english.isBlank() || han.containsMatchIn(english)
        }.map { it.get("id").asString }

        assertEquals(emptyList<String>(), missing)
    }

    @Test
    fun builtinSkillDocumentsOnlyKeepChineseAsTriggerKeywords() {
        val chineseLines = builtinRoot.walk().filter { it.name == "SKILL.md" }.flatMap { file ->
            file.readLines()
                // Quoted phrases of a description are what SkillTriggerMatcher matches Chinese input with.
                .map { line ->
                    if (line.startsWith("description:") || line.startsWith("- asks ")) {
                        line.replace(Regex("\"[^\"]*\""), "")
                    } else {
                        line
                    }
                }
                .filter { han.containsMatchIn(it) }
                .map { "${file.parentFile?.name}: $it" }
        }.toList()

        assertEquals(emptyList<String>(), chineseLines)
    }

    @Test
    fun chineseInputStillMatchesTheAcpInstallSkill() {
        val description = File(builtinRoot, "install-acp-agent/SKILL.md").readLines()
            .first { it.startsWith("description:") }.removePrefix("description:").trim()
        val entry = SkillIndexEntry(
            id = "install-acp-agent",
            name = "install-acp-agent",
            description = description,
            rootPath = "/tmp/install-acp-agent",
            shellRootPath = "/tmp/install-acp-agent",
            skillFilePath = "/tmp/install-acp-agent/SKILL.md",
            shellSkillFilePath = "/tmp/install-acp-agent/SKILL.md",
            hasScripts = true,
            hasReferences = false,
            hasAssets = false,
            hasEvals = false
        )

        assertTrue(SkillTriggerMatcher.resolveMatches("帮我安装 Codex", listOf(entry)).isNotEmpty())
    }

    @Test
    fun promoteUsesTheLabelsOfTheEntry() {
        val skillRoot = Files.createTempDirectory("self-improving").toFile()
        try {
            val script = File(skillRoot, "scripts/omnibot_auto_log.sh")
            File(builtinRoot, "self-improving-agent/scripts/omnibot_auto_log.sh").copyTo(script)
            val errors = File(skillRoot, "data/ERRORS.md")
            errors.parentFile?.mkdirs()
            errors.writeText(
                "# Errors\n" +
                    "## [ERR-EN] tool\n**Status**: pending\n\n---\n" +
                    "## [ERR-ZH] tool\n**状态**: pending\n\n---\n" +
                    "## [ERR-DONE] tool\n**Status**: pending\n\n### Resolution\n- fixed\n\n---\n"
            )

            val output = listOf("ERR-EN", "ERR-ZH", "ERR-DONE").map { run(script, "promote", it) }

            val promoted = File(skillRoot, "data/public/ERRORS.md")
            val text = errors.readText().replace(Regex("\\d{4}-\\d\\d-\\d\\dT[\\d:]+Z"), "TS")
            assertEquals(
                "# Errors\n" +
                    "## [ERR-EN] tool\n**Status**: promoted\n\n**Promoted to**: ${promoted.canonicalPath}\n\n" +
                    "### Resolution\n- **Resolved at**: TS\n" +
                    "- **Note**: Promoted to the public learning area of the skill\n---\n" +
                    "## [ERR-ZH] tool\n**状态**: promoted\n\n**已提升到**: ${promoted.canonicalPath}\n\n" +
                    "### 解决记录\n- **解决时间**: TS\n- **说明**: 已提升到技能公共学习区\n---\n" +
                    "## [ERR-DONE] tool\n**Status**: promoted\n\n### Resolution\n- fixed\n\n" +
                    "**Promoted to**: ${promoted.canonicalPath}\n---\n",
                text
            )
            assertTrue(output[0], output[0].startsWith("Promoted: ERR-EN"))
            assertTrue(output[1], output[1].startsWith("已提升：ERR-ZH"))
        } finally {
            skillRoot.deleteRecursively()
        }
    }

    @Test
    fun newLogEntriesAndOutputAreEnglish() {
        val skillRoot = Files.createTempDirectory("self-improving").toFile()
        try {
            val script = File(skillRoot, "scripts/omnibot_auto_log.sh")
            File(builtinRoot, "self-improving-agent/scripts/omnibot_auto_log.sh").copyTo(script)

            val output = listOf("learning", "error", "feature").joinToString("") {
                run(script, it, "summary")
            } + run(script, "status")

            val written = File(skillRoot, "data").walk().filter { it.isFile }
                .joinToString("") { it.readText() }
            assertTrue(written, written.contains("**Status**: pending"))
            assertEquals(null, han.find(written)?.value)
            assertEquals(null, han.find(output)?.value)
        } finally {
            skillRoot.deleteRecursively()
        }
    }

    private fun run(script: File, vararg args: String): String {
        val process = ProcessBuilder(listOf("sh", script.canonicalPath) + args)
            .redirectErrorStream(true)
            .apply { environment().remove("SELF_IMPROVING_BASE") }
            .start()
        val output = process.inputStream.bufferedReader().readText()
        assertEquals(output, 0, process.waitFor())
        return output
    }
}
