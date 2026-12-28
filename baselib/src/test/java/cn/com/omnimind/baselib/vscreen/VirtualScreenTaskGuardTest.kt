package cn.com.omnimind.baselib.vscreen

import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class VirtualScreenTaskGuardTest {
    /** Tasks front first per display, moved like Android moves them. */
    private class Tasks : VirtualScreenTaskCalls {
        val all = mutableListOf<VirtualScreenTask>()
        val removed = mutableListOf<Int>()
        var returns = 0
        var directMoves = 0
        var brokenReturns = 0
        var directWorks = true

        fun put(display: Int, id: Int, name: String, front: Boolean = true) {
            all.removeAll { it.rootId == id }
            val task = VirtualScreenTask(display, listOf(id), setOf(name), name, visible = false, rootId = id)
            if (front) all.add(0, task) else all.add(task)
        }
        fun on(display: Int) = all.filter { it.displayId == display }.map { it.rootId }

        // Only the first task of a display shows.
        override fun allTasks() = all.map { task ->
            VirtualScreenTask(task.displayId, task.taskIds, task.packages, task.topPackage,
                visible = on(task.displayId).first() == task.rootId, rootId = task.rootId)
        }
        override fun returnToMain(task: VirtualScreenTask, inFront: Boolean) {
            returns++
            check(brokenReturns-- <= 0) { "refused" }
            put(MAIN, task.rootId, task.topPackage!!, inFront)
        }
        override fun moveToMain(task: VirtualScreenTask) {
            directMoves++
            check(directWorks) { "refused" }
            put(MAIN, task.rootId, task.topPackage!!)
        }
        override fun removeTask(taskId: Int) {
            removed += taskId
            all.removeAll { it.rootId == taskId }
        }
    }

    private val tasks = Tasks().apply {
        put(MAIN, 3, "clock")
        put(MAIN, 1, "home")
        put(HERE, 10, "agent.app")
    }
    private var slept = 0L
    private var onSleep: () -> Unit = {}
    private val guard = VirtualScreenTaskGuard(HERE, tasks, { slept += it; onSleep() }, {})

    private fun code(expected: String, block: () -> Unit) =
        assertThrows(VirtualScreenException::class.java) { block() }.also { assertEquals(expected, it.code) }
    private fun input(block: () -> Unit) = guard.watch({ false }, block)

    @Test
    fun inputThatPullsABackgroundTaskPutsItBehindTheCurrentApp() {
        val error = code(VirtualScreenException.IN_USE) { input { tasks.put(HERE, 3, "clock") } }
        assertEquals("clock", error.message)
        assertEquals(listOf(1, 3), tasks.on(MAIN))
        assertEquals(listOf(10), tasks.on(HERE))
        guard.check()
    }

    @Test
    fun taskThatWasInFrontComesBackInFront() {
        tasks.put(MAIN, 3, "clock")
        code(VirtualScreenException.IN_USE) { input { tasks.put(HERE, 3, "clock") } }
        assertEquals(listOf(3, 1), tasks.on(MAIN))
    }

    @Test
    fun slowPullIsFoundWhileWaitingOrByTheNextCheck() {
        var sleeps = 0
        onSleep = { if (++sleeps == 4) tasks.put(HERE, 3, "clock") }
        code(VirtualScreenException.IN_USE) { input {} }
        assertEquals(listOf(10), tasks.on(HERE))
        onSleep = {}
        slept = 0
        input {}
        assertEquals(true, slept in 300..400)
        tasks.put(HERE, 3, "clock")
        var ran = false
        code(VirtualScreenException.IN_USE) { input { ran = true } }
        assertEquals(false, ran)
        assertEquals(listOf(1, 3), tasks.on(MAIN))
    }

    @Test
    fun inputReportsAPullThatACaptureBesideItPutBack() {
        code(VirtualScreenException.IN_USE) {
            input {
                tasks.put(HERE, 3, "clock")
                code(VirtualScreenException.IN_USE) { guard.check() }
            }
        }
    }

    @Test
    fun launchedAppMayLendItsBackgroundTaskUntilClose() {
        guard.check()
        guard.allowLent("clock")
        input { tasks.put(HERE, 3, "clock") }
        assertEquals(listOf(3, 10), tasks.on(HERE))
        guard.clear()
        assertEquals(listOf(1, 3), tasks.on(MAIN))
        assertEquals(listOf(10), tasks.removed)
    }

    @Test
    fun lentTaskTheUserTookBackIsNotLentAgain() {
        guard.check()
        guard.allowLent("clock")
        input { tasks.put(HERE, 3, "clock") }
        tasks.put(MAIN, 3, "clock")
        code(VirtualScreenException.IN_USE) { input { tasks.put(HERE, 3, "clock") } }
        assertEquals(listOf(3, 1), tasks.on(MAIN))
    }

    @Test
    fun returnIsTriedThreeTimesAndThenDirectly() {
        tasks.brokenReturns = 2
        code(VirtualScreenException.IN_USE) { input { tasks.put(HERE, 3, "clock") } }
        assertEquals(3 to 0, tasks.returns to tasks.directMoves)
        tasks.returns = 0
        tasks.brokenReturns = 3
        code(VirtualScreenException.IN_USE) { input { tasks.put(HERE, 3, "clock") } }
        assertEquals(3 to 1, tasks.returns to tasks.directMoves)
        assertEquals(listOf(3, 1), tasks.on(MAIN))
    }

    @Test
    fun closeFailsWhileAUserTaskIsHereAndCanBeTriedAgain() {
        tasks.brokenReturns = 100
        tasks.directWorks = false
        code(VirtualScreenException.FAILED) { input { tasks.put(HERE, 3, "clock") } }
        code(VirtualScreenException.FAILED) { guard.clear() }
        assertEquals(emptyList<Int>(), tasks.removed)
        assertEquals(listOf(3, 10), tasks.on(HERE))
        tasks.brokenReturns = 0
        guard.clear()
        assertEquals(listOf(1, 3), tasks.on(MAIN))
        assertEquals(listOf(10), tasks.removed)
    }

    private companion object {
        const val MAIN = 0
        const val HERE = 7
    }
}
