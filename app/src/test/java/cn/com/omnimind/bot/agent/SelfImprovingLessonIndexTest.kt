package cn.com.omnimind.bot.agent

import java.util.Locale
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.nio.file.Files

class SelfImprovingLessonIndexTest {

    private fun writeErrors(skillsRoot: File, body: String) {
        val dir = File(File(skillsRoot, "self-improving-agent"), "data")
        dir.mkdirs()
        File(dir, "ERRORS.md").writeText("# Errors\n$body")
    }

    @Test
    fun `extracts newest-first lessons with tool name and fix`() {
        val root = Files.createTempDirectory("sia-skills").toFile()
        writeErrors(
            root,
            """
            ## [ERR-20260101-AAA] terminal_execute

            **状态**: pending

            ### 摘要
            command not found: foo

            ### 建议修复
            （待补充）

            ---
            ## [ERR-20260102-BBB] browser_use

            **状态**: resolved

            ### 摘要
            导航超时，需要先 navigate 再 screenshot

            ### 建议修复
            先 navigate 等待加载完成再截图

            ---
            """.trimIndent()
        )

        val lessons = SelfImprovingSkillFailureHook.collectSearchableLessons(root)

        assertEquals(2, lessons.size)
        // Newest block first; fix appended only when filled (not the placeholder).
        assertEquals(
            "[browser_use] 导航超时，需要先 navigate 再 screenshot → 先 navigate 等待加载完成再截图",
            lessons[0]
        )
        assertEquals("[terminal_execute] command not found: foo", lessons[1])
    }

    @Test
    fun `missing errors file yields empty`() {
        val root = Files.createTempDirectory("sia-empty").toFile()
        assertTrue(SelfImprovingSkillFailureHook.collectSearchableLessons(root).isEmpty())
    }

    private val originalLocale = Locale.getDefault()

    @After
    fun restoreLocale() = Locale.setDefault(originalLocale)

    private fun capture(root: File, message: String) = SelfImprovingSkillFailureHook.capture(
        skillsRoot = root,
        skill = ResolvedSkillContext(
            skillId = SelfImprovingSkillFailureHook.SKILL_ID,
            frontmatter = emptyMap(),
            bodyMarkdown = "Check the cause",
            triggerReason = "test",
        ),
        userMessage = "goal",
        toolName = "file_read",
        toolType = "builtin",
        argumentsJson = """{"path":"a"}""",
        result = ToolExecutionResult.Error("file_read", message),
        agentRunId = "run-1",
        failureStage = "argument_parse",
    )!!

    private fun resolve(root: File) = SelfImprovingSkillFailureHook.resolveAfterSuccess(
        skillsRoot = root,
        agentRunId = "run-1",
        toolName = "file_read",
        argumentsJson = """{"path":"a"}""",
        result = ToolExecutionResult.ContextResult("file_read", "ok", "{}", "{}", true),
    )

    @Test
    fun `an entry written in one language is read updated and resolved in the other`() {
        val han = Regex("\\p{IsHan}")
        listOf(Locale.SIMPLIFIED_CHINESE to Locale.US, Locale.US to Locale.SIMPLIFIED_CHINESE, Locale.US to Locale.US)
            .forEach { (writer, reader) ->
                val root = Files.createTempDirectory("errors-roundtrip").toFile()
                val file = File(root, "${SelfImprovingSkillFailureHook.SKILL_ID}/data/ERRORS.md")
                Locale.setDefault(writer)
                val first = capture(root, "path is missing")
                assertEquals(writer == Locale.SIMPLIFIED_CHINESE, han.containsMatchIn(file.readText()))

                Locale.setDefault(reader)
                assertEquals(
                    listOf("[file_read] path is missing"),
                    SelfImprovingSkillFailureHook.collectSearchableLessons(root),
                )
                val again = capture(root, "path is missing")
                assertEquals(first.entryId, again.entryId)
                assertEquals(2, again.occurrences)
                assertEquals(writer == Locale.SIMPLIFIED_CHINESE, han.containsMatchIn(file.readText()))

                val resolution = resolve(root)
                assertEquals(first.entryId, resolution?.entryId)
                assertEquals(
                    listOf("[file_read] path is missing (×2) → ${resolution?.lesson}"),
                    SelfImprovingSkillFailureHook.collectSearchableLessons(root),
                )
                assertEquals(null, resolve(root))
                root.deleteRecursively()
            }
    }
}
