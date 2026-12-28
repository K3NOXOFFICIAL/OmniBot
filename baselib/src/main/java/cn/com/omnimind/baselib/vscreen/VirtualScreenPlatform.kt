package cn.com.omnimind.baselib.vscreen

// Display creation, the shell identity and the root task access are adapted from
// https://github.com/kilolonion/agent-vscreen (VScreenDisplayService.kt, commit 1df7656),
// MIT, Copyright (c) 2026 kilolonion. See docs/third-party/agent-vscreen-LICENSE.txt.

import android.annotation.SuppressLint
import android.app.UiAutomation
import android.content.AttributionSource
import android.content.ComponentName
import android.content.Context
import android.content.ContextWrapper
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.os.Build
import android.os.IBinder
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.Process
import android.os.SystemClock
import android.system.Os
import android.system.OsConstants
import android.system.StructPollfd
import android.view.InputEvent
import android.view.Surface
import java.io.ByteArrayOutputStream
import java.lang.reflect.InvocationTargetException
import kotlin.concurrent.thread

internal class VirtualScreenTask(
    val displayId: Int,
    val taskIds: List<Int>,
    val packages: Set<String>,
    val topPackage: String?,
    val visible: Boolean,
    val rootId: Int = -1,
    /** Android 12+: names the root task in a window transaction. */
    val token: Any? = null,
)

/** Hidden Android interfaces the shell or root process may use. */
@SuppressLint("PrivateApi", "DiscouragedPrivateApi", "SoonBlockedPrivateApi", "BlockedPrivateApi")
internal object VirtualScreenPlatform : VirtualScreenTaskCalls {
    private const val SHELL_PACKAGE = "com.android.shell"
    private const val IME_POLICY_HIDE = 2
    private const val INJECT_ASYNC = 0
    private const val DUMP_BYTES = 64 * 1024
    private const val DUMP_MS = 1_500L
    const val MAIN_DISPLAY = 0

    private class ShellContext(base: Context) : ContextWrapper(base) {
        override fun getPackageName(): String = SHELL_PACKAGE
        override fun getOpPackageName(): String = SHELL_PACKAGE
        override fun getApplicationContext(): Context = this
        override fun getAttributionSource(): AttributionSource {
            if (Build.VERSION.SDK_INT < 31) return super.getAttributionSource()
            val uid = Process.myUid()
            return AttributionSource.Builder(uid).apply { if (uid != 0) setPackageName(SHELL_PACKAGE) }.build()
        }
    }

    private val context: Context by lazy {
        val type = Class.forName("android.app.ActivityThread")
        val thread = type.getMethod("currentActivityThread").invoke(null) ?: type.getMethod("systemMain").invoke(null)
        ShellContext(type.getMethod("getSystemContext").invoke(thread) as Context)
    }

    fun createDisplay(name: String, width: Int, height: Int, densityDpi: Int, surface: Surface): VirtualDisplay {
        val manager = DisplayManager::class.java.getDeclaredConstructor(Context::class.java)
            .apply { isAccessible = true }.newInstance(context)
        var last: Exception? = null
        for (flags in VirtualScreenRules.displayFlags(Build.VERSION.SDK_INT)) {
            try {
                manager.createVirtualDisplay(name, width, height, densityDpi, surface, flags)?.let { return it }
            } catch (error: SecurityException) {
                last = error
            } catch (error: IllegalArgumentException) {
                last = error
            }
        }
        throw IllegalStateException("Android refused the virtual display: ${last?.message.orEmpty()}", last)
    }

    /** Keeps the keyboard of this display from opening on the main screen (Android 12+). */
    fun hideKeyboard(displayId: Int) {
        if (Build.VERSION.SDK_INT < 31) return
        val service = Class.forName("android.view.WindowManagerGlobal").getMethod("getWindowManagerService").invoke(null)!!
        service.javaClass.getMethod("setDisplayImePolicy", Int::class.java, Int::class.java)
            .invoke(service, displayId, IME_POLICY_HIDE)
    }

    private val inputManager: Any by lazy {
        val type = if (Build.VERSION.SDK_INT >= 34) "android.hardware.input.InputManagerGlobal" else "android.hardware.input.InputManager"
        Class.forName(type).getMethod("getInstance").invoke(null)!!
    }
    private val injectMethod by lazy {
        inputManager.javaClass.getMethod("injectInputEvent", InputEvent::class.java, Int::class.java)
    }
    private val setDisplayId by lazy { InputEvent::class.java.getMethod("setDisplayId", Int::class.java) }

    fun inject(event: InputEvent, displayId: Int) {
        check(displayId > 0) { "Input is only allowed on the virtual display" }
        setDisplayId.invoke(event, displayId)
        check(unwrap { injectMethod.invoke(inputManager, event, INJECT_ASYNC) } == true) { "Android refused the input" }
    }

    private val taskManager: Any by lazy {
        Class.forName("android.app.ActivityTaskManager").getMethod("getService").invoke(null)!!
    }

    /** Root tasks on [displayId], front first. */
    fun tasks(displayId: Int): List<VirtualScreenTask> = allTasks().filter { it.displayId == displayId }

    override fun allTasks(): List<VirtualScreenTask> {
        val method = if (Build.VERSION.SDK_INT >= 31) "getAllRootTaskInfos" else "getAllStackInfos"
        val infos = unwrap { taskManager.javaClass.getMethod(method).invoke(taskManager) } as List<*>
        return infos.filterNotNull().map(::task)
    }

    private fun task(info: Any): VirtualScreenTask {
        val modern = Build.VERSION.SDK_INT >= 31
        val names = (field(info, if (modern) "childTaskNames" else "taskNames") as? Array<*>).orEmpty()
        val children = (field(info, if (modern) "childTaskIds" else "taskIds") as? IntArray) ?: IntArray(0)
        val top = (field(info, "topActivity") as? ComponentName)?.packageName
        val root = if (modern) field(info, "taskId") as? Int else null
        return VirtualScreenTask(
            displayId = field(info, "displayId") as? Int ?: -1,
            taskIds = (children.toList() + listOfNotNull(root)).distinct(),
            packages = names.mapNotNull { (it as? String)?.substringBefore('/') }.toSet() + listOfNotNull(top),
            topPackage = top,
            visible = field(info, "visible") as? Boolean ?: true,
            rootId = root ?: -1,
            token = if (modern) field(info, "token") else null,
        )
    }

    private fun field(target: Any, name: String): Any? =
        runCatching { target.javaClass.getField(name).get(target) }.getOrNull()

    override fun removeTask(taskId: Int) {
        unwrap { taskManager.javaClass.getMethod("removeTask", Int::class.java).invoke(taskManager, taskId) }
    }

    private class TaskMover {
        private val transactionType = Class.forName("android.window.WindowContainerTransaction")
        private val tokenType = Class.forName("android.window.WindowContainerToken")
        private val organizerType = Class.forName("android.window.WindowOrganizer")
        private val setHidden = transactionType.getMethod("setHidden", tokenType, Boolean::class.java)
        private val reorder = transactionType.getMethod("reorder", tokenType, Boolean::class.java)
        private val apply = organizerType.getMethod("applyTransaction", transactionType)
        private val organizer = organizerType.getConstructor().newInstance()

        fun hide(token: Any) = change { setHidden.invoke(it, token, true) }

        fun showBehind(token: Any) = change {
            reorder.invoke(it, token, false)
            setHidden.invoke(it, token, false)
        }

        private fun change(fill: (Any) -> Unit) {
            apply.invoke(organizer, transactionType.getConstructor().newInstance().also(fill))
        }
    }

    private val taskMover: TaskMover? by lazy {
        if (Build.VERSION.SDK_INT < 31) null else runCatching { TaskMover() }.getOrNull()
    }

    fun canReturnTasks(): Boolean = taskMover != null

    /** Android only moves a task to the top of a display, so one from the background stays hidden until it is behind the others. */
    override fun returnToMain(task: VirtualScreenTask, inFront: Boolean) {
        if (inFront) return moveToMain(task)
        val mover = checkNotNull(taskMover) { "Android cannot move the task back" }
        val token = checkNotNull(task.token) { "Android did not name the task" }
        unwrap {
            mover.hide(token)
            try {
                moveToMain(task)
            } finally {
                mover.showBehind(token)
            }
        }
    }

    override fun moveToMain(task: VirtualScreenTask) {
        unwrap {
            taskManager.javaClass.getMethod("moveRootTaskToDisplay", Int::class.java, Int::class.java)
                .invoke(taskManager, task.rootId, MAIN_DISPLAY)
        }
    }

    /** All windows with their flags. Read in this process, because starting dumpsys twice per picture costs more. */
    fun windowDump(): String {
        val service = Class.forName("android.os.ServiceManager").getMethod("getService", String::class.java)
            .invoke(null, "window") as IBinder
        val (read, write) = ParcelFileDescriptor.createPipe()
        // The dump can be larger than the pipe, so it is written while this thread reads.
        thread(name = "virtual-screen-windows", isDaemon = true) {
            runCatching { write.use { service.dump(it.fileDescriptor, arrayOf("windows")) } }
        }
        return read.use { source ->
            val out = ByteArrayOutputStream(DUMP_BYTES)
            val buffer = ByteArray(DUMP_BYTES)
            val poll = StructPollfd().apply { fd = source.fileDescriptor; events = OsConstants.POLLIN.toShort() }
            val deadline = SystemClock.uptimeMillis() + DUMP_MS
            while (true) {
                val left = deadline - SystemClock.uptimeMillis()
                check(left > 0 && Os.poll(arrayOf(poll), left.toInt()) > 0) { "Android did not list its windows in time" }
                val count = Os.read(source.fileDescriptor, buffer, 0, buffer.size)
                if (count <= 0) break
                out.write(buffer, 0, count)
            }
            out.toString("UTF-8")
        }
    }

    fun focusTask(taskId: Int) {
        unwrap { taskManager.javaClass.getMethod("setFocusedTask", Int::class.java).invoke(taskManager, taskId) }
    }

    /** Reads windows without switching off the accessibility services of the user. */
    fun connectAutomation(looper: Looper): UiAutomation {
        val connection = Class.forName("android.app.UiAutomationConnection").getDeclaredConstructor()
            .apply { isAccessible = true }.newInstance()
        val automation = UiAutomation::class.java
            .getDeclaredConstructor(Looper::class.java, Class.forName("android.app.IUiAutomationConnection"))
            .apply { isAccessible = true }.newInstance(looper, connection)
        unwrap {
            UiAutomation::class.java.getDeclaredMethod("connect", Int::class.java).apply { isAccessible = true }
                .invoke(automation, UiAutomation.FLAG_DONT_SUPPRESS_ACCESSIBILITY_SERVICES)
        }
        return automation
    }

    fun disconnectAutomation(automation: UiAutomation) {
        unwrap {
            UiAutomation::class.java.getDeclaredMethod("disconnect").apply { isAccessible = true }.invoke(automation)
        }
    }

    private inline fun <T> unwrap(block: () -> T): T = try {
        block()
    } catch (error: InvocationTargetException) {
        throw error.targetException
    }
}
