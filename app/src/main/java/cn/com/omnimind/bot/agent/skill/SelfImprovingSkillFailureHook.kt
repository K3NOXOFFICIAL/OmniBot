package cn.com.omnimind.bot.agent

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import java.io.File
import java.security.MessageDigest
import java.time.Instant
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.UUID

data class FailureLearningHookPayload(
    val entryId: String,
    val logFile: File,
    val logShellPath: String? = null,
    val guidance: String,
    val relatedHints: List<String>,
    val signature: String = "",
    val occurrences: Int = 1,
    val reusedEntry: Boolean = false
) {
    fun toPayload(): Map<String, Any?> {
        return linkedMapOf(
            "skillId" to SelfImprovingSkillFailureHook.SKILL_ID,
            "entryId" to entryId,
            "logPath" to (logShellPath ?: logFile.absolutePath),
            "guidance" to guidance,
            "relatedHints" to relatedHints,
            "signature" to signature,
            "occurrences" to occurrences,
            "reusedEntry" to reusedEntry
        )
    }
}

data class FailureLearningResolution(
    val entryId: String,
    val lesson: String,
    val shouldPromoteDaily: Boolean
)

object SelfImprovingSkillFailureHook {
    const val SKILL_ID = "self-improving-agent"

    private const val ERRORS_FILE_NAME = "ERRORS.md"
    private const val ERRORS_HEADER = "# Errors\n"
    private const val MAX_FIELD_CHARS = 2000
    private const val MAX_GUIDANCE_CHARS = 1200
    private const val MAX_ERROR_ENTRIES = 80
    private const val STATUS_PENDING = "pending"
    private const val STATUS_RESOLVED = "resolved"
    private const val STAGE_EXECUTION = "execution"

    /** A text of ERRORS.md: written in the app language, read in both. */
    private class Label(val zh: String, val en: String) {
        val text: String get() = t(zh, en)
        val all = setOf(zh, en)
        val pattern = "(${Regex.escape(zh)}|${Regex.escape(en)})"
    }

    private val FINGERPRINT = Label("指纹", "Fingerprint")
    private val OCCURRENCES = Label("出现次数", "Occurrences")
    private val LAST_SEEN = Label("最近发生", "Last seen")
    private val LAST_RUN = Label("最近 Agent run", "Last agent run")
    private val FAILURE_STAGE = Label("失败阶段", "Failure stage")
    private val ARGUMENT_KEYS = Label("参数键", "Argument keys")
    private val RESOLVED_AT = Label("解决时间", "Resolved at")
    private val RESOLUTION = Label("解决方式", "Resolution")
    private val SUMMARY = Label("摘要", "Summary")
    private val SUGGESTED_FIX = Label("建议修复", "Suggested Fix")
    private val METADATA = Label("元数据", "Metadata")
    private val STATUS = Label("状态", "Status")
    private val PRIORITY = Label("优先级", "Priority")
    private val FIX_PLACEHOLDER = Label("（待补充）", "(to be filled in)")

    fun resolveInstalledSkill(
        installedSkills: List<SkillIndexEntry>,
        skillLoader: SkillLoader
    ): ResolvedSkillContext? {
        val entry = installedSkills.firstOrNull { it.id == SKILL_ID } ?: return null
        return skillLoader.load(entry, t("失败后自动读取", "Read automatically after a failure"))
    }

    fun shouldHandle(result: ToolExecutionResult): Boolean {
        return when (result) {
            is ToolExecutionResult.Error -> true
            is ToolExecutionResult.TerminalResult -> !result.success
            is ToolExecutionResult.Interrupted -> false
            is ToolExecutionResult.ContextResult -> !result.success
            is ToolExecutionResult.MemoryResult -> !result.success
            is ToolExecutionResult.McpResult -> !result.success
            is ToolExecutionResult.ScheduleResult -> !result.success
            else -> false
        }
    }

    fun capture(
        skillsRoot: File,
        skill: ResolvedSkillContext,
        userMessage: String,
        toolName: String,
        toolType: String,
        argumentsJson: String?,
        result: ToolExecutionResult,
        agentRunId: String = "unknown",
        failureStage: String = STAGE_EXECUTION
    ): FailureLearningHookPayload? {
        return runCatching {
            val skillRoot = File(skillsRoot, SKILL_ID)
            val dataDir = File(skillRoot, "data").apply { mkdirs() }
            val errorsFile = File(dataDir, ERRORS_FILE_NAME)
            ensureErrorsFile(errorsFile)

            val summary = truncateText(redactSensitiveText(failureSummary(result)), 160)
            val details = truncateText(
                redactSensitiveText(failureDetails(result)),
                MAX_FIELD_CHARS
            )
            val userGoal = truncateText(redactSensitiveText(userMessage.trim()), 400)
            val argsBlock = truncateText(
                redactSensitiveText(argumentsJson?.trim().orEmpty()),
                800
            )
            val argumentKeys = extractArgumentKeys(argumentsJson)
            val signature = failureSignature(
                toolName,
                "$summary\n${details.take(600)}"
            )
            val timestamp = Instant.now().toString()
            val blocks = extractBlocks(errorsFile.readText()).toMutableList()
            val existingIndex = blocks.indexOfLast { block ->
                metadataValue(block, FINGERPRINT) == signature
            }

            val entryId: String
            val occurrences: Int
            val reusedEntry: Boolean
            if (existingIndex >= 0) {
                val previous = blocks.removeAt(existingIndex)
                entryId = entryIdFromBlock(previous) ?: newEntryId()
                occurrences = (metadataValue(previous, OCCURRENCES)?.toIntOrNull() ?: 1) + 1
                var updated = replaceStatus(previous, STATUS_PENDING)
                updated = upsertMetadataLine(updated, OCCURRENCES, occurrences.toString())
                updated = upsertMetadataLine(updated, LAST_SEEN, timestamp)
                updated = upsertMetadataLine(updated, LAST_RUN, agentRunId)
                updated = upsertMetadataLine(updated, FAILURE_STAGE, failureStage)
                if (argumentKeys.isNotEmpty()) {
                    updated = upsertMetadataLine(
                        updated,
                        ARGUMENT_KEYS,
                        argumentKeys.joinToString(", ")
                    )
                }
                blocks += updated
                reusedEntry = true
            } else {
                entryId = newEntryId()
                occurrences = 1
                reusedEntry = false
                blocks += buildString {
                    appendLine("## [$entryId] $toolName")
                    appendLine()
                    appendLine("**${t("记录时间", "Logged")}**: $timestamp")
                    appendLine("**${PRIORITY.text}**: high")
                    appendLine("**${STATUS.text}**: $STATUS_PENDING")
                    appendLine("**${t("领域", "Area")}**: runtime")
                    appendLine()
                    appendLine("### ${SUMMARY.text}")
                    appendLine(summary)
                    appendLine()
                    appendLine("### Error")
                    appendLine("```")
                    appendLine(details)
                    appendLine("```")
                    appendLine()
                    appendLine("### Context")
                    appendLine("- ${t("用户目标", "User goal")}: ${userGoal.ifBlank { t("（空）", "(empty)") }}")
                    appendLine("- ${t("工具名称", "Tool name")}: $toolName")
                    appendLine("- ${t("工具类型", "Tool type")}: $toolType")
                    appendLine("- ${t("工具参数", "Tool arguments")}: ${argsBlock.ifBlank { t("（空）", "(empty)") }}")
                    appendLine()
                    appendLine("### ${SUGGESTED_FIX.text}")
                    appendLine(FIX_PLACEHOLDER.text)
                    appendLine()
                    appendLine("### ${METADATA.text}")
                    appendLine("- ${t("来源", "Source")}: auto_failure_hook")
                    appendLine("- ${t("作用域", "Scope")}: skill")
                    appendLine("- ${t("关联技能", "Related skill")}: $SKILL_ID")
                    appendLine("- ${FINGERPRINT.text}: $signature")
                    appendLine("- ${OCCURRENCES.text}: 1")
                    appendLine("- ${t("首次 Agent run", "First agent run")}: $agentRunId")
                    appendLine("- ${LAST_RUN.text}: $agentRunId")
                    appendLine("- ${LAST_SEEN.text}: $timestamp")
                    appendLine("- ${FAILURE_STAGE.text}: $failureStage")
                    if (argumentKeys.isNotEmpty()) {
                        appendLine("- ${ARGUMENT_KEYS.text}: ${argumentKeys.joinToString(", ")}")
                    }
                    appendLine()
                    appendLine("---")
                }.trim()
            }
            persistBlocks(errorsFile, blocks)

            val relatedHints = relatedHints(errorsFile, toolName, entryId)
            val guidance = buildGuidance(skill, relatedHints, occurrences)
            FailureLearningHookPayload(
                entryId = entryId,
                logFile = errorsFile,
                guidance = truncateText(guidance, MAX_GUIDANCE_CHARS),
                relatedHints = relatedHints,
                signature = signature,
                occurrences = occurrences,
                reusedEntry = reusedEntry
            )
        }.getOrNull()
    }

    /**
     * Close the most recent failure from this run when the same tool later
     * succeeds. This is the after-tool half of the learning hook for failures
     * where the remediation is directly observable: argument parse/schema
     * failures followed by a successful call. Runtime failures still need a
     * concrete model-authored fix and remain pending.
     */
    fun resolveAfterSuccess(
        skillsRoot: File,
        agentRunId: String,
        toolName: String,
        argumentsJson: String?,
        result: ToolExecutionResult
    ): FailureLearningResolution? {
        if (!isSuccessfulResult(result)) return null
        return runCatching {
            val errorsFile = File(File(File(skillsRoot, SKILL_ID), "data"), ERRORS_FILE_NAME)
            if (!errorsFile.exists()) return null
            val blocks = extractBlocks(errorsFile.readText()).toMutableList()
            val index = blocks.indexOfLast { block ->
                toolNameFromBlock(block).equals(toolName, ignoreCase = true) &&
                    metadataValue(block, LAST_RUN) == agentRunId &&
                    statusFromBlock(block) == STATUS_PENDING
            }
            if (index < 0) return null

            val block = blocks[index]
            val entryId = entryIdFromBlock(block) ?: return null
            val stage = metadataValue(block, FAILURE_STAGE) ?: STAGE_EXECUTION
            val argumentRecovery = stage == "argument_parse" || stage == "argument_validation"
            if (!argumentRecovery) return null
            val summary = extractSectionFirstLine(block, SUMMARY)
                ?.trim()
                .orEmpty()
                .ifBlank { t("工具调用失败", "Tool call failed") }
            val capturedKeys = metadataValue(block, ARGUMENT_KEYS)
                ?.split(',')
                ?.map { it.trim() }
                ?.filter { it.isNotEmpty() }
                .orEmpty()
            val successfulKeys = extractArgumentKeys(argumentsJson)
            val relevantKeys = (capturedKeys + successfulKeys)
                .distinct()
                .take(12)
            val lesson = buildString {
                append(t("调用 ", "When calling ")).append(toolName).append(t(" 遇到“", " hits \""))
                    .append(summary.take(120)).append(t("”时，", "\", "))
                append(t("先按工具 schema 检查并修正参数", "first check and correct the arguments against the tool schema"))
                if (relevantKeys.isNotEmpty()) {
                    append(t("（涉及字段：", " (fields: ")).append(relevantKeys.joinToString(", ")).append(t("）", ")"))
                }
                append(t("；修正后已在同一 Agent 运行中验证成功。", ". The corrected call succeeded in the same agent run."))
            }
            val resolvedAt = Instant.now().toString()
            var updated = replaceStatus(block, STATUS_RESOLVED)
            updated = replaceSectionFirstLine(updated, SUGGESTED_FIX, lesson)
            updated = upsertMetadataLine(updated, RESOLVED_AT, resolvedAt)
            updated = upsertMetadataLine(updated, RESOLUTION, "same_run_verified_success")
            blocks[index] = updated
            persistBlocks(errorsFile, blocks)
            FailureLearningResolution(
                entryId = entryId,
                lesson = lesson,
                shouldPromoteDaily = true
            )
        }.getOrNull()
    }

    private fun buildGuidance(
        skill: ResolvedSkillContext,
        relatedHints: List<String>,
        occurrences: Int
    ): String {
        val base = buildString {
            appendLine(
                if (occurrences > 1) {
                    t("self-improving-agent 已合并同类失败（累计 $occurrences 次），没有重复追加日志。", "self-improving-agent merged this failure with the same earlier failure ($occurrences times in total). No duplicate log was added.")
                } else {
                    t("self-improving-agent 已自动读取并记录本次失败。", "self-improving-agent read its skill and recorded this failure automatically.")
                }
            )
            appendLine(skill.stepGuidance(800))
            if (relatedHints.isNotEmpty()) {
                appendLine(t("相关历史：", "Related history:"))
                relatedHints.forEach { hint ->
                    appendLine("- $hint")
                }
            }
            append(t("不要机械重复刚刚失败的同一步骤；先依据失败结果修正方案。", "Do not repeat the step that just failed. Correct the plan based on the failure result first."))
            appendLine()
            append(
                t("找到修复方法后，用 memory_write_daily 写一条“遇到X先Y”的简短规则", "After you find the fix, use memory_write_daily to write a short rule such as \"When X happens, do Y first\" ") +
                    t("（跨会话稳定则用 memory_upsert_longterm），并回填本条 ERRORS 的“建议修复”与状态。", "(use memory_upsert_longterm if it holds across conversations), and fill in the suggested fix and the status of this ERRORS entry. ") +
                    t("历史失败教训已纳入记忆检索，相关操作前会被自动召回。", "Lessons from past failures are part of memory search and are recalled before related actions.")
            )
        }.trim()
        return base
    }

    /**
     * Compact one-liners extracted from `data/ERRORS.md` for the memory
     * retrieval index, so past tool/environment failures surface proactively via
     * `memory_search` / prefetch — not only when the same tool fails again.
     * Format: `[toolName] summary` (plus ` → fix` once 建议修复 is filled).
     * Newest first, capped at [limit].
     */
    fun collectSearchableLessons(skillsRoot: File, limit: Int = 40): List<String> {
        return runCatching {
            val errorsFile = File(File(File(skillsRoot, SKILL_ID), "data"), ERRORS_FILE_NAME)
            if (!errorsFile.exists()) {
                return emptyList()
            }
            extractBlocks(errorsFile.readText())
                .asReversed()
                .mapNotNull { block -> lessonLineFromBlock(block) }
                .take(limit)
        }.getOrDefault(emptyList())
    }

    private fun lessonLineFromBlock(block: String): String? {
        val toolName = Regex("^## \\[[^\\]]+]\\s*(.*)$", RegexOption.MULTILINE)
            .find(block)
            ?.groupValues
            ?.getOrNull(1)
            ?.trim()
            .orEmpty()
        val summary = extractSectionFirstLine(block, SUMMARY)?.trim().orEmpty()
        if (summary.isBlank()) {
            return null
        }
        val fix = extractSectionFirstLine(block, SUGGESTED_FIX)
            ?.trim()
            ?.takeUnless { it.isBlank() || it in FIX_PLACEHOLDER.all }
        val occurrences = metadataValue(block, OCCURRENCES)
            ?.toIntOrNull()
            ?.takeIf { it > 1 }
        return buildString {
            if (toolName.isNotBlank()) {
                append("[").append(toolName).append("] ")
            }
            append(summary)
            if (occurrences != null) {
                append(" (×").append(occurrences).append(")")
            }
            if (fix != null) {
                append(" → ").append(fix)
            }
        }.trim().takeUnless { it.isBlank() }
    }

    private fun failureSummary(result: ToolExecutionResult): String {
        return when (result) {
            is ToolExecutionResult.Error -> result.message
            is ToolExecutionResult.TerminalResult -> result.summaryText
            is ToolExecutionResult.Interrupted -> result.summaryText
            is ToolExecutionResult.ContextResult -> result.summaryText
            is ToolExecutionResult.MemoryResult -> result.summaryText
            is ToolExecutionResult.McpResult -> result.summaryText
            is ToolExecutionResult.ScheduleResult -> result.summaryText
            else -> t("工具调用失败", "Tool call failed")
        }.ifBlank { t("工具调用失败", "Tool call failed") }
    }

    private fun failureDetails(result: ToolExecutionResult): String {
        return when (result) {
            is ToolExecutionResult.Error -> result.message
            is ToolExecutionResult.TerminalResult -> {
                result.rawResultJson.ifBlank {
                    result.terminalOutput.ifBlank { result.summaryText }
                }
            }
            is ToolExecutionResult.Interrupted -> {
                result.rawResultJson.ifBlank {
                    result.terminalOutput.ifBlank { result.summaryText }
                }
            }
            is ToolExecutionResult.ContextResult -> result.rawResultJson.ifBlank { result.summaryText }
            is ToolExecutionResult.MemoryResult -> result.rawResultJson.ifBlank { result.summaryText }
            is ToolExecutionResult.McpResult -> result.rawResultJson.ifBlank { result.summaryText }
            is ToolExecutionResult.ScheduleResult -> result.previewJson.ifBlank { result.summaryText }
            else -> t("工具调用失败", "Tool call failed")
        }.ifBlank { t("工具调用失败", "Tool call failed") }
    }

    private fun ensureErrorsFile(file: File) {
        file.parentFile?.mkdirs()
        if (!file.exists()) {
            file.writeText(ERRORS_HEADER)
        }
    }

    private fun isSuccessfulResult(result: ToolExecutionResult): Boolean {
        return when (result) {
            is ToolExecutionResult.TerminalResult -> result.success
            is ToolExecutionResult.ContextResult -> result.success
            is ToolExecutionResult.MemoryResult -> result.success
            is ToolExecutionResult.McpResult -> result.success
            is ToolExecutionResult.ScheduleResult -> result.success
            else -> false
        }
    }

    private fun failureSignature(toolName: String, evidence: String): String {
        val normalized = evidence
            .lowercase(Locale.ROOT)
            .replace(Regex("[0-9a-f]{8,}", RegexOption.IGNORE_CASE), "#")
            .replace(Regex("\\d+"), "#")
            .replace(Regex("\\s+"), " ")
            .trim()
        val input = "${toolName.trim().lowercase(Locale.ROOT)}|$normalized"
        return MessageDigest.getInstance("SHA-256")
            .digest(input.toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }
            .take(16)
    }

    private fun extractArgumentKeys(argumentsJson: String?): List<String> {
        if (argumentsJson.isNullOrBlank()) return emptyList()
        return Regex("\\\"([^\\\"]+)\\\"\\s*:")
            .findAll(argumentsJson)
            .map { it.groupValues[1].trim() }
            .filter { it.isNotEmpty() }
            .distinct()
            .take(12)
            .toList()
    }

    private fun redactSensitiveText(raw: String): String {
        if (raw.isBlank()) return raw
        val sensitiveAssignment = Regex(
            "(?i)([\\\"']?(?:(?:x[-_])?api[_-]?key|access[_-]?token|refresh[_-]?token|client[_-]?secret|token|secret|password|authorization|cookie|credential|private[_-]?key)[\\\"']?\\s*[:=]\\s*)([\\\"'][^\\\"'\\n]*[\\\"']|[^\\s,}]+)"
        )
        return sensitiveAssignment.replace(raw) { match ->
            "${match.groupValues[1]}\"[REDACTED]\""
        }
            .replace(Regex("(?i)Bearer\\s+[A-Za-z0-9._~+/=-]+"), "Bearer [REDACTED]")
            .replace(Regex("\\bsk-[A-Za-z0-9_-]{12,}\\b"), "[REDACTED_KEY]")
    }

    private fun persistBlocks(file: File, blocks: List<String>) {
        val pendingIndexes = blocks.indices
            .filter { index -> statusFromBlock(blocks[index]) == STATUS_PENDING }
            .takeLast(MAX_ERROR_ENTRIES / 2)
            .toSet()
        val retainedIndexes = buildSet {
            addAll(pendingIndexes)
            for (index in blocks.indices.reversed()) {
                if (size >= MAX_ERROR_ENTRIES) break
                add(index)
            }
        }
        val retained = blocks.filterIndexed { index, _ -> index in retainedIndexes }
        val content = buildString {
            append(ERRORS_HEADER)
            if (retained.isNotEmpty()) {
                appendLine()
                append(retained.joinToString("\n\n") { it.trim() })
                appendLine()
            }
        }
        val temp = File(file.parentFile, "${file.name}.tmp")
        temp.writeText(content)
        if (!temp.renameTo(file)) {
            file.writeText(content)
            temp.delete()
        }
    }

    private fun entryIdFromBlock(block: String): String? {
        return Regex("^## \\[([^]]+)]", RegexOption.MULTILINE)
            .find(block)
            ?.groupValues
            ?.getOrNull(1)
            ?.trim()
            ?.takeIf { it.isNotEmpty() }
    }

    private fun toolNameFromBlock(block: String): String {
        return Regex("^## \\[[^]]+]\\s*(.*)$", RegexOption.MULTILINE)
            .find(block)
            ?.groupValues
            ?.getOrNull(1)
            ?.trim()
            .orEmpty()
    }

    private fun statusFromBlock(block: String): String? {
        return Regex("^\\*\\*${STATUS.pattern}\\*\\*:\\s*(\\S+)", RegexOption.MULTILINE)
            .find(block)
            ?.groupValues
            ?.getOrNull(2)
            ?.trim()
    }

    private fun replaceStatus(block: String, status: String): String {
        val current = Regex("^\\*\\*${STATUS.pattern}\\*\\*:.*$", RegexOption.MULTILINE).find(block)
        if (current != null) {
            return block.replaceRange(current.range, "**${current.groupValues[1]}**: $status")
        }
        val priority = Regex("^\\*\\*${PRIORITY.pattern}\\*\\*: high", RegexOption.MULTILINE).find(block)
            ?: return block
        return block.replaceRange(priority.range, "${priority.value}\n**${STATUS.text}**: $status")
    }

    private fun metadataValue(block: String, label: Label): String? {
        return Regex("^- ${label.pattern}:[ \\t]*(.*)$", RegexOption.MULTILINE)
            .find(block)
            ?.groupValues
            ?.getOrNull(2)
            ?.trim()
            ?.takeIf { it.isNotEmpty() }
    }

    /** An existing line keeps the language it was written in. */
    private fun upsertMetadataLine(block: String, label: Label, value: String): String {
        val current = Regex("^- ${label.pattern}:.*$", RegexOption.MULTILINE).find(block)
        if (current != null) {
            return block.replaceRange(current.range, "- ${current.groupValues[1]}: $value")
        }
        val line = "- ${label.text}: $value"
        val heading = Regex("^### ${METADATA.pattern}[ \\t]*$", RegexOption.MULTILINE).find(block)
            ?: return block.trimEnd() + "\n\n### ${METADATA.text}\n$line\n"
        return block.replaceRange(heading.range, "${heading.value}\n$line")
    }

    private fun replaceSectionFirstLine(
        block: String,
        heading: Label,
        value: String
    ): String {
        val lines = block.lines().toMutableList()
        val headingIndex = lines.indexOfFirst { it.trim().removePrefix("### ") in heading.all && it.trim().startsWith("### ") }
        if (headingIndex < 0) return block
        for (index in headingIndex + 1 until lines.size) {
            val current = lines[index].trim()
            if (current.startsWith("### ")) break
            if (current.isNotEmpty()) {
                lines[index] = value
                return lines.joinToString("\n")
            }
        }
        lines.add(headingIndex + 1, value)
        return lines.joinToString("\n")
    }

    private fun newEntryId(): String {
        val date = DateTimeFormatter.BASIC_ISO_DATE
            .withZone(ZoneOffset.UTC)
            .format(Instant.now())
        val suffix = UUID.randomUUID().toString()
            .replace("-", "")
            .take(3)
            .uppercase(Locale.US)
        return "ERR-$date-$suffix"
    }

    private fun relatedHints(
        errorsFile: File,
        toolName: String,
        currentEntryId: String,
        limit: Int = 2
    ): List<String> {
        val normalizedToolName = toolName.trim().lowercase(Locale.ROOT)
        if (normalizedToolName.isBlank() || !errorsFile.exists()) {
            return emptyList()
        }
        return extractBlocks(errorsFile.readText())
            .asReversed()
            .mapNotNull { block ->
                val entryId = Regex("^## \\[([^\\]]+)]", RegexOption.MULTILINE)
                    .find(block)
                    ?.groupValues
                    ?.getOrNull(1)
                    ?: return@mapNotNull null
                if (entryId == currentEntryId) {
                    return@mapNotNull null
                }
                if (toolNameFromBlock(block).lowercase(Locale.ROOT) != normalizedToolName) {
                    return@mapNotNull null
                }
                val summary = extractSectionFirstLine(block, SUMMARY)
                    ?: return@mapNotNull null
                "$entryId $summary"
            }
            .take(limit)
    }

    private fun extractBlocks(content: String): List<String> {
        val matcher = Regex("^## \\[", RegexOption.MULTILINE)
            .findAll(content)
            .toList()
        if (matcher.isEmpty()) {
            return emptyList()
        }
        return matcher.mapIndexed { index, matchResult ->
            val start = matchResult.range.first
            val end = matcher.getOrNull(index + 1)?.range?.first ?: content.length
            content.substring(start, end).trim()
        }
    }

    private fun extractSectionFirstLine(
        block: String,
        heading: Label
    ): String? {
        val lines = block.lines()
        val startIndex = lines.indexOfFirst { it.trim().removePrefix("### ") in heading.all && it.trim().startsWith("### ") }
        if (startIndex < 0) {
            return null
        }
        for (index in startIndex + 1 until lines.size) {
            val line = lines[index].trim()
            if (line.isBlank()) {
                continue
            }
            if (line.startsWith("### ")) {
                return null
            }
            return line
        }
        return null
    }

    private fun truncateText(text: String, maxChars: Int): String {
        val normalized = text.replace("\r\n", "\n").trim()
        return if (normalized.length <= maxChars) {
            normalized
        } else {
            normalized.take(maxChars) + "\n..."
        }
    }
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
