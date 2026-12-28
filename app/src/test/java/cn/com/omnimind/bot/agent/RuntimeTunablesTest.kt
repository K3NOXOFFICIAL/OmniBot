package cn.com.omnimind.bot.agent

import cn.com.omnimind.assists.controller.http.HttpController
import cn.com.omnimind.baselib.llm.ChatCompletionRequest
import cn.com.omnimind.bot.agent.tool.handlers.resolveSubagentConcurrency
import cn.com.omnimind.bot.agent.tool.handlers.resolveTerminalTimeoutSeconds
import cn.com.omnimind.bot.mcp.RemoteMcpClient
import cn.com.omnimind.bot.ui.channel.RuntimeTunablesChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class RuntimeTunablesTest {
    private val stored = mutableMapOf<String, String>()
    private var acceptsWrites = true
    private val original = RuntimeTunables.storage

    @Before
    fun useMemoryStorage() {
        RuntimeTunables.storage = object : TunableStorage {
            override fun get(key: String) = stored[key]
            override fun put(key: String, value: String) = acceptsWrites.also { if (it) stored[key] = value }
            override fun remove(key: String) { stored.remove(key) }
        }
    }

    @After
    fun restoreStorage() { RuntimeTunables.storage = original }

    @Test
    fun `defaults are the documented values`() {
        val expected = mapOf(
            "model.max_retries" to 2, "model.retry_delay_ms" to 1_000, "model.max_retry_wait_ms" to 30_000,
            "model.stream_idle_timeout_s" to 0, "context.reserve_divisor" to 8, "context.max_reserve_tokens" to 16_384,
            "tools.parallel_tools" to 16, "tools.parallel_reads" to 8, "tools.parallel_writes" to 4,
            "mcp.parallel_calls" to 8, "mcp.parallel_per_server" to 4, "mcp.parallel_all" to 0, "tools.max_parallel_subagents" to 0, "tools.terminal_timeout_s" to 0,
            "tools.file_read_chars" to 65_536, "tools.web_search_results" to 5,
            "mcp.connect_timeout_s" to 20, "mcp.read_timeout_s" to 40, "mcp.write_timeout_s" to 40,
            "mcp.session_timeout_s" to 40, "mcp.discovery_cache_s" to 300, "agents.start_timeout_s" to 90,
            "agents.command_check_timeout_s" to 20, "agents.install_timeout_s" to 480, "agents.status_cache_s" to 15,
            "browser.navigation_timeout_s" to 30, "browser.load_settle_ms" to 600,
        )
        assertEquals(expected, RuntimeTunables.all.associate { it.key to it.get() })
        assertEquals(expected.size, RuntimeTunables.all.size)
    }

    @Test
    fun `values are clamped on write and on read`() {
        assertEquals(32, RuntimeTunables.write("tools.parallel_reads", 999)["value"])
        assertEquals("32", stored["tools.parallel_reads"])
        assertEquals(1, RuntimeTunables.write("tools.parallel_reads", Long.MIN_VALUE)["value"])
        stored["tools.parallel_reads"] = "5000"
        assertEquals(32, RuntimeTunables.PARALLEL_READS.get())
    }

    @Test
    fun `invalid stored values and an unreadable store fall back to the default`() {
        stored["tools.parallel_reads"] = "many"
        stored["tools.file_read_chars"] = "12345"
        assertEquals(8, RuntimeTunables.PARALLEL_READS.get())
        assertEquals(65_536, RuntimeTunables.FILE_READ_CHARS.get())
        RuntimeTunables.storage = object : TunableStorage {
            override fun get(key: String): String? = error("store unavailable")
            override fun put(key: String, value: String) = false
            override fun remove(key: String) = Unit
        }
        assertEquals(8, RuntimeTunables.PARALLEL_READS.get())
    }

    @Test
    fun `invalid writes are rejected and failed writes are reported`() {
        assertThrows(IllegalArgumentException::class.java) { RuntimeTunables.write("tools.file_read_chars", 12_345) }
        assertThrows(IllegalArgumentException::class.java) { RuntimeTunables.write("tools.parallel_reads", "8") }
        assertThrows(IllegalArgumentException::class.java) { RuntimeTunables.write("approval.mode", 1) }
        acceptsWrites = false
        assertThrows(IllegalStateException::class.java) { RuntimeTunables.write("tools.parallel_reads", 9) }
        assertTrue(stored.isEmpty())
    }

    @Test
    fun `channel reads writes resets and reports a bad value`() {
        val channel = RuntimeTunablesChannel()
        val result = RecordingResult()
        fun call(method: String, args: Any? = null) = channel.handleMethodCall(MethodCall(method, args), result)
        call("setTunable", mapOf("key" to "tools.parallel_reads", "value" to 9))
        assertEquals(9, (result.value as Map<*, *>)["value"])
        call("setTunable", mapOf("key" to "mcp.read_timeout_s", "value" to 120))
        call("getTunables")
        assertEquals(RuntimeTunables.all.size, (result.value as List<*>).size)
        call("setTunable", mapOf("key" to "nope", "value" to 8))
        assertEquals("INVALID_TUNABLE", result.errorCode)
        call("resetTunables", mapOf("key" to "tools.parallel_reads"))
        assertEquals(setOf("mcp.read_timeout_s"), stored.keys)
        call("resetTunables")
        assertTrue(stored.isEmpty())
    }

    @Test
    fun `subagent limit caps default and requested concurrency`() {
        assertEquals(12, resolveSubagentConcurrency(null, 12))
        RuntimeTunables.write("tools.max_parallel_subagents", 3)
        assertEquals(3, resolveSubagentConcurrency(null, 12))
        assertEquals(3, resolveSubagentConcurrency(8, 12))
        assertEquals(2, resolveSubagentConcurrency(2, 12))
    }

    @Test
    fun `terminal default applies only when the command sets no timeout`() {
        assertNull(resolveTerminalTimeoutSeconds(null))
        RuntimeTunables.write("tools.terminal_timeout_s", 60)
        assertEquals(60, resolveTerminalTimeoutSeconds(null))
        assertEquals(5, resolveTerminalTimeoutSeconds(5))
    }

    @Test
    fun `compaction reserve moves the automatic trigger`() {
        fun trigger() = AgentConversationContextCompactor.resolveAutoCompactionTrigger(128_000)
        assertEquals(128_000 - 16_000, trigger())
        RuntimeTunables.write("context.reserve_divisor", 4)
        assertEquals(128_000 - 16_384, trigger())
        RuntimeTunables.write("context.max_reserve_tokens", 50_000)
        assertEquals(128_000 - 32_000, trigger())
    }

    @Test
    fun `remote MCP timeouts reach the next request without a restart`() {
        assertEquals(40_000, RemoteMcpClient.httpClient().readTimeoutMillis)
        RuntimeTunables.write("mcp.read_timeout_s", 120)
        RuntimeTunables.write("mcp.connect_timeout_s", 7)
        val client = RemoteMcpClient.httpClient()
        assertEquals(120_000, client.readTimeoutMillis)
        assertEquals(7_000, client.connectTimeoutMillis)
        assertEquals(40_000, client.writeTimeoutMillis)
    }

    @Test
    fun `model retry count and delays reach the transport`() {
        assertEquals(listOf(1_000L, 2_000L), retryDelays())
        RuntimeTunables.write("model.max_retries", 3)
        RuntimeTunables.write("model.retry_delay_ms", 700)
        RuntimeTunables.write("model.max_retry_wait_ms", 1_500)
        assertEquals(listOf(700L, 1_400L, 1_500L), retryDelays())
    }

    /** Runs one model turn whose every attempt fails before output and records the waits. */
    private fun retryDelays(): List<Long> {
        val delays = mutableListOf<Long>()
        runBlocking {
            val client = HttpAgentLlmClient(
                scope = this,
                modelOverride = AgentModelOverride(providerProfileId = "fixture", modelId = "fixture",
                    apiBase = "https://example.com", apiKey = ""),
                resolveRouteInfoOp = { _, _, _, _, _, _, _ ->
                    HttpController.ChatCompletionRouteInfo(requestedModel = "fixture", resolvedModel = "fixture",
                        apiBase = "https://example.com", providerProfileId = "fixture",
                        providerProfileName = "fixture", routeTag = "fixture", bindingApplied = false,
                        bindingProfileMissing = false, overrideApplied = true)
                },
                streamRequestOp = { _, _, listener, _, _, _, _, _, _, _ ->
                    val source = object : okhttp3.sse.EventSource {
                        override fun request() = okhttp3.Request.Builder().url("https://example.com").build()
                        override fun cancel() = Unit
                    }
                    listener.onFailure(source, IOException("connection reset"), null)
                    source
                },
                retryDelayOp = { delays += it },
            )
            assertTrue(runCatching {
                client.streamTurn(ChatCompletionRequest(model = "fixture", messages = emptyList()))
            }.isFailure)
        }
        return delays
    }

    private class RecordingResult : MethodChannel.Result {
        var value: Any? = null
        var errorCode: String? = null
        override fun success(result: Any?) { value = result }
        override fun error(code: String, message: String?, details: Any?) { errorCode = code }
        override fun notImplemented() = error("notImplemented", null, null)
    }
}
