package cn.com.omnimind.bot.agent.runtime

import com.google.gson.JsonParser
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.JsonObject
import org.junit.Assert.assertEquals
import org.junit.Test

class AcpRenderCapabilityTest {
    private val renderJson =
        """{"version":1,"formats":["tables","alerts","details","inline-html","math","svg","html"]}"""

    @Test
    fun `local agents get the render capability next to the existing metadata`() {
        assertEquals(
            """{"terminal_output":true,"subagent-transcript":true,"omnibot/render":$renderJson}""",
            ACP_CLIENT_CAPABILITY_META.toString(),
        )
    }

    @Test
    fun `adapters that change the metadata keep the render capability`() {
        listOf(AcpHarnessAdapters.claudeCode, AcpHarnessAdapters.codex).forEach { adapter ->
            val meta: JsonObject = adapter.clientCapabilityMeta(ACP_CLIENT_CAPABILITY_META)
            assertEquals(renderJson, meta["omnibot/render"].toString())
        }
    }

    @Test
    fun `the remote initialize request has the same capability`() = runBlocking {
        val connection = InitializeConnection()
        val session = RemoteCodexAppServerSession(this, {}, { connection })
        session.start("test")
        session.disconnect()
        val capabilities = JsonParser.parseString(connection.writes.first()).asJsonObject
            .getAsJsonObject("params").getAsJsonObject("clientCapabilities")
        assertEquals(
            """{"omnibot/render":$renderJson}""",
            capabilities.getAsJsonObject("_meta").toString(),
        )
    }

    private class InitializeConnection : RemoteCodexAppServerConnection {
        override val isRunning = true
        val writes = mutableListOf<String>()
        private lateinit var onStdoutLine: suspend (String) -> Unit

        override suspend fun start(
            onStdoutLine: suspend (String) -> Unit,
            onStderrLine: suspend (String) -> Unit,
            onExit: suspend (Int?) -> Unit,
        ) {
            this.onStdoutLine = onStdoutLine
        }

        override suspend fun writeLine(line: String) {
            writes += line
            if (line.contains("\"method\":\"initialize\"")) {
                onStdoutLine("""{"jsonrpc":"2.0","id":1,"result":{}}""")
            }
        }

        override suspend fun close() = Unit
    }
}
