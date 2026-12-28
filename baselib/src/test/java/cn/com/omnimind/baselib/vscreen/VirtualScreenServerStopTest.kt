package cn.com.omnimind.baselib.vscreen

import android.content.Context
import android.hardware.display.DisplayManager
import cn.com.omnimind.baselib.privileged.PrivilegedProcessRunner
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.io.OutputStream
import java.util.concurrent.CompletableFuture
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.system.measureTimeMillis
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class VirtualScreenServerStopTest {
    /** A shell command that ends at once, or only when it is destroyed. */
    private class Command(private val output: String, hangs: Boolean) : Process() {
        private val ended = CountDownLatch(if (hangs) 1 else 0)
        @Volatile var destroyed = false
        override fun getOutputStream(): OutputStream = ByteArrayOutputStream()
        override fun getInputStream(): InputStream = ByteArrayInputStream(output.toByteArray())
        override fun getErrorStream(): InputStream = ByteArrayInputStream(ByteArray(0))
        override fun waitFor(): Int = 0.also { ended.await() }
        override fun waitFor(timeout: Long, unit: TimeUnit) = ended.await(timeout, unit)
        override fun exitValue(): Int = if (ended.count == 0L) 0 else throw IllegalThreadStateException()
        override fun destroy() {
            destroyed = true
            ended.countDown()
        }
    }

    private class Tasks : VirtualScreenTaskCalls {
        @Volatile var all = emptyList<VirtualScreenTask>()
        @Volatile var onList: () -> Unit = {}
        val returned = CopyOnWriteArrayList<Int>()
        override fun allTasks(): List<VirtualScreenTask> {
            onList()
            return all
        }
        override fun returnToMain(task: VirtualScreenTask, inFront: Boolean) = moveToMain(task)
        override fun moveToMain(task: VirtualScreenTask) {
            returned += task.rootId
            all = all.map { if (it.rootId == task.rootId) task(0, it.rootId) else it }
        }
        override fun removeTask(taskId: Int) {
            all = all.filterNot { it.rootId == taskId }
        }
        fun task(display: Int, id: Int) =
            VirtualScreenTask(display, listOf(id), setOf("user.app$id"), "user.app$id", visible = false, rootId = id)
    }

    private val tasks = Tasks()
    private val commands = CopyOnWriteArrayList<Pair<String, Command>>()
    @Volatile private var hanging = ""
    private val hung = CountDownLatch(1)
    private var displays = 0
    private val runner = PrivilegedProcessRunner(startProcess = { argv ->
        val name = argv.joinToString(" ")
        val hangs = hanging.isNotEmpty() && hanging in name
        Command("$APP/.Main\n", hangs).also {
            commands += name to it
            if (hangs) hung.countDown()
        }
    })

    private fun server(closeWaitMs: Long = 5_000) = VirtualScreenServer(runner, tasks, closeWaitMs) { name, width, height, dpi, surface ->
        displays++
        val manager = RuntimeEnvironment.getApplication().getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
        manager.createVirtualDisplay(name, width, height, dpi, surface, 0)!!
    }

    private fun VirtualScreenServer.send(op: String): VirtualScreenReply = virtualScreenJson.decodeFromString(
        VirtualScreenReply.serializer(),
        call(virtualScreenJson.encodeToString(VirtualScreenRequest.serializer(),
            VirtualScreenRequest(op, width = 1080, height = 2400, densityDpi = 420, packageName = APP))),
    )

    private fun <T> beside(block: () -> T): CompletableFuture<T> = CompletableFuture.supplyAsync(block)
    private fun <T> CompletableFuture<T>.result(): T = get(30, TimeUnit.SECONDS)

    @Test
    fun closeDuringALongLaunchEndsItAndReturnsUserTasks() {
        val server = server()
        val display = server.send("open").displayId
        tasks.all = listOf(tasks.task(0, 1))
        hanging = "am start"
        val launch = beside { server.send("launch") }
        assertTrue(hung.await(10, TimeUnit.SECONDS))
        // The app pulled a task of the user before the user pressed Stop.
        tasks.all = listOf(tasks.task(display, 1))
        var reply: VirtualScreenReply? = null
        val took = measureTimeMillis { reply = server.send("close") }
        assertEquals(null, reply?.errorCode)
        assertTrue("close took $took ms", took < 4_000)
        assertEquals(VirtualScreenException.NOT_OPEN, launch.result().errorCode)
        assertTrue(commands.last().second.destroyed)
        assertEquals(listOf(1), tasks.returned.toList())
        assertEquals(VirtualScreenException.NOT_OPEN, server.send("foreground").errorCode)
    }

    @Test
    fun closeEndsTheWaitForTheApp() {
        val server = server()
        server.send("open")
        val waiting = CountDownLatch(1)
        // The clock of the test runs ahead, so real time passes here while the launch polls.
        tasks.onList = {
            if (commands.any { "am start" in it.first }) {
                waiting.countDown()
                Thread.sleep(20)
            }
        }
        val launch = beside { server.send("launch") }
        assertTrue(waiting.await(10, TimeUnit.SECONDS))
        assertEquals(null, server.send("close").errorCode)
        assertEquals(VirtualScreenException.NOT_OPEN, launch.result().errorCode)
    }

    @Test
    fun closeThatCannotWaitLongerFailsAndKeepsTheDisplay() {
        val server = server(closeWaitMs = 200)
        val display = server.send("open").displayId
        val stuck = CountDownLatch(1)
        val release = CountDownLatch(1)
        tasks.onList = {
            stuck.countDown()
            release.await()
        }
        val launch = beside { server.send("launch") }
        assertTrue(stuck.await(10, TimeUnit.SECONDS))
        assertEquals(VirtualScreenException.FAILED, server.send("close").errorCode)
        val before = commands.size
        release.countDown()
        // The launch was told to stop, so it does not go on after the failed close.
        assertEquals(VirtualScreenException.NOT_OPEN, launch.result().errorCode)
        assertEquals(before, commands.size)
        assertEquals(display, server.send("open").displayId)
        assertEquals(1, displays)
        assertEquals(null, server.send("close").errorCode)
        assertEquals(VirtualScreenException.NOT_OPEN, server.send("foreground").errorCode)
    }

    @Test
    fun nothingStartsWhileACloseIsPending() {
        val server = server()
        server.send("open")
        val clearing = CountDownLatch(1)
        val release = CountDownLatch(1)
        tasks.onList = {
            clearing.countDown()
            release.await()
        }
        val close = beside { server.send("close") }
        assertTrue(clearing.await(10, TimeUnit.SECONDS))
        val before = commands.size
        for (op in listOf("open", "launch", "tap", "text", "elements", "visible")) {
            assertEquals(op, VirtualScreenException.NOT_OPEN, server.send(op).errorCode)
        }
        assertEquals(before, commands.size)
        assertFalse(close.isDone)
        release.countDown()
        assertEquals(null, close.result().errorCode)
        assertEquals(null, server.send("open").errorCode)
        assertEquals(2, displays)
    }

    private companion object {
        const val APP = "agent.app"
    }
}
