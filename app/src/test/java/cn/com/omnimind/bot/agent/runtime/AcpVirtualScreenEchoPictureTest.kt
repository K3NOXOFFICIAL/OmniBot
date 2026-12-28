package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.bot.vscreen.VirtualScreenPictures
import org.junit.Assert.assertEquals
import org.junit.Test

class AcpVirtualScreenEchoPictureTest {
    private val saved = "[virtual screen picture not saved]"
    private val picture = "/9j/" + "Ab+/9".repeat(200) + "=="
    private val other = "/9j/" + "Cd+/8".repeat(200) + "=="
    private val pictures = VirtualScreenPictures().apply { remember(picture) }
    private val echo = AcpVirtualScreenEcho(pictures)

    private fun filter(vararg update: Pair<String, Any?>) =
        echo.filter(AcpSessionNotification(sessionId = "s", update = mapOf(*update))).update

    private fun image(data: String) = mapOf("type" to "image", "data" to data, "mimeType" to "image/jpeg")

    @Test fun `a picture handed out over MCP is removed from any update`() {
        val text = mapOf("type" to "text", "text" to saved)
        assertEquals(text, filter("sessionUpdate" to "agent_message_chunk", "content" to image(picture))["content"])
        val update = filter(
            "sessionUpdate" to "tool_call_update", "toolCallId" to "1", "title" to "Working",
            "content" to listOf(mapOf("type" to "content", "content" to image(picture))),
            "rawOutput" to mapOf(
                "json" to """{"data":"${picture.replace("/", "\\/")}"}""",
                "url" to "data:image/jpeg;base64,$picture",
                "bare" to picture.trimEnd('='),
            ),
        )
        assertEquals(listOf(mapOf("type" to "content", "content" to text)), update["content"])
        assertEquals(
            mapOf("json" to """{"data":"$saved"}""", "url" to "data:image/jpeg;base64,$saved", "bare" to saved),
            update["rawOutput"],
        )
    }

    @Test fun `other pictures stay and old hashes are dropped`() {
        assertEquals(image(other), filter("sessionUpdate" to "agent_message_chunk", "content" to image(other))["content"])
        repeat(256) { pictures.remember("picture $it") }
        assertEquals(picture, pictures.replaceIn(picture, saved))
    }
}
