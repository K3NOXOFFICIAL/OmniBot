package cn.com.omnimind.baselib.vscreen

import android.app.UiAutomation
import android.accessibilityservice.AccessibilityServiceInfo
import android.graphics.Rect
import android.hardware.display.VirtualDisplay
import android.os.Bundle
import android.os.HandlerThread
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.util.Log
import android.view.InputDevice
import android.view.KeyCharacterMap
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.Surface
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import cn.com.omnimind.baselib.privileged.PrivilegedProcessRunner
import java.util.UUID
import kotlin.concurrent.thread

/** Owns the virtual display inside the privileged process. Its death releases the display. */
internal class VirtualScreenServer(
    private val runner: PrivilegedProcessRunner,
    private val tasks: VirtualScreenTaskCalls = VirtualScreenPlatform,
    private val closeWaitMs: Long = CLOSE_WAIT_MS,
    private val createDisplay: (String, Int, Int, Int, Surface) -> VirtualDisplay = VirtualScreenPlatform::createDisplay,
) {
    private class Session(
        val display: VirtualDisplay, val frames: VirtualScreenFrames, val worker: HandlerThread, val request: VirtualScreenRequest,
        tasks: VirtualScreenTaskCalls,
    ) {
        val id: Int = display.display.displayId
        var automation: UiAutomation? = null
        val guard = VirtualScreenTaskGuard(id, tasks, SystemClock::sleep) { Log.w(TAG, it) }
    }

    private val gate = VirtualScreenGate(closeWaitMs, runner::cancelAll)
    @Volatile private var session: Session? = null

    fun call(requestJson: String): String {
        val reply = try {
            handle(virtualScreenJson.decodeFromString(VirtualScreenRequest.serializer(), requestJson))
        } catch (error: VirtualScreenException) {
            VirtualScreenReply(errorCode = error.code, message = error.message.orEmpty())
        } catch (error: Exception) {
            // Only the type: a message may quote the request and with it typed text.
            Log.w(TAG, "Virtual screen call failed: ${error.javaClass.simpleName}")
            VirtualScreenReply(errorCode = VirtualScreenException.FAILED, message = error.message ?: error.javaClass.simpleName)
        }
        return virtualScreenJson.encodeToString(VirtualScreenReply.serializer(), reply)
    }

    private fun handle(request: VirtualScreenRequest): VirtualScreenReply {
        if (request.op == VirtualScreenRequest.CLOSE) {
            close()
            return VirtualScreenReply()
        }
        // Without the lock, like capture(): the check around a live picture must not wait for a gesture or launch.
        if (request.op == VirtualScreenRequest.VISIBLE) {
            gate.admit()
            return VirtualScreenReply(visiblePackages = visiblePackages(current()))
        }
        return gate.run {
            if (request.op == VirtualScreenRequest.OPEN) return@run open(request)
            val current = current()
            when (request.op) {
                VirtualScreenRequest.ELEMENTS -> return@run VirtualScreenReply(elements = elements(current))
                VirtualScreenRequest.FOREGROUND -> return@run VirtualScreenReply(packageName = foreground(current))
            }
            // Any input can make an app pull its task from the main display, not only a launch.
            current.guard.watch({ gate.stopped }) {
                when (request.op) {
                    VirtualScreenRequest.LAUNCH -> launch(current, request)
                    VirtualScreenRequest.TAP -> gesture(current, request.copy(toX = request.x, toY = request.y))
                    VirtualScreenRequest.SWIPE -> gesture(current, request)
                    VirtualScreenRequest.TEXT -> type(current, request.text)
                    VirtualScreenRequest.KEY -> key(current, request)
                    else -> invalid("Unknown virtual screen call")
                }
            }
            VirtualScreenReply()
        }
    }

    private fun current(): Session = session
        ?: throw VirtualScreenException(VirtualScreenException.NOT_OPEN, "The virtual screen is not open")

    private fun invalid(message: String): Nothing = throw VirtualScreenException(VirtualScreenException.INVALID, message)
    private fun failed(message: String): Nothing = throw VirtualScreenException(VirtualScreenException.FAILED, message)

    private fun open(request: VirtualScreenRequest): VirtualScreenReply {
        val opened = session ?: run {
            if (request.width !in 200..4096 || request.height !in 200..4096 || request.densityDpi !in 72..800) {
                invalid("Unsupported virtual screen size")
            }
            val worker = HandlerThread("virtual-screen").apply { start() }
            val frames = VirtualScreenFrames(request.width, request.height, worker.looper)
            val display = try {
                createDisplay(DISPLAY_NAME, request.width, request.height, request.densityDpi, frames.surface)
            } catch (error: Exception) {
                frames.close()
                worker.quitSafely()
                throw error
            }
            Session(display, frames, worker, request, tasks).also { created ->
                session = created
                runCatching { VirtualScreenPlatform.hideKeyboard(created.id) }
                    .onFailure { Log.w(TAG, "Could not keep the keyboard off the main screen: ${it.javaClass.simpleName}") }
                // The size is part of the contract, so an app may not turn the display.
                run("wm", "fixed-to-user-rotation", "-d", "${created.id}", "enabled")
                run("wm", "set-ignore-orientation-request", "-d", "${created.id}", "true")
            }
        }
        return VirtualScreenReply(
            displayId = opened.id, width = opened.request.width, height = opened.request.height,
            densityDpi = opened.request.densityDpi,
        )
    }

    private fun run(vararg command: String): String {
        val result = runner.execute("vscreen-${UUID.randomUUID()}", listOf("/system/bin/${command[0]}") + command.drop(1), 10) {
            !gate.stopped
        }
        gate.check()
        return result.stdout
    }

    private fun launch(session: Session, request: VirtualScreenRequest) {
        val name = request.packageName
        if (!VirtualScreenRules.validPackage(name)) invalid("Invalid package name")
        val user = request.userId.toString()
        val component = VirtualScreenRules.launcherComponent(
            run("cmd", "package", "query-activities", "--brief", "--user", user, "-a", ACTION_MAIN, "-c", CATEGORY_LAUNCHER, "-p", name), name,
        ) ?: throw VirtualScreenException(VirtualScreenException.APP_NOT_FOUND, "No launchable app: $name")
        val tasks = session.guard.check()
        VirtualScreenRules.requireFree(tasks.filter { it.displayId == VirtualScreenPlatform.MAIN_DISPLAY }, name, VirtualScreenPlatform.canReturnTasks())
        session.guard.allowLent(name)
        // A second task keeps an app that is open on the main screen where the user left it.
        // A singleTask app ignores that and brings its task along; close() returns it.
        val already = tasks.any { it.displayId == session.id && name in it.packages }
        val flags = if (already) FLAG_NEW_TASK else FLAG_NEW_TASK or FLAG_MULTIPLE_TASK
        run("am", "start", "--user", user, "--display", "${session.id}", "-a", ACTION_MAIN, "-c", CATEGORY_LAUNCHER,
            "-f", "$flags", "-n", component)
        waitUntil(LAUNCH_MS) { session.guard.check().any { it.displayId == session.id && name in it.packages && it.visible } }
            || failed("The app did not open on the virtual screen")
    }

    private fun foreground(session: Session): String? =
        VirtualScreenPlatform.tasks(session.id).firstOrNull { it.visible && it.topPackage != null }?.topPackage

    private fun visiblePackages(session: Session): Set<String> {
        val windows = runCatching { VirtualScreenRules.visiblePackages(VirtualScreenPlatform.windowDump(), session.id) }.getOrNull()
            ?: throw VirtualScreenException(VirtualScreenException.BLOCKED_APP, "The visible apps could not be listed")
        // An activity that is just starting is visible before its first window.
        return windows + VirtualScreenPlatform.tasks(session.id).filter { it.visible }.mapNotNull { it.topPackage }
    }

    private fun gesture(session: Session, request: VirtualScreenRequest) {
        val xs = 0 until session.request.width
        val ys = 0 until session.request.height
        if (request.x !in xs || request.toX !in xs || request.y !in ys || request.toY !in ys) invalid("Point outside the virtual screen")
        val duration = request.durationMs.coerceIn(TAP_MS, VirtualScreenRules.MAX_GESTURE_MS)
        val start = SystemClock.uptimeMillis()
        var x = request.x.toFloat()
        var y = request.y.toFloat()
        motion(session, start, MotionEvent.ACTION_DOWN, x, y)
        var action = MotionEvent.ACTION_CANCEL
        try {
            val moves = request.x != request.toX || request.y != request.toY
            while (true) {
                val part = ((SystemClock.uptimeMillis() - start).toFloat() / duration).coerceAtMost(1f)
                if (moves) {
                    x = request.x + (request.toX - request.x) * part
                    y = request.y + (request.toY - request.y) * part
                    motion(session, start, MotionEvent.ACTION_MOVE, x, y)
                }
                if (part >= 1f) break
                if (gate.stopped) return
                SystemClock.sleep(STEP_MS)
            }
            action = MotionEvent.ACTION_UP
        } finally {
            motion(session, start, action, x, y)
        }
    }

    private fun motion(session: Session, downTime: Long, action: Int, x: Float, y: Float) {
        val pressure = if (action == MotionEvent.ACTION_UP) 0f else 1f
        val event = MotionEvent.obtain(downTime, SystemClock.uptimeMillis(), action, x, y, pressure, 1f, 0, 1f, 1f, 0, 0)
        event.source = InputDevice.SOURCE_TOUCHSCREEN
        try {
            VirtualScreenPlatform.inject(event, session.id)
        } finally {
            event.recycle()
        }
    }

    private fun type(session: Session, value: String) {
        if (value.length > VirtualScreenRules.MAX_TEXT) invalid("The text is too long")
        if (value.isEmpty()) return
        val events = if (VirtualScreenRules.typeableByKeys(value)) {
            KeyCharacterMap.load(KeyCharacterMap.VIRTUAL_KEYBOARD).getEvents(value.toCharArray())
        } else null
        if (events != null) {
            events.forEach {
                // Never between the down and the up of a key.
                if (it.action == KeyEvent.ACTION_DOWN) gate.check()
                VirtualScreenPlatform.inject(KeyEvent.changeTimeRepeat(it, SystemClock.uptimeMillis(), 0), session.id)
            }
            return
        }
        val field = focusedField(session)
        if (field != null && setText(field, value)) return
        if (field?.isPassword == true) failed("The password field takes only plain characters here")
        // Fields without accessibility data still take the characters as one key event.
        @Suppress("DEPRECATION")
        VirtualScreenPlatform.inject(KeyEvent(SystemClock.uptimeMillis(), value, KeyCharacterMap.VIRTUAL_KEYBOARD, 0), session.id)
    }

    private fun focusedField(session: Session): AccessibilityNodeInfo? = windows(session)
        .firstNotNullOfOrNull { it.root?.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)?.takeIf { node -> node.isEditable } }

    private fun setText(field: AccessibilityNodeInfo, value: String): Boolean {
        field.refresh()
        val current = if (field.isShowingHintText) "" else field.text?.toString().orEmpty()
        // A filled password reads as dots; writing those back would destroy it.
        if (field.isPassword && current.isNotEmpty()) return false
        val (text, cursor) = VirtualScreenRules.insert(current, field.textSelectionStart, field.textSelectionEnd, value)
        val done = field.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text)
        })
        if (done) field.performAction(AccessibilityNodeInfo.ACTION_SET_SELECTION, Bundle().apply {
            putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_START_INT, cursor)
            putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_END_INT, cursor)
        })
        return done
    }

    private fun key(session: Session, request: VirtualScreenRequest) {
        val code = when (runCatching { VirtualScreenKey.valueOf(request.key) }.getOrNull()) {
            VirtualScreenKey.BACK -> KeyEvent.KEYCODE_BACK
            VirtualScreenKey.ENTER -> KeyEvent.KEYCODE_ENTER
            VirtualScreenKey.DELETE -> KeyEvent.KEYCODE_DEL
            // This display has no launcher. Android answers HOME, also as a key or an intent, on the main screen.
            VirtualScreenKey.HOME -> invalid("The virtual screen has no home page, open an app instead")
            // The RECENTS key would open the overview of the main screen.
            VirtualScreenKey.RECENTS -> return nextTask(session)
            null -> invalid("Unknown key")
        }
        val now = SystemClock.uptimeMillis()
        listOf(KeyEvent.ACTION_DOWN, KeyEvent.ACTION_UP).forEach { action ->
            VirtualScreenPlatform.inject(
                KeyEvent(now, SystemClock.uptimeMillis(), action, code, 0, 0, KeyCharacterMap.VIRTUAL_KEYBOARD, 0,
                    KeyEvent.FLAG_FROM_SYSTEM, InputDevice.SOURCE_KEYBOARD), session.id,
            )
        }
    }

    private fun nextTask(session: Session) {
        VirtualScreenPlatform.tasks(session.id).getOrNull(1)?.taskIds?.firstOrNull()?.let(VirtualScreenPlatform::focusTask)
    }

    private fun windows(session: Session): List<AccessibilityWindowInfo> {
        val automation = session.automation ?: VirtualScreenPlatform.connectAutomation(session.worker.looper).also {
            it.serviceInfo = it.serviceInfo.apply {
                flags = flags or AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS or
                    AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS
            }
            session.automation = it
        }
        var found = emptyList<AccessibilityWindowInfo>()
        // Android needs a moment to report windows after the first connection.
        waitUntil(WINDOWS_MS) {
            found = automation.windowsOnAllDisplays.get(session.id).orEmpty()
            found.any { it.root != null }
        }
        return found.sortedByDescending { it.layer }
    }

    private fun elements(session: Session): List<ElementDto> {
        if (session.guard.check().none { it.displayId == session.id }) return emptyList()
        val nodes = VirtualScreenRules.unprotected(session.id, VirtualScreenPlatform::windowDump) {
            ArrayList<ElementDto>().also { nodes ->
                windows(session).forEach { window -> window.root?.let { collect(it, nodes, 0) } }
            }
        }
        return VirtualScreenRules.elements(nodes, session.request.width, session.request.height)
    }

    private fun collect(node: AccessibilityNodeInfo, into: MutableList<ElementDto>, depth: Int) {
        gate.check()
        if (depth > MAX_DEPTH || into.size >= MAX_NODES || !node.isVisibleToUser) return
        val bounds = Rect().also(node::getBoundsInScreen)
        into += ElementDto(
            text = if (node.isPassword || node.isShowingHintText) "" else node.text?.toString().orEmpty(),
            description = (node.contentDescription ?: node.hintText)?.toString().orEmpty(),
            resourceId = node.viewIdResourceName.orEmpty(),
            className = node.className?.toString().orEmpty(),
            left = bounds.left, top = bounds.top, right = bounds.right, bottom = bounds.bottom,
            clickable = node.isClickable, editable = node.isEditable, scrollable = node.isScrollable,
            checked = @Suppress("DEPRECATION") if (node.isCheckable) node.isChecked else null,
            password = node.isPassword,
        )
        for (index in 0 until node.childCount) node.getChild(index)?.let { collect(it, into, depth + 1) }
    }

    /** A pipe, because a picture can exceed the binder limit. Runs beside a gesture so the live view keeps moving. */
    fun capture(maxSide: Int, quality: Int): ParcelFileDescriptor {
        if (maxSide !in 64..4096 || quality !in 1..100) invalid("Unsupported picture size or quality")
        gate.admit()
        val session = current()
        session.guard.check()
        val jpeg = VirtualScreenRules.unprotected(session.id, VirtualScreenPlatform::windowDump) {
            session.frames.jpeg(maxSide, quality)
        }
        val (read, write) = ParcelFileDescriptor.createPipe()
        thread(name = "virtual-screen-picture", isDaemon = true) {
            // A reader that went away is not an error of the display.
            runCatching { ParcelFileDescriptor.AutoCloseOutputStream(write).use { it.write(jpeg) } }
        }
        return read
    }

    /**
     * Ends the running operation first. Throws and stays open when that takes too long or while a task of
     * the user is on the display, because releasing it ends its tasks. Uses no command of [runner], since
     * another close may cancel those.
     */
    fun close() = gate.close {
        val old = session ?: return@close
        old.guard.clear()
        session = null
        old.automation?.let { automation -> runCatching { VirtualScreenPlatform.disconnectAutomation(automation) } }
        old.display.release()
        old.frames.close()
        old.worker.quitSafely()
    }

    private inline fun waitUntil(timeoutMs: Long, done: () -> Boolean): Boolean {
        val deadline = SystemClock.uptimeMillis() + timeoutMs
        while (!done()) {
            gate.check()
            if (SystemClock.uptimeMillis() >= deadline) return false
            SystemClock.sleep(POLL_MS)
        }
        return true
    }

    companion object {
        const val DISPLAY_NAME = "Omnibot virtual screen"
        private const val TAG = "OmniVirtualScreen"
        private const val ACTION_MAIN = "android.intent.action.MAIN"
        private const val CATEGORY_LAUNCHER = "android.intent.category.LAUNCHER"
        private const val FLAG_NEW_TASK = 0x10000000
        private const val FLAG_MULTIPLE_TASK = 0x08000000
        private const val TAP_MS = 60L
        private const val STEP_MS = 12L
        private const val POLL_MS = 80L
        private const val LAUNCH_MS = 8_000L
        private const val WINDOWS_MS = 2_000L
        private const val CLOSE_WAIT_MS = 5_000L
        private const val MAX_DEPTH = 80
        private const val MAX_NODES = 4_000
    }
}
