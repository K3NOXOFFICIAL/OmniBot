package cn.com.omnimind.bot.task.watchdog

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TaskWatchdogTest {
    private var time = 1_000L
    private var disk = emptyList<WatchedTask>()

    /** The process as it starts, with what the last one left on the disk. */
    private fun process() = TaskWatchdog(disk, { disk = it }) { time }

    private fun TaskWatchdog.start(id: Long = 1, request: String = "build it") =
        checkNotNull(begin(id, request, mapOf("agentId" to "claude"), isResume = false))

    private fun TaskWatchdog.resumeDue(): TaskWatchdog.Run {
        val task = takeDue().single()
        return checkNotNull(begin(task.conversationId, "continue", emptyMap(), isResume = true))
    }

    @Test
    fun `a task that ends leaves nothing to continue`() {
        val watchdog = process()
        watchdog.end(watchdog.start(), interrupted = false)
        assertFalse(watchdog.isActive)
        assertTrue(disk.isEmpty())
    }

    @Test
    fun `a task that ran when the process died continues in the next one`() {
        process().start()
        time += 60_000
        val next = process()
        assertTrue(next.takeDue().isEmpty())
        time = checkNotNull(next.nextResumeAt)
        val task = next.takeDue().single()
        assertEquals("build it", task.request)
        assertEquals("claude", task.options["agentId"])
        assertTrue("taken twice", next.takeDue().isEmpty())
    }

    @Test
    fun `a continuation keeps the request of the user`() {
        val watchdog = process()
        watchdog.end(watchdog.start(), interrupted = true)
        time = checkNotNull(watchdog.nextResumeAt)
        watchdog.resumeDue()
        assertEquals("build it", disk.single().request)
        assertEquals("claude", disk.single().options["agentId"])
        assertNull(disk.single().resumeAt)
    }

    @Test
    fun `a task survives the death of many healthy processes for days`() {
        process().start()
        repeat(200) {
            val watchdog = process()
            time = checkNotNull(watchdog.nextResumeAt) { "given up after $it restarts" }
            watchdog.resumeDue()
            time += TaskWatchdog.HEALTHY_MS
            watchdog.beat()
        }
        assertEquals("build it", disk.single().request)
    }

    @Test
    fun `interruptions in a row wait longer, and the watchdog never gives up`() {
        val watchdog = process()
        var run = watchdog.start()
        val waits = mutableListOf<Long>()
        var notified = 0
        repeat(1_000) {
            if (watchdog.end(run, interrupted = true) != null) notified++
            val resumeAt = checkNotNull(watchdog.nextResumeAt) { "given up after $it interruptions" }
            waits += resumeAt - time
            time = resumeAt
            run = watchdog.resumeDue()
        }
        assertEquals(waits.sorted(), waits)
        assertEquals(30 * 60_000L, waits.last())
        assertEquals(1, notified)
        assertEquals("build it", disk.single().request)
    }

    @Test
    fun `a stopped task stays stopped whatever its run reports`() {
        val watchdog = process()
        val run = watchdog.start()
        watchdog.forget(1)
        assertNull(watchdog.end(run, interrupted = true))
        assertFalse(watchdog.isActive)
        assertTrue(process().conversationIds().isEmpty())
    }

    @Test
    fun `a task stopped just before its continuation does not start`() {
        val watchdog = process()
        watchdog.end(watchdog.start(), interrupted = true)
        time = checkNotNull(watchdog.nextResumeAt)
        watchdog.takeDue()
        watchdog.forget(1)
        assertNull(watchdog.begin(1, "continue", emptyMap(), isResume = true))
        assertFalse(watchdog.isActive)
    }

    @Test
    fun `a new message replaces a task that waits`() {
        val watchdog = process()
        watchdog.end(watchdog.start(), interrupted = true)
        val newer = watchdog.start(request = "something else")
        assertNull(watchdog.nextResumeAt)
        watchdog.end(newer, interrupted = false)
        assertFalse(watchdog.isActive)
    }

    @Test
    fun `a second prompt does not take over a running task`() {
        val watchdog = process()
        watchdog.start()
        assertNull(watchdog.begin(1, "second", emptyMap(), isResume = false))
        assertEquals("build it", disk.single().request)
    }

    @Test
    fun `a continuation that fails before its prompt is tried again`() {
        val watchdog = process()
        watchdog.end(watchdog.start(), interrupted = true)
        time = checkNotNull(watchdog.nextResumeAt)
        watchdog.takeDue()
        watchdog.resumeEnded(1)
        assertTrue(checkNotNull(watchdog.nextResumeAt) > time)
        assertEquals(2, disk.single().failures)
    }

    @Test
    fun `a process that dies in every attempt to continue waits longer each time`() {
        process().start()
        val waits = (1..4).map {
            val watchdog = process()
            val wait = checkNotNull(watchdog.nextResumeAt) - time
            time += wait
            assertEquals(1, watchdog.takeDue().size)
            wait
        }
        assertEquals(TaskWatchdog.RESUME_DELAYS_MS.take(4), waits)
    }

    @Test
    fun `tasks of other conversations are independent`() {
        val watchdog = process()
        val first = watchdog.start(1)
        watchdog.start(2)
        watchdog.end(first, interrupted = false)
        assertEquals(listOf(2L), watchdog.conversationIds())
        assertTrue(watchdog.isRunning(2))
    }
}
