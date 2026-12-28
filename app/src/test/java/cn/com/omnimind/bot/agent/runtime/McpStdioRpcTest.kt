package cn.com.omnimind.bot.agent.runtime

import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class McpStdioRpcTest {
    private val sent = LinkedBlockingQueue<String>()
    private val rpc = McpStdioRpc { sent.add(it) }
    private val none = JsonObject(emptyMap())

    private fun next(): Pair<String, String> {
        val message = Json.parseToJsonElement(checkNotNull(sent.poll(5, TimeUnit.SECONDS))).jsonObject
        return message.getValue("method").jsonPrimitive.content to message.getValue("id").jsonPrimitive.content
    }

    @Test
    fun `two requests overlap and answers may arrive in any order`() = runBlocking {
        withTimeout(10_000) {
            val first = async(kotlinx.coroutines.Dispatchers.Default) { rpc.request("a", none, 5_000) }
            val second = async(kotlinx.coroutines.Dispatchers.Default) { rpc.request("b", none, 5_000) }
            // Both are on the pipe before the server answered either of them.
            val ids = listOf(next(), next()).toMap()
            rpc.onLine("a log line, not JSON")
            rpc.onLine("""{"jsonrpc":"2.0","id":"${ids["b"]}","result":"B"}""")
            rpc.onLine("""{"jsonrpc":"2.0","id":"${ids["a"]}","result":"A"}""")
            assertEquals("A", first.await().jsonPrimitive.content)
            assertEquals("B", second.await().jsonPrimitive.content)
        }
    }

    @Test
    fun `an error answer and a closed pipe fail only their requests`() = runBlocking {
        withTimeout(10_000) {
            val failing = async(kotlinx.coroutines.Dispatchers.Default) { runCatching { rpc.request("a", none, 5_000) } }
            rpc.onLine("""{"id":"${next().second}","error":{"message":"bad input"}}""")
            assertEquals("bad input", failing.await().exceptionOrNull()?.message)

            val waiting = async(kotlinx.coroutines.Dispatchers.Default) { runCatching { rpc.request("b", none, 5_000) } }
            next()
            rpc.close("server exited")
            assertEquals("server exited", waiting.await().exceptionOrNull()?.message)
            assertTrue(runCatching { rpc.request("c", none, 5_000) }.exceptionOrNull()!!.message!!.startsWith("server exited"))
        }
    }

    @Test
    fun `a server that answers one by one does not time out the waiting requests`() = runBlocking {
        withTimeout(10_000) {
            val calls = List(4) { async(kotlinx.coroutines.Dispatchers.Default) { rpc.request("c$it", none, 400) } }
            // Each answer takes 250 ms, so the last one comes after about 1000 ms.
            repeat(4) {
                val id = next().second
                kotlinx.coroutines.delay(250)
                rpc.onLine("""{"id":"$id","result":"ok"}""")
            }
            calls.forEach { assertEquals("ok", it.await().jsonPrimitive.content) }
            assertTrue(runCatching { rpc.request("silent", none, 100) }.exceptionOrNull() is java.util.concurrent.TimeoutException)
        }
    }
}
