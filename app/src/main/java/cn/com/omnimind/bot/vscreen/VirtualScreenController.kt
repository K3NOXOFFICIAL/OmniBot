package cn.com.omnimind.bot.vscreen

import cn.com.omnimind.baselib.vscreen.VirtualScreenAvailability
import cn.com.omnimind.baselib.vscreen.VirtualScreenElement
import cn.com.omnimind.baselib.vscreen.VirtualScreenEngine
import cn.com.omnimind.baselib.vscreen.VirtualScreenException
import cn.com.omnimind.baselib.vscreen.VirtualScreenImage
import cn.com.omnimind.baselib.vscreen.VirtualScreenInfo
import cn.com.omnimind.baselib.vscreen.VirtualScreenKey
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Job
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** The agent session that uses the display. [name] is shown to the user. */
data class VirtualScreenOwner(val id: String, val name: String)

/** What an agent sees after an action. */
class VirtualScreenView(
    val packageName: String?,
    val elements: List<VirtualScreenElement>,
    val image: VirtualScreenImage?,
)

/**
 * Everything an agent may do. Tools and MCP get this type only, so no agent path
 * can enable the feature, edit the blocked list or hand control back.
 */
interface VirtualScreenAgentAccess {
    /** Whether the tools are offered now. Asks the engine only while the feature is on. */
    suspend fun isOffered(): Boolean
    suspend fun open(owner: VirtualScreenOwner, packageName: String): VirtualScreenView
    suspend fun look(owner: VirtualScreenOwner, image: Boolean): VirtualScreenView
    suspend fun tap(owner: VirtualScreenOwner, index: Int?, x: Int?, y: Int?, long: Boolean): VirtualScreenView
    suspend fun swipe(owner: VirtualScreenOwner, fromX: Int, fromY: Int, toX: Int, toY: Int): VirtualScreenView
    suspend fun swipe(owner: VirtualScreenOwner, direction: String): VirtualScreenView
    suspend fun type(owner: VirtualScreenOwner, text: String, index: Int?, submit: Boolean): VirtualScreenView
    suspend fun key(owner: VirtualScreenOwner, key: VirtualScreenKey): VirtualScreenView
    suspend fun close(owner: VirtualScreenOwner)
}

data class VirtualScreenState(
    val enabled: Boolean = false,
    val availability: VirtualScreenAvailability =
        VirtualScreenAvailability(false, VirtualScreenException.UNAVAILABLE, ""),
    val info: VirtualScreenInfo? = null,
    val foregroundPackage: String? = null,
    val owner: VirtualScreenOwner? = null,
    val userControl: Boolean = false,
    val lastAction: String? = null,
    val lastActionAt: Long? = null,
    val blocked: Set<String> = emptySet(),
) {
    val open: Boolean get() = info != null
}

interface VirtualScreenSettings {
    var enabled: Boolean

    /** The part of the blocked list the user can edit. */
    var blocked: Set<String>

    /** Agent sessions whose display the user stopped. They may not open it again. */
    var stopped: Set<String>
}

/**
 * The only caller of the engine. Owns permission, ownership, user control and
 * blocked apps. Actions run one at a time; stopping or taking control interrupts
 * the running one, and its result is dropped.
 */
class VirtualScreenController(
    private val engine: VirtualScreenEngine,
    private val settings: VirtualScreenSettings,
    private val scope: CoroutineScope,
    /** Apps that are always blocked. */
    val locked: Set<String>,
    private val log: (String) -> Unit,
    private val idleCloseMs: Long = 10 * 60 * 1000L,
    private val settleMs: Long = 600L,
    private val now: () -> Long = System::currentTimeMillis,
) : VirtualScreenAgentAccess {
    private class Session(val owner: VirtualScreenOwner) {
        /** The view the agent's element indexes refer to. */
        @Volatile var view: VirtualScreenView? = null
    }

    private val lock = Any()
    private val actions = Mutex()
    private val mutableState = MutableStateFlow(
        VirtualScreenState(enabled = settings.enabled, blocked = settings.blocked + locked),
    )
    val state: StateFlow<VirtualScreenState> = mutableState

    /** Closes the engine has not answered yet. A new session waits for them. Written with [lock] held. */
    private val closing = MutableStateFlow(0)

    // Guarded by lock.
    private var session: Session? = null
    private var running: Deferred<*>? = null
    private var idle: Job? = null
    private var stopped: Set<String> = settings.stopped
    /** The last close failed, so the engine still has a display without a session. */
    private var leftOpen = false

    // User side

    suspend fun refresh(): VirtualScreenState {
        val availability = try {
            engine.availability()
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            VirtualScreenAvailability(false, VirtualScreenException.FAILED, error.javaClass.simpleName)
        }
        update { it.copy(availability = availability) }
        return state.value
    }

    suspend fun setEnabled(enabled: Boolean): VirtualScreenState {
        settings.enabled = enabled
        synchronized(lock) {
            if (enabled && !state.value.enabled) saveStopped(emptySet())
            update { it.copy(enabled = enabled) }
        }
        if (!enabled) closeSession(null, "disabled")
        return refresh()
    }

    fun setBlocked(packageNames: Collection<String>): VirtualScreenState {
        val editable = packageNames.map(String::trim).filter(String::isNotEmpty).toSet() - locked
        settings.blocked = editable
        update { it.copy(blocked = editable + locked) }
        return state.value
    }

    fun takeControl(): VirtualScreenState {
        synchronized(lock) {
            requireOpen()
            update { it.copy(userControl = true) }
            running?.cancel()
        }
        touch("take_control")
        return state.value
    }

    fun handBack(): VirtualScreenState {
        synchronized(lock) {
            requireOpen()
            session?.view = null
            update { it.copy(userControl = false) }
        }
        touch("hand_back")
        return state.value
    }

    /** The user's stop. The agent session that had the display may not open it again. */
    suspend fun stop(): VirtualScreenState {
        closeSession(null, "stop", byUser = true)
        return state.value
    }

    /** The user wrote to [sessionId] in the app's own chat, so it may open the display again. */
    fun onUserPrompt(sessionId: String) {
        synchronized(lock) { if (sessionId in stopped) saveStopped(stopped - sessionId) }
    }

    /** Call with [lock] held. */
    private fun saveStopped(ownerIds: Set<String>) {
        stopped = ownerIds
        settings.stopped = ownerIds
    }

    /** Closes the display when [ownerId] owns it, for example because its agent session ended. */
    suspend fun closeOwner(ownerId: String) {
        val current = synchronized(lock) { session?.takeIf { it.owner.id == ownerId } } ?: return
        closeSession(current, "session_closed")
    }

    suspend fun captureForUser(maxSide: Int): VirtualScreenImage = actions.withLock {
        requireOpen()
        engineCall {
            requireVisibleAllowed()
            val image = engine.capture(maxSide)
            requireVisibleAllowed()
            image
        }
    }

    suspend fun userTap(x: Int, y: Int, long: Boolean) = userAction("user_tap") {
        requireInside(x, y)
        engine.tap(x, y, if (long) LONG_PRESS_MS else 0)
    }

    suspend fun userSwipe(fromX: Int, fromY: Int, toX: Int, toY: Int, durationMs: Long) = userAction("user_swipe") {
        requireInside(fromX, fromY)
        requireInside(toX, toY)
        engine.swipe(fromX, fromY, toX, toY, durationMs.coerceIn(50, 5_000))
    }

    suspend fun userText(text: String) = userAction("user_text") { engine.text(text) }

    suspend fun userKey(key: VirtualScreenKey) = userAction("user_key") { engine.key(key) }

    private suspend fun userAction(name: String, block: suspend () -> Unit) {
        actions.withLock {
            requireOpen()
            if (!state.value.userControl) throw failure(VirtualScreenException.INVALID, "Take control first")
            touch(name)
            engineCall { block() }
            val front = engineCall { engine.foregroundPackage() }
            update { if (it.open) it.copy(foregroundPackage = front) else it }
        }
    }

    // Agent side

    override suspend fun isOffered(): Boolean = state.value.enabled && refresh().let {
        it.enabled && it.availability.available
    }

    override suspend fun open(owner: VirtualScreenOwner, packageName: String): VirtualScreenView {
        if (!PACKAGE_NAME.matches(packageName)) {
            throw failure(VirtualScreenException.INVALID, "package must be an Android package name")
        }
        return agentAction(owner, "open", packageName, create = true) { current ->
            // Opening another app is the way out of a blocked one, so only the target is checked first.
            requireAllowed(packageName)
            val created = !state.value.open
            try {
                if (created) {
                    val availability = engine.availability()
                    if (!availability.available) {
                        throw failure(VirtualScreenException.UNAVAILABLE, availability.message)
                    }
                    val info = engine.open()
                    publish(current) { it.copy(info = info) }
                }
                engine.launch(packageName)
                delay(settleMs)
                observe(current, image = false, opening = true)
            } catch (error: Throwable) {
                // A display that never showed the app is of no use to anyone. One that an
                // interrupted open left behind has no owner and no notification.
                val unknown = !state.value.open
                if (created && (unknown || error !is CancellationException && !isBlocked(error))) {
                    withContext(NonCancellable) { discard(current) }
                }
                throw error
            }
        }
    }

    override suspend fun look(owner: VirtualScreenOwner, image: Boolean) =
        agentAction(owner, "look") { observe(it, image) }

    override suspend fun tap(owner: VirtualScreenOwner, index: Int?, x: Int?, y: Int?, long: Boolean) =
        agentAction(owner, "tap") { current ->
            val front = requireVisibleAllowed()
            val (tapX, tapY) = when {
                index != null -> center(current, index, front)
                x != null && y != null -> x to y
                else -> throw failure(VirtualScreenException.INVALID, "index or x and y are required")
            }
            requireInside(tapX, tapY)
            engine.tap(tapX, tapY, if (long) LONG_PRESS_MS else 0)
            settleAndObserve(current)
        }

    override suspend fun swipe(owner: VirtualScreenOwner, fromX: Int, fromY: Int, toX: Int, toY: Int) =
        agentAction(owner, "swipe") { current ->
            requireVisibleAllowed()
            requireInside(fromX, fromY)
            requireInside(toX, toY)
            engine.swipe(fromX, fromY, toX, toY)
            settleAndObserve(current)
        }

    /** [direction] is where the finger moves: `up` shows what is further down. */
    override suspend fun swipe(owner: VirtualScreenOwner, direction: String): VirtualScreenView {
        val info = state.value.info ?: throw notOpen()
        val (midX, midY) = info.width / 2 to info.height / 2
        val (farX, farY) = info.width * 3 / 4 to info.height * 3 / 4
        val (nearX, nearY) = info.width / 4 to info.height / 4
        return when (direction) {
            "up" -> swipe(owner, midX, farY, midX, nearY)
            "down" -> swipe(owner, midX, nearY, midX, farY)
            "left" -> swipe(owner, farX, midY, nearX, midY)
            "right" -> swipe(owner, nearX, midY, farX, midY)
            else -> throw failure(VirtualScreenException.INVALID, "direction must be up, down, left or right")
        }
    }

    override suspend fun type(owner: VirtualScreenOwner, text: String, index: Int?, submit: Boolean) =
        agentAction(owner, "type") { current ->
            val front = requireVisibleAllowed()
            if (index != null) {
                val (x, y) = center(current, index, front)
                engine.tap(x, y)
                delay(settleMs)
                requireVisibleAllowed()
            }
            engine.text(text)
            if (submit) {
                requireVisibleAllowed()
                engine.key(VirtualScreenKey.ENTER)
            }
            settleAndObserve(current)
        }

    override suspend fun key(owner: VirtualScreenOwner, key: VirtualScreenKey) =
        agentAction(owner, "key") { current ->
            // RECENTS only changes the app in front, so it is a way out of a blocked one.
            if (key != VirtualScreenKey.RECENTS) requireVisibleAllowed()
            engine.key(key)
            settleAndObserve(current)
        }

    override suspend fun close(owner: VirtualScreenOwner) {
        val current = synchronized(lock) { requireAgent(owner, create = false) }
        closeSession(current, "close")
        if (synchronized(lock) { leftOpen }) throw stillOpen()
    }

    // Shared

    private suspend fun <T> agentAction(
        owner: VirtualScreenOwner,
        name: String,
        packageName: String? = null,
        create: Boolean = false,
        block: suspend (Session) -> T,
    ): T {
        // Refuse a second session or a user in control before waiting for the running action.
        synchronized(lock) { requireAgent(owner, create = false, allowMissing = create) }
        return actions.withLock {
            val current = agentSession(owner, create)
            touch(name, packageName)
            try {
                val result = engineCall {
                    coroutineScope {
                        val job = async { block(current) }
                        synchronized(lock) {
                            running = job
                            if (session !== current || state.value.userControl) job.cancel()
                        }
                        job.await()
                    }
                }
                synchronized(lock) { requireCurrent(current) }
                result
            } catch (error: CancellationException) {
                currentCoroutineContext().ensureActive()
                synchronized(lock) { requireCurrent(current) }
                // The caller was not cancelled, so it must not see a cancellation.
                throw failure(VirtualScreenException.FAILED, "The virtual screen action was interrupted")
            } catch (error: VirtualScreenException) {
                // Also for protected pages, which the engine reports. A blocked target needs no way out.
                if (!isBlocked(error) || packageName in state.value.blocked) throw error
                throw failure(error.code, "${error.message} $WAY_OUT")
            } finally {
                synchronized(lock) {
                    running = null
                    // An open that failed before a display existed must not keep the owner.
                    if (session === current && !state.value.open) {
                        session = null
                        update { it.copy(owner = null) }
                    }
                }
            }
        }
    }

    /** The session of [owner]. A new one waits until the engine closed the display of the last one, also one left open. */
    private suspend fun agentSession(owner: VirtualScreenOwner, create: Boolean): Session {
        while (true) {
            val retry = synchronized(lock) {
                val leftover = create && leftOpen && closing.value == 0
                if (!leftover && (!create || closing.value == 0)) return requireAgent(owner, create)
                if (leftover) {
                    requireAgent(owner, create = false, allowMissing = true)
                    beginClose()
                }
                leftover
            }
            if (!retry) {
                closing.first { it == 0 }
            } else if (!withContext(NonCancellable) { finishClose() }) {
                throw stillOpen()
            }
        }
    }

    /** A display that is closing still shows as open, but takes no more actions. */
    private fun requireOpen() = synchronized(lock) { if (session == null || !state.value.open) throw notOpen() }

    /** Call with [lock] held. */
    private fun requireAgent(owner: VirtualScreenOwner, create: Boolean, allowMissing: Boolean = false): Session {
        if (!state.value.enabled) throw failure(VirtualScreenException.DISABLED, "The virtual screen is turned off")
        if ((create || allowMissing) && owner.id in stopped) {
            throw failure(
                VirtualScreenException.USER_CONTROL,
                "The user stopped the virtual screen. Do not open it again unless the user asks for it",
            )
        }
        val current = session
        if (current != null && current.owner.id != owner.id) {
            throw failure(VirtualScreenException.IN_USE, "Another agent session uses the virtual screen")
        }
        if (current == null) {
            if (allowMissing) return Session(owner)
            if (!create) throw notOpen()
            return Session(owner).also { created ->
                session = created
                update { it.copy(owner = owner, userControl = false) }
            }
        }
        requireAgentControl()
        return current
    }

    /** Call with [lock] held. Drops the result of an action that was stopped or overtaken. */
    private fun requireCurrent(current: Session) {
        if (session !== current) throw notOpen()
        requireAgentControl()
    }

    private fun requireAgentControl() {
        if (state.value.userControl) {
            throw failure(VirtualScreenException.USER_CONTROL, "The user controls the virtual screen. Wait for the user")
        }
    }

    /** Every visible app must be allowed, not only the one in front, which is returned. */
    private suspend fun requireVisibleAllowed(): String =
        visibleFront() ?: throw failure(VirtualScreenException.FAILED, "No app is visible. Open one first")

    /** The app in front, or null while the screen is unknown. Fails when any visible app is blocked. */
    private suspend fun visibleFront(): String? {
        val visible = engine.visiblePackages()
        val front = engine.foregroundPackage()
        (listOfNotNull(front) + visible).forEach { packageName ->
            if (packageName in state.value.blocked) {
                throw failure(VirtualScreenException.BLOCKED_APP, "The user blocked an app on the screen: $packageName")
            }
        }
        return front.takeIf { visible.isNotEmpty() }
    }

    private fun requireAllowed(packageName: String?) {
        if (packageName != null && packageName in state.value.blocked) {
            throw failure(VirtualScreenException.BLOCKED_APP, "The user blocked this app: $packageName")
        }
    }

    private suspend fun settleAndObserve(current: Session): VirtualScreenView {
        delay(settleMs)
        return observe(current, image = false)
    }

    /**
     * Reads the screen between two checks of the visible apps. While [opening], an app
     * that is not visible yet is no error, but shows nothing.
     */
    private suspend fun observe(current: Session, image: Boolean, opening: Boolean = false): VirtualScreenView {
        suspend fun check(): String? {
            engine.foregroundPackage().let { front -> publish(current) { it.copy(foregroundPackage = front) } }
            return if (opening) visibleFront() else requireVisibleAllowed()
        }
        val empty = VirtualScreenView(null, emptyList(), null)
        val view = if (check() == null) empty else {
            val elements = engine.elements()
            val picture = if (image) engine.capture() else null
            check()?.let { VirtualScreenView(it, elements, picture) } ?: empty
        }
        current.view = view
        return view
    }

    private fun center(current: Session, index: Int, front: String): Pair<Int, Int> {
        val view = current.view?.takeIf { it.packageName == front }
            ?: throw failure(VirtualScreenException.INVALID, "The screen changed. Look again before using an index")
        val element = view.elements.getOrNull(index)
            ?: throw failure(VirtualScreenException.INVALID, "No element has index $index")
        return (element.left + element.right) / 2 to (element.top + element.bottom) / 2
    }

    private fun requireInside(x: Int, y: Int) {
        val info = state.value.info ?: throw notOpen()
        if (x !in 0 until info.width || y !in 0 until info.height) {
            throw failure(VirtualScreenException.INVALID, "The point is outside ${info.width}x${info.height}")
        }
    }

    /** Keeps [VirtualScreenException]; other messages may hold typed text and are dropped. */
    private suspend fun <T> engineCall(block: suspend () -> T): T {
        val current = synchronized(lock) { session }
        return try {
            block()
        } catch (error: CancellationException) {
            throw error
        } catch (error: VirtualScreenException) {
            if (error.code == VirtualScreenException.NOT_OPEN && loseDisplay(current)) {
                throw failure(VirtualScreenException.NOT_OPEN, "The virtual screen was lost. Open the app again")
            }
            throw error
        } catch (error: Exception) {
            throw failure(VirtualScreenException.FAILED, "The virtual screen action failed (${error.javaClass.simpleName})")
        }
    }

    /**
     * The engine has no display although [current] shows one, for example after Shizuku
     * restarted. Ends the session, so that the next open creates a new display.
     */
    private fun loseDisplay(current: Session?): Boolean = synchronized(lock) {
        if (current == null || session !== current || !state.value.open) return false
        endSession()
        showClosed()
        log("lost")
        true
    }

    /** Ends [expected], or any session when null. Never waits for a stuck action before closing. */
    private suspend fun closeSession(
        expected: Session?,
        reason: String,
        byUser: Boolean = false,
    ) = withContext(NonCancellable) {
        synchronized(lock) {
            if (expected != null && session !== expected) return@withContext
            // The state also names the owner of a display that an earlier close left open.
            if (byUser) state.value.owner?.let { saveStopped(stopped + it.id) }
            beginClose()
            running?.cancel()
        }
        log(reason)
        finishClose()
        // An action that ignored the interrupt may have opened the display again or kept it from closing.
        actions.withLock {
            if (synchronized(lock) { (session == null).also { if (it) beginClose() } }) finishClose()
        }
    }

    /** Runs inside the action that created the display. */
    private suspend fun discard(current: Session) {
        synchronized(lock) { if (session === current) beginClose() else return }
        finishClose()
    }

    /** Call with [lock] held. The state stays open until [finishClose]. */
    private fun beginClose() {
        closing.value += 1
        endSession()
    }

    /** Whether the display is gone. Otherwise the state stays open for the next stop or open to try again. */
    private suspend fun finishClose(): Boolean {
        var closed = true
        try {
            closed = closeEngine()
        } finally {
            synchronized(lock) {
                leftOpen = !closed
                if (closed) showClosed()
                closing.value -= 1
            }
        }
        return closed
    }

    private suspend fun closeEngine(): Boolean = try {
        engine.close()
        true
    } catch (error: Exception) {
        log("close failed: ${error.javaClass.simpleName}")
        // The engine reports a display it could not close with this code only.
        (error as? VirtualScreenException)?.code != VirtualScreenException.FAILED
    }

    /** Call with [lock] held. */
    private fun endSession() {
        session = null
        idle?.cancel()
        idle = null
    }

    private fun showClosed() {
        update { it.copy(info = null, foregroundPackage = null, owner = null, userControl = false) }
    }

    private fun touch(action: String, packageName: String? = null) {
        log(listOfNotNull(action, packageName ?: state.value.foregroundPackage).joinToString(" "))
        synchronized(lock) {
            val current = session ?: return
            update { it.copy(lastAction = action, lastActionAt = now()) }
            idle?.cancel()
            idle = scope.launch {
                delay(idleCloseMs)
                // Closing cancels this timer, so the close must not run inside it.
                scope.launch { closeSession(current, "idle") }
            }
        }
    }

    private fun publish(current: Session, change: (VirtualScreenState) -> VirtualScreenState) {
        synchronized(lock) { if (session === current) update(change) else throw notOpen() }
    }

    private fun update(change: (VirtualScreenState) -> VirtualScreenState) {
        synchronized(lock) { mutableState.value = change(mutableState.value) }
    }

    private fun isBlocked(error: Throwable) =
        error is VirtualScreenException && error.code == VirtualScreenException.BLOCKED_APP

    private fun notOpen() = failure(VirtualScreenException.NOT_OPEN, "The virtual screen is not open")

    private fun stillOpen() = failure(
        VirtualScreenException.FAILED,
        "The virtual screen could not be closed and is still open. The next vscreen_open or the user's Stop tries again",
    )

    private fun failure(code: String, message: String) = VirtualScreenException(code, message)

    private companion object {
        const val LONG_PRESS_MS = 800L
        const val WAY_OUT = "Open another app with vscreen_open or press RECENTS. BACK does not work here."
        val PACKAGE_NAME = Regex("[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z0-9_]+)+")
    }
}
