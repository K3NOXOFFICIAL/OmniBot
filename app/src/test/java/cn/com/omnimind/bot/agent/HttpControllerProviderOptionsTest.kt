package cn.com.omnimind.bot.agent

import cn.com.omnimind.assists.controller.http.HttpController
import cn.com.omnimind.baselib.llm.ChatCompletionMessage
import cn.com.omnimind.baselib.llm.ChatCompletionRequest
import cn.com.omnimind.baselib.llm.ModelSceneRegistry
import cn.com.omnimind.baselib.llm.ProviderRequestOptions
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.sse.EventSourceListener
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Test
import java.util.concurrent.TimeUnit
import kotlin.coroutines.intrinsics.suspendCoroutineUninterceptedOrReturn

/** Pins that every send path puts the provider's extra body on the wire. */
class HttpControllerProviderOptionsTest {
    private val request = ChatCompletionRequest(
        model = "fixture", messages = listOf(ChatCompletionMessage("user", JsonPrimitive("hi")))
    )
    private val listener = object : EventSourceListener() {}

    private fun resolved(apiBase: String, protocol: String, options: ProviderRequestOptions): Any =
        Class.forName("${HttpController::class.java.name}\$ResolvedSceneRequest").declaredConstructors
            .single { it.parameterCount == 20 }.apply { isAccessible = true }
            .newInstance(
                "fixture", "fixture", null, ModelSceneRegistry.SceneTransport.OPENAI_COMPATIBLE,
                ModelSceneRegistry.ResponseParser.TEXT_CONTENT, apiBase, "dummy",
                emptyMap<String, String>(), "p", "P", "custom", true, false, false, true, null,
                protocol, "chat_completions", null, options,
            )

    private fun send(name: String, vararg args: Any) = runBlocking<Unit> {
        val method = HttpController::class.java.declaredMethods.single {
            it.name == name && it.parameterCount == args.size + 1 &&
                (name != "postOpenAIChatCompletionsStreamRequest" ||
                    it.parameterTypes[1] == JsonObject::class.java)
        }.apply { isAccessible = true }
        suspendCoroutineUninterceptedOrReturn<Any?> { method.invoke(HttpController, *args, it) }
    }

    private fun bodies(protocol: String, options: ProviderRequestOptions): List<JsonObject> =
        MockWebServer().use { server ->
            val route = resolved(server.url("/v1").toString(), protocol, options)
            val payload = Json.parseToJsonElement(
                """{"model":"fixture","messages":[{"role":"user","content":"hi"}]}"""
            ).jsonObject
            listOf<() -> Unit>(
                { send("postOpenAIStreamRequestAsFlow", request, route, listener) },
                { send("postOpenAIChatCompletionsStreamRequest", route, payload, listener, false) },
                { send("postSceneChatCompletionInternal", route, request, false) },
            ).map { call ->
                server.enqueue(MockResponse().setResponseCode(400).setBody("{}"))
                // Request logging after the response needs an Android context.
                runCatching(call)
                val recorded = server.takeRequest(10, TimeUnit.SECONDS)
                assertNotNull("no request sent", recorded)
                Json.parseToJsonElement(recorded!!.body.readUtf8()).jsonObject
            }
        }

    @Test
    fun `all send paths add only the extra body`() {
        val options = ProviderRequestOptions(extraBody = """{"vendor_flag":{"x":1}}""")
        for (protocol in listOf("openai_compatible", "anthropic")) {
            val plain = bodies(protocol, ProviderRequestOptions())
            val tuned = bodies(protocol, options)
            plain.zip(tuned).forEach { (before, after) ->
                assertEquals(setOf("vendor_flag"), after.keys - before.keys)
                assertEquals(before, JsonObject(after - "vendor_flag"))
            }
        }
    }
}
