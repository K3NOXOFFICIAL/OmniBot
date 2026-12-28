package cn.com.omnimind.assists.controller.http

import cn.com.omnimind.baselib.llm.ChatCompletionRequest
import cn.com.omnimind.baselib.llm.ReasoningEffort
import java.net.URI
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.put

/**
 * Projects the host reasoning setting onto the Messages API for Claude models.
 *
 * Claude 4.6 and later take adaptive thinking plus `output_config.effort`;
 * earlier Claude 4 models take a fixed `budget_tokens`. Only the official host
 * is changed: compatible hosts differ in which of these fields they accept.
 * https://platform.claude.com/docs/en/build-with-claude/effort
 * https://platform.claude.com/docs/en/build-with-claude/extended-thinking
 */
internal object AnthropicThinking {
    private const val OFFICIAL_HOST = "api.anthropic.com"
    private const val MIN_BUDGET_TOKENS = 1024

    /** Thinking counts toward `max_tokens`, and every Claude 4 model accepts this value. */
    private const val DEFAULT_MAX_TOKENS = 32_000

    private val modelId = Regex("""claude-(opus|sonnet|haiku|fable|mythos)-(\d+)(?:-(\d{1,2}))?(?:-\d{8})?""")
    private val forcedToolChoices = setOf("any", "tool")
    private val thinkingBlocks = setOf("thinking", "redacted_thinking")

    private data class Model(val family: String, val version: Int) {
        val adaptive get() = version >= 406
        val supportsEffort get() = adaptive || (family == "opus" && version == 405)

        /** Later models reject `disabled`; Claude 4 models are already off when `thinking` is omitted. */
        val canDisable get() = version == 500 && (family == "opus" || family == "sonnet") ||
            version == 505 && family == "haiku"
    }

    fun apply(payload: JsonObject, request: ChatCompletionRequest, apiBase: String?): JsonObject {
        val effort = if (request.thinking?.type.equals("disabled", ignoreCase = true)) {
            ReasoningEffort.NONE
        } else {
            ReasoningEffort.normalize(request.reasoningEffort) ?: return payload
        }
        if (!isOfficialHost(apiBase)) return payload
        val model = parseModel(request.model) ?: return payload
        if (effort == ReasoningEffort.NONE) {
            return when {
                model.version < 500 -> payload
                model.canDisable -> JsonObject(payload + ("thinking" to type("disabled")))
                // Thinking is always on, so the lowest effort is the closest valid request.
                else -> withThinking(payload, request, model, ReasoningEffort.LOW)
            }
        }
        return withThinking(payload, request, model, effort)
    }

    private fun withThinking(
        payload: JsonObject,
        request: ChatCompletionRequest,
        model: Model,
        effort: String,
    ): JsonObject {
        val explicitMaxTokens = request.maxTokens ?: request.maxCompletionTokens
        val maxTokens = explicitMaxTokens ?: DEFAULT_MAX_TOKENS
        // A forced tool call cannot be combined with an explicit thinking field.
        val forcedTool = (payload["tool_choice"] as? JsonObject).text("type") in forcedToolChoices
        val thinking = when {
            forcedTool -> null
            // Without `display`, recent models return empty thinking text.
            model.adaptive -> buildJsonObject {
                put("type", "adaptive")
                put("display", "summarized")
            }
            !currentTurnAllowsThinking(payload["messages"] as? JsonArray) -> null
            else -> minOf(budgetTokens(effort), maxTokens - MIN_BUDGET_TOKENS)
                .takeIf { it >= MIN_BUDGET_TOKENS }
                ?.let { budget ->
                    buildJsonObject {
                        put("type", "enabled")
                        put("budget_tokens", budget)
                    }
                }
        }
        if (thinking == null && !model.supportsEffort) return payload

        val updated = payload.toMutableMap()
        updated["max_tokens"] = JsonPrimitive(maxTokens)
        if (thinking != null) {
            updated["thinking"] = thinking
            // Sampling overrides are rejected while thinking is on.
            updated.remove("temperature")
            updated.remove("top_p")
        }
        if (model.supportsEffort) {
            updated["output_config"] = buildJsonObject { put("effort", supportedEffort(model, effort)) }
        }
        return JsonObject(updated)
    }

    private fun supportedEffort(model: Model, effort: String): String = when {
        model.version < 406 && (effort == ReasoningEffort.XHIGH || effort == ReasoningEffort.MAX) ->
            ReasoningEffort.HIGH
        model.version < 407 && effort == ReasoningEffort.XHIGH -> ReasoningEffort.HIGH
        else -> effort
    }

    private fun budgetTokens(effort: String): Int = when (effort) {
        ReasoningEffort.LOW -> 2_048
        ReasoningEffort.MEDIUM -> 8_192
        ReasoningEffort.HIGH -> 16_384
        else -> 24_576
    }

    /**
     * A tool loop is one assistant turn. With a fixed budget it must open with
     * the original thinking block, which is missing when the turn began on
     * another model or with thinking off.
     */
    private fun currentTurnAllowsThinking(messages: JsonArray?): Boolean {
        val items = messages.orEmpty().mapNotNull { it as? JsonObject }
        val prompt = items.indexOfLast { it.text("role") == "user" && it.firstBlockType() != "tool_result" }
        val opening = items.drop(prompt + 1).firstOrNull { it.text("role") == "assistant" } ?: return true
        return opening.firstBlockType() in thinkingBlocks
    }

    private fun parseModel(id: String): Model? {
        val (family, major, minor) = modelId.matchEntire(id.trim().lowercase())?.destructured ?: return null
        val version = (major.toIntOrNull() ?: return null) * 100 + (minor.toIntOrNull() ?: 0)
        return Model(family, version).takeIf { version >= 400 }
    }

    private fun isOfficialHost(apiBase: String?): Boolean {
        val uri = runCatching { URI(apiBase?.trim().orEmpty().removeSuffix("#")) }.getOrNull() ?: return false
        return uri.scheme.equals("https", ignoreCase = true) && uri.host.equals(OFFICIAL_HOST, ignoreCase = true)
    }

    private fun type(value: String) = buildJsonObject { put("type", value) }

    private fun JsonObject.firstBlockType(): String? =
        ((this["content"] as? JsonArray)?.firstOrNull() as? JsonObject).text("type")

    private fun JsonObject?.text(name: String): String? =
        (this?.get(name) as? JsonPrimitive)?.contentOrNull
}
