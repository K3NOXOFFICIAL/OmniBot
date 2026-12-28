package cn.com.omnimind.baselib.vscreen

import android.os.Looper
import cn.com.omnimind.baselib.shizuku.OmnibotPrivilegedUserService
import java.io.File
import kotlin.concurrent.thread
import kotlin.system.exitProcess
import kotlinx.coroutines.runBlocking

/**
 * Runs the real engine and service as the shell user, like Shizuku does, only on a test emulator:
 * `CLASSPATH=<androidTest apk> app_process / cn.com.omnimind.baselib.vscreen.VirtualScreenProbe <outDir>`.
 * It reads one command per line: open, launch, tap, long, swipe, text, key, look, shot, front,
 * visible, start <display> <component>, tasks, bench, close, quit.
 */
object VirtualScreenProbe {
    @JvmStatic
    fun main(args: Array<String>) {
        @Suppress("DEPRECATION") Looper.prepareMainLooper()
        // The Shizuku starter does the same before it creates a user service.
        Class.forName("android.app.ActivityThread").getMethod("systemMain").invoke(null)
        val service = OmnibotPrivilegedUserService()
        val engine = RemoteVirtualScreenEngine(0, { VirtualScreenAvailability(true, "ready", "") }) { service }
        thread {
            generateSequence(::readLine).map(String::trim).filter(String::isNotEmpty).forEach { line ->
                val name = line.substringBefore(' ')
                val rest = line.substringAfter(' ', "")
                println("> $line")
                val start = System.nanoTime()
                runCatching { runBlocking { engine.run(name, rest, args[0]) } }
                    .onFailure { println("error ${(it as? VirtualScreenException)?.code} ${it.cause ?: it}") }
                println("  took ${(System.nanoTime() - start) / 1_000_000} ms")
            }
            exitProcess(0)
        }
        Looper.loop()
    }

    private inline fun bench(name: String, times: Int, block: () -> Unit) {
        val ms = List(times) { System.nanoTime().let { start -> block(); (System.nanoTime() - start) / 1e6 } }.sorted()
        println("$name ms: median=%.1f p95=%.1f max=%.1f".format(ms[times / 2], ms[times * 95 / 100], ms.last()))
    }

    private suspend fun VirtualScreenEngine.run(name: String, rest: String, out: String) {
        val numbers = rest.split(' ').mapNotNull(String::toIntOrNull)
        when (name) {
            "open" -> println(open())
            "launch" -> launch(rest)
            "tap" -> tap(numbers[0], numbers[1])
            "long" -> tap(numbers[0], numbers[1], 800)
            "swipe" -> swipe(numbers[0], numbers[1], numbers[2], numbers[3])
            "text" -> text(rest)
            "key" -> key(VirtualScreenKey.valueOf(rest))
            "front" -> println("front=${foregroundPackage()}")
            "visible" -> println("visible=${visiblePackages()}")
            "start" -> rest.split(' ').let { (display, component) ->
                ProcessBuilder("cmd", "activity", "start", "--display", display, "-n", component).start().waitFor()
            }
            "wait" -> Thread.sleep(rest.toLong())
            "tapon" -> elements().first { rest in it.text || rest in it.description || rest in it.resourceId }
                .let { tap((it.left + it.right) / 2, (it.top + it.bottom) / 2) }
            "look" -> elements().also { println("elements=${it.size}") }.take(14).forEach {
                println("  [${it.left},${it.top},${it.right},${it.bottom}] '${it.text}' '${it.description}' ${it.resourceId.substringAfter('/')} e=${it.editable}")
            }
            "shot" -> capture().let {
                File(out, "$rest.jpg").writeBytes(it.jpeg)
                println("jpeg=${it.jpeg.size} ${it.width}x${it.height}")
            }
            "tasks" -> VirtualScreenPlatform.tasks(numbers[0]).forEach {
                println("  task=${it.rootId} ${it.taskIds} top=${it.topPackage} visible=${it.visible}")
            }
            "bench" -> {
                bench("window check", numbers[0]) { VirtualScreenRules.hasProtectedWindow(VirtualScreenPlatform.windowDump(), 0) }
                bench("task check", numbers[0]) { VirtualScreenPlatform.allTasks() }
                bench("capture", numbers[0]) { capture() }
                bench("elements", numbers[0]) { elements() }
            }
            "close" -> close()
        }
    }
}
