package cn.com.omnimind.bot.vscreen

import android.content.ContextWrapper
import cn.com.omnimind.baselib.vscreen.VirtualScreenAvailability
import cn.com.omnimind.baselib.vscreen.VirtualScreenException
import cn.com.omnimind.baselib.vscreen.VirtualScreenInfo
import cn.com.omnimind.baselib.vscreen.VirtualScreenKey
import cn.com.omnimind.bot.mcp.AndroidDeviceMcpServer
import cn.com.omnimind.bot.ui.channel.VirtualScreenChannel
import io.modelcontextprotocol.kotlin.sdk.types.ImageContent
import io.modelcontextprotocol.kotlin.sdk.types.TextContent
import java.util.Locale
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class VirtualScreenToolsTest {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val engine = FakeVirtualScreenEngine()
    private val controller = VirtualScreenController(
        engine, FakeVirtualScreenSettings(enabled = true), scope, setOf(LOCKED), {}, settleMs = 1,
    )
    private val owner = VirtualScreenOwner("session-1", "Omnibot")
    private val sessions = VirtualScreenMcpSessions()
    private val key = sessions.issue("Codex").also { sessions.bind(it, "session-1") }
    private val locale = Locale.getDefault()

    @After fun tearDown() {
        scope.cancel()
        Locale.setDefault(locale)
    }

    private suspend fun call(name: String, vararg args: Pair<String, JsonPrimitive>, key: String = this.key) =
        AndroidDeviceMcpServer.callVirtualScreen(controller, key, name, JsonObject(mapOf(*args)), sessions)

    private suspend fun open(key: String) = call("vscreen_open", "package" to JsonPrimitive(APP), key = key)
        .let { (it.content.first() as TextContent).text.orEmpty().takeIf { _ -> it.isError == true } }

    @Test fun `the MCP tool list follows the switch and the session key`() = runBlocking {
        val names = setOf("vscreen_open", "vscreen_look", "vscreen_tap", "vscreen_swipe", "vscreen_type", "vscreen_key", "vscreen_close")
        assertEquals(names, AndroidDeviceMcpServer.virtualScreenTools(controller, key, sessions).map { it.name }.toSet())
        assertTrue(AndroidDeviceMcpServer.virtualScreenTools(controller, null, sessions).isEmpty())
        controller.setEnabled(false)
        assertTrue(AndroidDeviceMcpServer.virtualScreenTools(controller, key, sessions).isEmpty())
        assertTrue(AndroidDeviceMcpServer.publicToolNames.none { it.startsWith("vscreen_") })
    }

    @Test fun `only an issued key names a session and it ends with the session`() {
        assertEquals("X-OmniBot-Agent-Session", VirtualScreens.MCP_SESSION_HEADER)
        val sessions = VirtualScreenMcpSessions()
        val key = sessions.issue("Codex")
        assertNull(sessions.owner(null))
        assertNull(sessions.owner("guess"))
        assertFalse(sessions.isIssued("guess"))
        // Listed while the session starts, but nobody owns it yet.
        assertTrue(sessions.isIssued(key))
        assertNull(sessions.owner(key))
        sessions.bind(key, "session-1")
        assertEquals(VirtualScreenOwner("session-1", "Codex"), sessions.owner(key))
        assertNull(sessions.owner("session-1"))
        sessions.close("session-1")
        assertNull(sessions.owner(key))
        assertFalse(sessions.isIssued(key))
    }

    @Test fun `a connection from before the session has an id works once it is bound`() = runBlocking {
        val early = sessions.issue("Codex")
        assertTrue(open(early)!!.contains("unavailable"))
        assertFalse(engine.isOpen)
        sessions.bind(early, "session-2")
        assertNull(open(early))
        assertEquals(VirtualScreenOwner("session-2", "Codex"), controller.state.value.owner)
    }

    @Test fun `a user stop holds for a new key of the session until the user writes`() = runBlocking {
        assertNull(open(key))
        controller.stop()
        val again = sessions.issue("Codex").also { sessions.bind(it, "session-1") }
        listOf(key, again).forEach { assertTrue(open(it)!!.contains("user stopped")) }
        controller.onUserPrompt("session-1")
        assertNull(open(again))
    }

    @Test fun `an old connection of a closed session is refused`() = runBlocking {
        assertNull(open(key))
        sessions.close("session-1")
        controller.closeOwner("session-1")
        assertTrue(open(key)!!.contains("unavailable"))
        assertFalse(engine.isOpen)
    }

    @Test fun `an MCP call without the session key is refused`() = runBlocking {
        val result = AndroidDeviceMcpServer.modernCallTool(
            ContextWrapper(null), scope, "vscreen_open", mapOf("package" to JsonPrimitive(APP)), virtualScreenKey = null,
        )
        assertEquals(true, result.isError)
        assertTrue((result.content.first() as TextContent).text.orEmpty().contains("Unknown MCP tool"))
    }

    @Test fun `look returns a picture only when asked`() = runBlocking {
        val opened = call("vscreen_open", "package" to JsonPrimitive(APP))
        assertTrue(opened.content.none { it is ImageContent })
        val image = call("vscreen_look", "image" to JsonPrimitive(true)).content.filterIsInstance<ImageContent>().single()
        assertEquals("AQID" to "image/jpeg", image.data to image.mimeType)
        engine.front = BANK
        val blocked = call("vscreen_look", "image" to JsonPrimitive(true))
        assertEquals(true, blocked.isError)
        assertTrue(blocked.content.none { it is ImageContent })
        assertTrue((blocked.content.first() as TextContent).text.orEmpty().contains("blocked_app"))
    }

    @Test fun `keys follow the contract`() {
        val keys = listOf("BACK", "ENTER", "DELETE", "RECENTS")
        assertEquals(keys, keys.map { VirtualScreenTools.parseKey(it).name })
        listOf("HOME", "POWER").forEach { key ->
            assertEquals(VirtualScreenException.INVALID, runCatching { VirtualScreenTools.parseKey(key) }
                .exceptionOrNull().let { (it as VirtualScreenException).code })
        }
        assertFalse(VirtualScreenTools.definitions.any { "HOME" in it.properties.toString() })
    }

    @Test fun `permission dialogs of MIUI are locked`() {
        assertTrue("com.lbe.security.miui" in VirtualScreenBlockedApps.locked)
    }

    @Test fun `the page gets size, time and readable text in the chosen language`() {
        val state = VirtualScreenState(
            enabled = true, availability = VirtualScreenAvailability(false, VirtualScreenException.FAILED, "IOException"),
            info = VirtualScreenInfo(7, 1000, 2000, 420), foregroundPackage = APP, owner = owner,
            lastAction = "user_tap", lastActionAt = 1_766_000_000_000, blocked = setOf(BANK, LOCKED),
        )
        fun map(value: VirtualScreenState) = VirtualScreenChannel().stateMap(value, setOf(LOCKED)) { "label $it" }
        Locale.setDefault(Locale.US)
        val english = map(state)
        assertEquals(listOf(true, 1000, 2000), listOf(english["open"], english["width"], english["height"]))
        assertEquals(1_766_000_000_000, english["lastActionAt"])
        assertEquals("Omnibot", english["owner"])
        assertEquals("You tapped", english["lastAction"])
        assertEquals("Could not check whether the virtual screen is available.", english["availabilityMessage"])
        assertEquals(
            listOf(
                mapOf("packageName" to LOCKED, "label" to "label $LOCKED", "locked" to true),
                mapOf("packageName" to BANK, "label" to "label $BANK", "locked" to false),
            ),
            english["blocked"],
        )
        Locale.setDefault(Locale.SIMPLIFIED_CHINESE)
        assertEquals("你点击了屏幕", map(state)["lastAction"])
        assertEquals("无法检查虚拟屏幕是否可用。", map(state)["availabilityMessage"])
        assertNull(map(VirtualScreenState())["width"])
    }

    @Test fun `every action has a readable label`() = runBlocking {
        Locale.setDefault(Locale.US)
        controller.open(owner, APP)
        controller.look(owner, false)
        controller.tap(owner, 0, null, null, false)
        val seen = mutableSetOf<String?>()
        suspend fun step(block: suspend () -> Unit) { block(); seen += controller.state.value.lastAction }
        step { controller.open(owner, APP) }
        step { controller.look(owner, false) }
        step { controller.tap(owner, 0, null, null, false) }
        step { controller.swipe(owner, "up") }
        step { controller.type(owner, "a", null, false) }
        step { controller.key(owner, VirtualScreenKey.BACK) }
        step { controller.takeControl() }
        step { controller.userTap(1, 1, false) }
        step { controller.userSwipe(1, 1, 2, 2, 100) }
        step { controller.userText("a") }
        step { controller.userKey(VirtualScreenKey.RECENTS) }
        step { controller.handBack() }
        assertEquals(12, seen.size)
        seen.forEach { assertTrue("$it", VirtualScreenTools.actionLabel(it!!) != it) }
    }
}
