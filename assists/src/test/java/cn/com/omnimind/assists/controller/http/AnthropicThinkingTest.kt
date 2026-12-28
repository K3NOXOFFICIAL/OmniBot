package cn.com.omnimind.assists.controller.http

import cn.com.omnimind.baselib.llm.ChatCompletionRequest
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Test

class AnthropicThinkingTest {
    private val official = "https://api.anthropic.com"
    private val adaptive = """{"type":"adaptive","display":"summarized"}"""

    private fun convert(
        model: String,
        fields: String = "",
        apiBase: String? = official,
        messages: String = """[{"role":"user","content":"hi"}]""",
    ): JsonObject {
        val request = Json { ignoreUnknownKeys = true }.decodeFromString<ChatCompletionRequest>(
            """{"model":"$model","messages":$messages$fields}""",
        )
        return Json.parseToJsonElement(HttpController.convertToAnthropicRequestJson(request, apiBase)).jsonObject
    }

    private fun effort(value: String) = ""","reasoning_effort":"$value""""
    private fun json(value: String) = Json.parseToJsonElement(value)

    @Test
    fun adaptiveModelsReceiveAdaptiveThinkingAndTheSelectedEffort() {
        for (model in listOf("claude-opus-4-7", "claude-sonnet-5", "claude-opus-5-6", "claude-haiku-5-5", "claude-fable-5-1")) {
            val body = convert(model, effort("xhigh") + ""","temperature":0.2,"top_p":0.9""")
            assertEquals(model, json(adaptive), body["thinking"])
            assertEquals(model, json("""{"effort":"xhigh"}"""), body["output_config"])
            assertEquals(model, JsonPrimitive(32000), body["max_tokens"])
            assertFalse(model, "temperature" in body || "top_p" in body)
        }
    }

    @Test
    fun effortIsReducedToTheLevelsTheModelAccepts() {
        assertEquals(json("""{"effort":"high"}"""), convert("claude-sonnet-4-6", effort("xhigh"))["output_config"])
        assertEquals(json("""{"effort":"max"}"""), convert("claude-opus-4-6", effort("max"))["output_config"])
        val opus45 = convert("claude-opus-4-5-20251101", effort("max"))
        assertEquals(json("""{"effort":"high"}"""), opus45["output_config"])
        assertEquals(json("""{"type":"enabled","budget_tokens":24576}"""), opus45["thinking"])
    }

    @Test
    fun earlierModelsReceiveABudgetBelowMaxTokensAndNoEffort() {
        for (model in listOf("claude-haiku-4-5", "claude-sonnet-4-5-20250929", "claude-sonnet-4-20250514")) {
            val body = convert(model, effort("medium"))
            assertEquals(model, json("""{"type":"enabled","budget_tokens":8192}"""), body["thinking"])
            assertEquals(model, JsonPrimitive(32000), body["max_tokens"])
            assertNull(model, body["output_config"])
        }
        val capped = convert("claude-haiku-4-5", effort("high") + ""","max_tokens":4096""")
        assertEquals(json("""{"type":"enabled","budget_tokens":3072}"""), capped["thinking"])
        assertEquals(JsonPrimitive(4096), capped["max_tokens"])
        val tooSmall = ""","max_tokens":1500"""
        assertEquals(convert("claude-haiku-4-5", tooSmall), convert("claude-haiku-4-5", effort("low") + tooSmall))
    }

    @Test
    fun requestsWithoutEffortOrOutsideTheOfficialRouteAreUnchanged() {
        val sampling = ""","temperature":0.2"""
        val plain = convert("claude-opus-5-6", sampling)
        assertEquals(setOf("model", "max_tokens", "temperature", "messages"), plain.keys - "cache_control")
        assertEquals(JsonPrimitive(4096), plain["max_tokens"])
        for (base in listOf(
            null, "https://api.minimaxi.com/anthropic", "https://proxy.example/api.anthropic.com",
            "https://api.anthropic.com.proxy.example", "http://api.anthropic.com",
        )) {
            for (value in listOf("high", "none")) {
                assertEquals(base, plain, convert("claude-opus-5-6", sampling + effort(value), base))
            }
        }
        for (model in listOf("claude-3-5-haiku-20241022", "claude-custom", "MiniMax-M3")) {
            assertEquals(model, convert(model), convert(model, effort("high")))
        }
    }

    @Test
    fun noneUsesOnlyTheOffSwitchTheModelAccepts() {
        val disabled = json("""{"type":"disabled"}""")
        for (model in listOf("claude-opus-5", "claude-sonnet-5", "claude-haiku-5-5")) {
            assertEquals(model, disabled, convert(model, effort("none"))["thinking"])
            assertEquals(model, disabled, convert(model, ""","thinking":{"type":"disabled"}""")["thinking"])
        }
        assertEquals(convert("claude-opus-4-8"), convert("claude-opus-4-8", effort("none")))
        val alwaysOn = convert("claude-opus-5-5", effort("none"))
        assertEquals(json(adaptive), alwaysOn["thinking"])
        assertEquals(json("""{"effort":"low"}"""), alwaysOn["output_config"])
    }

    @Test
    fun forcedToolChoiceKeepsEffortWithoutAThinkingField() {
        val tools = ""","tools":[{"type":"function","function":{"name":"f","parameters":{"type":"object"}}}],"tool_choice":"required""""
        val body = convert("claude-opus-4-8", effort("high") + tools)
        assertNull(body["thinking"])
        assertEquals(json("""{"effort":"high"}"""), body["output_config"])
        assertEquals(convert("claude-haiku-4-5", tools), convert("claude-haiku-4-5", effort("high") + tools))
    }

    @Test
    fun budgetThinkingRequiresTheToolLoopToOpenWithItsThinkingBlock() {
        val call = """"tool_calls":[{"id":"t1","type":"function","function":{"name":"f","arguments":"{}"}}]"""
        val blocks = """[{"type":"thinking","thinking":"x","signature":"sig"},{"type":"tool_use","id":"t1","name":"f","input":{}}]"""
        val signed = ""","_omnibot_protocol_state":{"anthropic":{"content_blocks":$blocks,"source_model":"claude-haiku-4-5"}}"""
        fun history(state: String) = """[{"role":"user","content":"hi"},
            {"role":"assistant",$call$state},{"role":"tool","tool_call_id":"t1","content":"ok"}]"""

        val replayed = convert("claude-haiku-4-5", effort("low"), messages = history(signed))
        assertEquals(json("""{"type":"enabled","budget_tokens":2048}"""), replayed["thinking"])
        val assistant = (replayed["messages"] as kotlinx.serialization.json.JsonArray)[1].jsonObject
        assertEquals(json(blocks), assistant["content"])

        assertNull(convert("claude-haiku-4-5", effort("low"), messages = history(""))["thinking"])
        // Adaptive models do not require the opening block.
        assertEquals(json(adaptive), convert("claude-opus-4-8", effort("low"), messages = history(""))["thinking"])
    }
}
