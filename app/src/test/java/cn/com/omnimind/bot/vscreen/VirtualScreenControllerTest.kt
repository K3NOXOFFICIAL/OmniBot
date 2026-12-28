package cn.com.omnimind.bot.vscreen

import cn.com.omnimind.baselib.vscreen.*
import java.io.File
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.cancel
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

internal const val APP = "com.example.app"
internal const val BANK = "com.example.bank"
internal const val LOCKED = "com.android.settings"

internal class FakeVirtualScreenEngine : VirtualScreenEngine {
    var available = true
    @Volatile var front: String? = null
    /** Visible packages other than [front]. */
    @Volatile var below: Set<String> = emptySet()
    @Volatile var isOpen = false
    val calls = CopyOnWriteArrayList<String>()
    /** Runs inside the named call. */
    val during = mutableMapOf<String, suspend () -> Unit>()

    private suspend fun call(name: String) {
        calls += name
        during[name]?.invoke()
    }

    override suspend fun availability() = VirtualScreenAvailability(available, if (available) "ready" else "unavailable", "Ready")
    override suspend fun open(spec: VirtualScreenSpec): VirtualScreenInfo {
        isOpen = true
        call("open")
        return VirtualScreenInfo(7, 1000, 2000, 420)
    }
    override suspend fun launch(packageName: String) {
        front = packageName
        call("launch")
    }
    override suspend fun tap(x: Int, y: Int, durationMs: Long) = call("tap")
    override suspend fun swipe(fromX: Int, fromY: Int, toX: Int, toY: Int, durationMs: Long) = call("swipe")
    override suspend fun text(value: String) = call("text")
    override suspend fun key(key: VirtualScreenKey) = call("key")
    override suspend fun capture(maxSide: Int, quality: Int): VirtualScreenImage {
        call("capture")
        return VirtualScreenImage(byteArrayOf(1, 2, 3), 500, 1000)
    }
    override suspend fun elements(): List<VirtualScreenElement> {
        call("elements")
        return listOf(VirtualScreenElement(
            "Search", "", "$APP:id/search", "android.widget.EditText", 0, 0, 100, 50,
            clickable = true, editable = true, scrollable = false, checked = null, password = false,
        ))
    }
    override suspend fun foregroundPackage(): String? = front
    override suspend fun visiblePackages(): Set<String> = below + setOfNotNull(front)
    override suspend fun close() {
        call("close")
        isOpen = false
        front = null
    }
}

internal class FakeVirtualScreenSettings(
    override var enabled: Boolean = false,
    override var blocked: Set<String> = setOf(BANK),
    override var stopped: Set<String> = emptySet(),
) : VirtualScreenSettings

class VirtualScreenControllerTest {
    private val engine = FakeVirtualScreenEngine()
    private val settings = FakeVirtualScreenSettings(enabled = true)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val log = CopyOnWriteArrayList<String>()
    private val owner = VirtualScreenOwner("session-1", "Omnibot")
    private val other = VirtualScreenOwner("session-2", "Codex")

    private fun controller(idleCloseMs: Long = 60_000, settings: VirtualScreenSettings = this.settings) =
        VirtualScreenController(engine, settings, scope, setOf(LOCKED), { log += it }, idleCloseMs, settleMs = 1, now = { 1234L })

    private suspend fun assertFails(code: String, block: suspend () -> Unit): VirtualScreenException {
        val error = try {
            block()
            null
        } catch (error: VirtualScreenException) {
            error
        }
        assertEquals(code, error?.code)
        return error!!
    }

    private fun test(block: suspend CoroutineScope.() -> Unit) = runBlocking { withTimeout(10_000, block) }

    @After fun tearDown() = scope.cancel()

    @Test fun `is off by default and then refuses agents`() = test {
        val controller = controller(settings = FakeVirtualScreenSettings())
        assertFalse(controller.state.value.enabled)
        assertFalse(controller.isOffered())
        assertFails(VirtualScreenException.DISABLED) { controller.open(owner, APP) }
        assertTrue(engine.calls.isEmpty())
    }

    @Test fun `is offered only while on and available`() = test {
        val controller = controller()
        assertTrue(controller.isOffered())
        engine.available = false
        assertFalse(controller.isOffered())
        engine.available = true
        controller.setEnabled(false)
        assertFalse(controller.isOffered())
    }

    @Test fun `open returns elements and publishes the display`() = test {
        val controller = controller()
        val view = controller.open(owner, APP)
        assertEquals("Search", view.elements.single().text)
        val state = controller.state.value
        assertEquals(1000 to 2000, state.info?.width to state.info?.height)
        assertEquals(owner, state.owner)
        assertEquals("open" to 1234L, state.lastAction to state.lastActionAt)
    }

    @Test fun `a blocked app is not launched`() = test {
        val controller = controller()
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.open(owner, BANK) }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.open(owner, LOCKED) }
        assertFalse("launch" in engine.calls)
        assertNull(controller.state.value.owner)
    }

    @Test fun `a blocked app in front before an action stops input and capture`() = test {
        val controller = controller()
        controller.open(owner, APP)
        engine.front = BANK
        engine.calls.clear()
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.look(owner, true) }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.tap(owner, null, 1, 1, false) }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.swipe(owner, "up") }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.type(owner, "x", null, true) }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.key(owner, VirtualScreenKey.BACK) }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.captureForUser(500) }
        assertEquals(emptyList<String>(), engine.calls.toList())
        // Another app is the way out.
        assertEquals(APP, controller.open(owner, APP).packageName)
    }

    @Test fun `a blocked app that comes to the front during an action shows nothing`() = test {
        val controller = controller()
        controller.open(owner, APP)
        engine.calls.clear()
        engine.during["tap"] = { engine.front = BANK }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.tap(owner, null, 1, 1, false) }
        assertEquals(listOf("tap"), engine.calls.toList())
        listOf("elements", "capture").forEach { step ->
            engine.front = APP
            engine.during[step] = { engine.front = BANK }
            assertFails(VirtualScreenException.BLOCKED_APP) { controller.look(owner, true) }
            engine.during.remove(step)
        }
        engine.front = APP
        engine.during["capture"] = { engine.front = BANK }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.captureForUser(500) }
    }

    @Test fun `a blocked app that is visible below an allowed one stops input and capture`() = test {
        val controller = controller()
        controller.open(owner, APP)
        engine.below = setOf(BANK)
        engine.calls.clear()
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.look(owner, true) }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.tap(owner, null, 1, 1, false) }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.swipe(owner, "up") }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.type(owner, "x", null, true) }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.key(owner, VirtualScreenKey.BACK) }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.captureForUser(500) }
        assertEquals(emptyList<String>(), engine.calls.toList())
        listOf("elements", "capture").forEach { step ->
            engine.below = emptySet()
            engine.during[step] = { engine.below = setOf(BANK) }
            assertFails(VirtualScreenException.BLOCKED_APP) { controller.look(owner, true) }
            engine.during.remove(step)
        }
    }

    @Test fun `an unknown screen is refused until an allowed app opens`() = test {
        val controller = controller()
        controller.open(owner, APP)
        engine.front = null
        engine.calls.clear()
        assertFails(VirtualScreenException.FAILED) { controller.look(owner, true) }
        assertFails(VirtualScreenException.FAILED) { controller.tap(owner, null, 1, 1, false) }
        assertFails(VirtualScreenException.FAILED) { controller.captureForUser(500) }
        assertEquals(emptyList<String>(), engine.calls.toList())
        // An app that is slow to appear is not an error.
        engine.during["launch"] = { engine.front = null }
        assertTrue(controller.open(owner, APP).elements.isEmpty())
        engine.during.remove("launch")
        assertEquals(APP, controller.open(owner, APP).packageName)
    }

    @Test fun `a blocked or protected screen names the way out and RECENTS works`() = test {
        val controller = controller()
        controller.open(owner, APP)
        engine.during["elements"] = { throw VirtualScreenException(VirtualScreenException.BLOCKED_APP, "Protected page.") }
        val protected = assertFails(VirtualScreenException.BLOCKED_APP) { controller.look(owner, false) }
        engine.during.remove("elements")
        engine.front = BANK
        val blocked = assertFails(VirtualScreenException.BLOCKED_APP) { controller.key(owner, VirtualScreenKey.BACK) }
        listOf(protected, blocked).forEach { assertTrue(it.message!!.contains("press RECENTS. BACK does not work")) }
        engine.during["key"] = { engine.front = APP }
        assertEquals(APP, controller.key(owner, VirtualScreenKey.RECENTS).packageName)
    }

    @Test fun `typing stops when focusing the field opens a blocked app`() = test {
        val controller = controller()
        controller.open(owner, APP)
        engine.during["tap"] = { engine.front = BANK }
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.type(owner, "secret", 0, true) }
        assertFalse("text" in engine.calls)
    }

    @Test fun `locked apps stay blocked whatever the user sends`() = test {
        val controller = controller()
        assertEquals(setOf(LOCKED), controller.setBlocked(emptyList()).blocked)
        assertEquals(setOf(LOCKED, APP), controller.setBlocked(listOf(" $APP ", LOCKED, "")).blocked)
        assertEquals(setOf(APP), settings.blocked)
        assertFails(VirtualScreenException.BLOCKED_APP) { controller.open(owner, LOCKED) }
    }

    @Test fun `agent actions fail while the user has control`() = test {
        val controller = controller()
        controller.open(owner, APP)
        assertFails(VirtualScreenException.INVALID) { controller.userTap(1, 1, false) }
        controller.takeControl()
        engine.calls.clear()
        assertFails(VirtualScreenException.USER_CONTROL) { controller.look(owner, true) }
        assertFails(VirtualScreenException.USER_CONTROL) { controller.tap(owner, null, 1, 1, false) }
        assertFails(VirtualScreenException.USER_CONTROL) { controller.open(owner, APP) }
        assertFails(VirtualScreenException.USER_CONTROL) { controller.close(owner) }
        assertEquals(emptyList<String>(), engine.calls.toList())
        controller.userTap(1, 1, false)
        assertNotNull(controller.captureForUser(500))
        controller.handBack()
        // The user moved the screen, so the old indexes are void.
        assertFails(VirtualScreenException.INVALID) { controller.tap(owner, 0, null, null, false) }
        controller.look(owner, false)
        controller.tap(owner, 0, null, null, false)
    }

    @Test fun `taking control interrupts the running action`() = test {
        val controller = controller()
        controller.open(owner, APP)
        val started = CompletableDeferred<Unit>()
        engine.during["tap"] = { started.complete(Unit); CompletableDeferred<Unit>().await() }
        val action = async { assertFails(VirtualScreenException.USER_CONTROL) { controller.tap(owner, null, 1, 1, false) } }
        started.await()
        controller.takeControl()
        action.await()
        assertTrue(controller.state.value.open)
    }

    @Test fun `an interrupted caller never sees a cancellation`() = test {
        val controller = controller()
        controller.open(owner, APP)
        val started = CompletableDeferred<Unit>()
        val release = CompletableDeferred<Unit>()
        engine.during["tap"] = {
            started.complete(Unit)
            withContext(NonCancellable) { release.await() }
        }
        val action = async { assertFails(VirtualScreenException.FAILED) { controller.tap(owner, null, 1, 1, false) } }
        started.await()
        controller.takeControl()
        controller.handBack()
        release.complete(Unit)
        action.await()
    }

    @Test fun `a second session gets in_use`() = test {
        val controller = controller()
        controller.open(owner, APP)
        assertFails(VirtualScreenException.IN_USE) { controller.open(other, APP) }
        assertFails(VirtualScreenException.IN_USE) { controller.look(other, false) }
        assertFails(VirtualScreenException.IN_USE) { controller.close(other) }
        controller.closeOwner(other.id)
        assertTrue(controller.state.value.open)
    }

    @Test fun `closes after the idle time and may open again`() = test {
        val controller = controller(idleCloseMs = 100)
        controller.open(owner, APP)
        controller.state.first { !it.open }
        while (engine.isOpen) delay(5)
        assertNull(controller.state.value.owner)
        controller.open(owner, APP)
    }

    @Test fun `closes with its session or by the agent and may open again`() = test {
        val controller = controller()
        controller.open(owner, APP)
        controller.closeOwner(owner.id)
        assertFalse(controller.state.value.open || engine.isOpen)
        controller.open(owner, APP)
        controller.close(owner)
        assertFalse(controller.state.value.open || engine.isOpen)
        controller.open(owner, APP)
        assertEquals(emptySet<String>(), settings.stopped)
    }

    @Test fun `stop during an action drops its result`() = test {
        val controller = controller()
        controller.open(owner, APP)
        val started = CompletableDeferred<Unit>()
        val release = CompletableDeferred<Unit>()
        engine.during["elements"] = {
            started.complete(Unit)
            withContext(NonCancellable) { release.await() }
        }
        val action = async { assertFails(VirtualScreenException.NOT_OPEN) { controller.look(owner, true) } }
        started.await()
        val stop = launch { controller.stop() }
        controller.state.first { !it.open }
        release.complete(Unit)
        action.await()
        stop.join()
        assertFalse(engine.isOpen)
    }

    @Test fun `an open that is cancelled halfway leaves no display behind`() = test {
        val controller = controller()
        val started = CompletableDeferred<Unit>()
        engine.during["open"] = { started.complete(Unit); CompletableDeferred<Unit>().await() }
        val open = launch { controller.open(owner, APP) }
        started.await()
        open.cancelAndJoin()
        assertFalse(engine.isOpen)
        assertNull(controller.state.value.owner)
    }

    @Test fun `a display the engine lost is closed and the next open creates a new one`() = test {
        val controller = controller()
        val lost: suspend () -> Unit = { throw VirtualScreenException(VirtualScreenException.NOT_OPEN, "Not open") }
        val calls = mapOf<String, suspend () -> Unit>(
            "tap" to { controller.tap(owner, null, 1, 1, false) },
            "launch" to { controller.open(owner, APP) },
            "capture" to { controller.captureForUser(500) },
        )
        for ((name, call) in calls) {
            controller.open(owner, APP)
            engine.during[name] = lost
            assertFails(VirtualScreenException.NOT_OPEN) { call() }
            engine.during.remove(name)
            assertFalse(name, controller.state.value.open)
            assertNull(name, controller.state.value.owner)
            engine.calls.clear()
            controller.open(other, APP)
            assertTrue(name, "open" in engine.calls)
            controller.close(other)
        }
        assertEquals(emptySet<String>(), settings.stopped)
    }

    @Test fun `a new session waits until the last display is closed`() = test {
        val controller = controller()
        controller.open(owner, APP)
        val started = CompletableDeferred<Unit>()
        val release = CompletableDeferred<Unit>()
        engine.during["close"] = { started.complete(Unit); release.await() }
        val close = launch { controller.closeOwner(owner.id) }
        started.await()
        engine.calls.clear()
        // The engine still has the display, so it is shown, but nothing can use it.
        assertTrue(controller.state.value.open)
        assertFails(VirtualScreenException.NOT_OPEN) { controller.look(owner, false) }
        assertFails(VirtualScreenException.NOT_OPEN) { controller.captureForUser(500) }
        val open = async { controller.open(other, APP) }
        delay(50)
        assertEquals(emptyList<String>(), engine.calls.toList())
        release.complete(Unit)
        close.join()
        assertEquals(APP, open.await().packageName)
        assertTrue(engine.isOpen)
        assertEquals(other, controller.state.value.owner)
    }

    @Test fun `a close that fails still ends as closed`() = test {
        val controller = controller()
        controller.open(owner, APP)
        engine.during["close"] = { error("engine gone") }
        controller.close(owner)
        assertFalse(controller.state.value.open)
    }

    private val stillOpen: suspend () -> Unit =
        { throw VirtualScreenException(VirtualScreenException.FAILED, "A task could not be moved back") }

    @Test fun `a display the engine could not close stays shown and the next stop closes it`() = test {
        val controller = controller()
        controller.open(owner, APP)
        engine.during["close"] = stillOpen
        val failed = controller.stop()
        assertTrue(failed.open)
        assertEquals(owner, failed.owner)
        assertFails(VirtualScreenException.NOT_OPEN) { controller.look(owner, false) }
        assertFails(VirtualScreenException.USER_CONTROL) { controller.open(owner, APP) }
        engine.during.remove("close")
        assertFalse(controller.stop().open)
        assertFalse(engine.isOpen)
        assertNull(controller.state.value.owner)
    }

    @Test fun `a new session closes a display that was left open first`() = test {
        val controller = controller()
        controller.open(owner, APP)
        engine.during["close"] = stillOpen
        assertFails(VirtualScreenException.FAILED) { controller.close(owner) }
        engine.calls.clear()
        assertFails(VirtualScreenException.FAILED) { controller.open(other, APP) }
        assertEquals(listOf("close"), engine.calls.toList())
        assertTrue(controller.state.value.open)
        engine.during.remove("close")
        engine.calls.clear()
        controller.open(other, APP)
        assertEquals(listOf("close", "open", "launch"), engine.calls.take(3))
        assertEquals(other, controller.state.value.owner)
    }

    @Test fun `a stop after a failed close still names the session`() = test {
        val controller = controller()
        controller.open(owner, APP)
        engine.during["close"] = stillOpen
        controller.closeOwner(owner.id)
        engine.during.remove("close")
        controller.stop()
        assertStopped(controller)
    }

    // No reopen after a user stop

    private suspend fun stopped(): VirtualScreenController {
        val controller = controller()
        controller.open(owner, APP)
        controller.stop()
        return controller
    }

    private suspend fun assertStopped(controller: VirtualScreenController) {
        val error = assertFails(VirtualScreenException.USER_CONTROL) { controller.open(owner, APP) }
        assertTrue(error.message!!.contains("user stopped"))
        assertFalse(engine.isOpen)
    }

    @Test fun `stop rule - the stopped session cannot open again but another can`() = test {
        val controller = stopped()
        assertStopped(controller)
        controller.open(other, APP)
        assertFails(VirtualScreenException.USER_CONTROL) { controller.open(owner, APP) }
    }

    @Test fun `stop rule - an open that waits behind the stopped action is refused`() = test {
        val controller = controller()
        controller.open(owner, APP)
        val started = CompletableDeferred<Unit>()
        val release = CompletableDeferred<Unit>()
        engine.during["tap"] = { started.complete(Unit); withContext(NonCancellable) { release.await() } }
        val action = async { assertFails(VirtualScreenException.NOT_OPEN) { controller.tap(owner, null, 1, 1, false) } }
        started.await()
        val waiting = async { assertFails(VirtualScreenException.USER_CONTROL) { controller.open(owner, APP) } }
        delay(50)
        val stop = launch { controller.stop() }
        controller.state.first { !it.open }
        release.complete(Unit)
        action.await(); waiting.await(); stop.join()
        assertFalse(engine.isOpen)
    }

    @Test fun `stop rule - session close, other prompts, enabling again and a restart do not clear it`() = test {
        val controller = stopped()
        controller.closeOwner(owner.id)
        assertStopped(controller)
        controller.onUserPrompt(other.id)
        assertStopped(controller)
        controller.setEnabled(true)
        assertStopped(controller)
        controller.setBlocked(emptyList())
        assertStopped(controller)
        assertStopped(controller())
    }

    @Test fun `stop rule - a prompt from the app chat clears it`() = test {
        val controller = stopped()
        controller.onUserPrompt(owner.id)
        controller.open(owner, APP)
        assertEquals(emptySet<String>(), settings.stopped)
    }

    @Test fun `stop rule - turning the feature off and on clears it`() = test {
        val controller = stopped()
        controller.setEnabled(false)
        assertFails(VirtualScreenException.DISABLED) { controller.open(owner, APP) }
        controller.setEnabled(true)
        controller.open(owner, APP)
    }

    @Test fun `stop rule - only prompts name a session to clear`() = test {
        suspend fun session(method: String, vararg args: Pair<String, Any?>) =
            VirtualScreens.promptedSession(method, mapOf(*args)) { if (it == 5L) "bound" else null }
        assertEquals("s", session("session/prompt", "sessionId" to "s", "conversationId" to 5))
        assertEquals("s", session("turn/start", "threadId" to "s"))
        assertEquals("bound", session("session/prompt", "conversationId" to 5))
        assertNull(session("session/prompt", "conversationId" to 6))
        listOf("session/load", "session/resume", "session/cancel", "session/close", "_session/steering").forEach {
            assertNull(it, session(it, "sessionId" to "s", "conversationId" to 5))
        }
    }

    @Test fun `stop rule - only the app chat channel reports prompts`() {
        val root = File("src/main/java").takeIf(File::exists) ?: File("app/src/main/java")
        val callers = root.walkTopDown().filter { it.extension == "kt" }
            .filter { file -> file.readText().let { "onAppChatCall(" in it || "onUserPrompt(" in it } }
            .map { it.name }.toSet()
        assertEquals(setOf("AgentRuntimeChannel.kt", "VirtualScreens.kt", "VirtualScreenController.kt"), callers)
    }

    @Test fun `typed text never reaches the log or an error`() = test {
        val controller = controller()
        controller.open(owner, APP)
        controller.type(owner, "hunter2", 0, true)
        engine.during["text"] = { error("could not type hunter2") }
        val error = assertFails(VirtualScreenException.FAILED) { controller.type(owner, "hunter2", null, false) }
        assertFalse(error.message!!.contains("hunter2"))
        controller.takeControl()
        assertFails(VirtualScreenException.FAILED) { controller.userText("hunter2") }
        assertTrue(log.contains("type $APP"))
        assertFalse(log.any { "hunter2" in it })
    }
}
