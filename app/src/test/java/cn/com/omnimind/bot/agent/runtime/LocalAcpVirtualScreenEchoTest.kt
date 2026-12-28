@file:OptIn(com.agentclientprotocol.annotations.UnstableApi::class)

package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.bot.agent.AgentScheduleToolBridge
import cn.com.omnimind.bot.vscreen.VirtualScreenTools
import com.agentclientprotocol.client.ClientOperationsFactory
import com.agentclientprotocol.common.ClientSessionOperations
import com.agentclientprotocol.model.AcpCreatedSessionResponse
import com.agentclientprotocol.model.ContentBlock
import com.agentclientprotocol.model.SessionId
import com.agentclientprotocol.model.SessionUpdate
import com.agentclientprotocol.model.ToolCallContent
import com.agentclientprotocol.model.ToolCallId
import com.rk.terminal.runtime.TerminalDistribution
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.mockito.Mockito.mock

/** An external agent echoes MCP results; what the runtime emits is saved and sent to web chat. */
class LocalAcpVirtualScreenEchoTest {
    @get:Rule val folder = TemporaryFolder()

    private val saved = "[virtual screen picture not saved]"
    private val picture = "/9j/" + "Ab+/9".repeat(200) + "=="
    private val image = listOf(ToolCallContent.Content(ContentBlock.Image(picture, "image/jpeg")))
    private val savedImage = listOf(mapOf("type" to "content", "content" to mapOf("type" to "text", "text" to saved)))
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Unconfined)
    private val messages = mutableListOf<Map<String, Any?>>()
    private val runtime by lazy {
        val context = acpProfileStoreTestContext(folder.root)
        LocalAcpRuntime(
            context, scope, mock(AgentSessionBindingRepository::class.java), AcpAgentProfileStore(context),
            ownerAgentId = "external-acp",
            currentDistribution = { TerminalDistribution.alpine },
            prepareLaunchEnvironment = { _, _, _ -> PreparedAcpLaunch(emptyMap()) },
            buildHandoffContext = { _, _ -> null },
            scheduleToolBridge = mock(AgentScheduleToolBridge::class.java),
            serverRequestOwners = AcpServerRequestOwnerRegistry(),
            onMessage = { messages += it },
        ).also {
            it.field("connection").set(it, mock(AcpRuntimeConnection::class.java))
            // A replay needs no running prompt and takes the same way out.
            @Suppress("UNCHECKED_CAST")
            (it.field("replayingThreads").get(it) as MutableSet<String>) += listOf("s", "other")
        }
    }

    @After fun stop() = scope.cancel()

    @Test fun `every virtual screen tool loses its picture under its own or a renamed title`() {
        for (name in VirtualScreenTools.definitions.map { it.name }) {
            for (title in listOf(name, "mcp__omnibot__$name", "omnibot_$name", "Tool: omnibot/$name")) {
                assertEquals(title, savedImage, call(title, title, content = image)["content"])
            }
        }
    }

    @Test fun `an agent with its own titles is recognised by the tool name in its input or meta`() {
        val input = json("""{"server":"omnibot","tool":"vscreen_look","arguments":{}}""")
        assertEquals(savedImage, call("a", "Look at the app", content = image, rawInput = input)["content"])
        val meta = json("""{"claudeCode":{"toolName":"mcp__omnibot__vscreen_look"}}""")
        assertEquals(savedImage, call("b", "Look at the app", content = image, meta = meta)["content"])
    }

    @Test fun `an update without a title is matched to its call in the same session only`() {
        call("a", "mcp__omnibot__vscreen_look")
        assertEquals(savedImage, update("a", content = image)["content"])
        assertTrue(update("b", content = image).toString().contains(picture))
        assertTrue(update("a", session = "other", content = image).toString().contains(picture))
    }

    @Test fun `pictures inside raw output and meta are replaced and the rest stays`() {
        call("a", "vscreen_look")
        val result = """{"content":[{"type":"text","text":"3 elements"},{"type":"image","data":"$picture","mimeType":"image/jpeg"}]}"""
        val update = update("a", rawOutput = JsonPrimitive(result), meta = buildJsonObject {
            put("block", json(result))
            put("nested", JsonPrimitive(result).toString())
            put("url", "data:image/jpeg;base64,$picture")
        })
        assertEquals(result.replace(picture, saved), update["rawOutput"])
        val meta = update["_meta"] as Map<*, *>
        assertEquals(
            mapOf("content" to listOf(mapOf("type" to "text", "text" to "3 elements"), mapOf("type" to "text", "text" to saved))),
            meta["block"],
        )
        assertEquals("data:image/jpeg;base64,$saved", meta["url"])
        assertFalse(update.toString().contains("Ab+"))
    }

    @Test fun `pictures of other tools stay untouched`() {
        val output = json("""{"data":"$picture"}""")
        for (title in listOf("browser_use", "Read /workspace/vscreen_look.png", "Read vscreen_shots/a.png")) {
            val update = call(title, title, content = image, rawOutput = output, meta = output)
            assertEquals(mapOf("type" to "image", "data" to picture, "mimeType" to "image/jpeg"),
                ((update["content"] as List<*>).single() as Map<*, *>)["content"])
            assertEquals(mapOf("data" to picture), update["rawOutput"])
            assertEquals(mapOf("data" to picture), update["_meta"])
        }
    }

    private fun json(text: String) = Json.parseToJsonElement(text)

    private fun call(
        id: String, title: String, content: List<ToolCallContent> = emptyList(),
        rawInput: JsonElement? = null, rawOutput: JsonElement? = null, meta: JsonElement? = null,
    ) = emitted("s", SessionUpdate.ToolCall(
        toolCallId = ToolCallId(id), title = title, content = content, rawInput = rawInput, rawOutput = rawOutput, _meta = meta,
    ))

    private fun update(
        id: String, session: String = "s", content: List<ToolCallContent>? = null,
        rawOutput: JsonElement? = null, meta: JsonElement? = null,
    ) = emitted(session, SessionUpdate.ToolCallUpdate(
        toolCallId = ToolCallId(id), content = content, rawOutput = rawOutput, _meta = meta,
    ))

    private fun emitted(session: String, update: SessionUpdate): Map<*, *> = runBlocking {
        messages.clear()
        operations(session).notify(update, null)
        (messages.single { it["method"] == "session/update" }["params"] as Map<*, *>)["update"] as Map<*, *>
    }

    private fun operations(sessionId: String): ClientSessionOperations = runBlocking {
        val factory = LocalAcpRuntime::class.java.getDeclaredMethod("operationsFactory").run {
            isAccessible = true
            invoke(runtime) as ClientOperationsFactory
        }
        factory.createClientOperations(SessionId(sessionId), mock(AcpCreatedSessionResponse::class.java))
    }

    private fun LocalAcpRuntime.field(name: String) =
        LocalAcpRuntime::class.java.getDeclaredField(name).apply { isAccessible = true }
}
