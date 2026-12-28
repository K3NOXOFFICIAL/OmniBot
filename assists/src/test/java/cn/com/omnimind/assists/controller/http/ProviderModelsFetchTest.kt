package cn.com.omnimind.assists.controller.http

import java.util.concurrent.TimeUnit
import kotlinx.coroutines.runBlocking
import okhttp3.mockwebserver.Dispatcher
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.mockwebserver.RecordedRequest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ProviderModelsFetchTest {
    private fun entry(i: Int) = """{"id":"vendor${i % 40}/Model-$i","object":"model","owned_by":"vendor${i % 40}",""" +
        """"type":"chat","subtype":"text","context_length":128000,"capabilities":{"tool_calling":true,"vision":false},""" +
        """"description":"${"x".repeat(400)}"}"""

    private fun page(ids: IntRange, more: Boolean = false) =
        """{"object":"list","data":[${ids.joinToString(",", transform = ::entry)}],"has_more":$more,"last_id":"${ids.last}"}"""

    private fun serve(handler: (RecordedRequest) -> MockResponse, block: suspend (String) -> Unit) {
        MockWebServer().use { server ->
            server.dispatcher = object : Dispatcher() {
                override fun dispatch(request: RecordedRequest) = handler(request)
            }
            server.start()
            runBlocking { block(server.url("/v1").toString()) }
        }
    }

    @Test
    fun `one slow response with 10000 entries arrives completely`() = serve({
        MockResponse().setBody(page(0..9_999)).setHeadersDelay(15, TimeUnit.SECONDS)
    }) { base ->
        val started = System.nanoTime()
        val models = HttpController.fetchProviderModels(base, "k")
        println("TIMING fetch+parse 10000: ${(System.nanoTime() - started) / 1_000_000 - 15_000} ms")
        assertEquals(10_000, models.size)
    }

    @Test
    fun `cursor pages are followed to the end`() = serve({ request ->
        val after = request.requestUrl!!.queryParameter("after")?.toInt() ?: -1
        val last = minOf(after + 147, 9_999)
        MockResponse().setBody(page(after + 1..last, more = last < 9_999))
    }) { base ->
        assertEquals(10_000, HttpController.fetchProviderModels(base, "k").size)
    }

    @Test
    fun `server that ignores the cursor ends the loop`() = serve({
        MockResponse().setBody(page(0..9, more = true))
    }) { base -> assertEquals(10, HttpController.fetchProviderModels(base, "k").size) }

    @Test
    fun `a response that is no model list is an error`() = serve({
        MockResponse().setBody("<html>login</html>")
    }) { base ->
        val error = runCatching { HttpController.fetchProviderModels(base, "k") }.exceptionOrNull()
        assertTrue("$error", error is IllegalStateException)
    }
}
