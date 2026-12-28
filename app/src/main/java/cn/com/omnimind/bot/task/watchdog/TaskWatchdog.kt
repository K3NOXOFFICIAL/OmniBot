package cn.com.omnimind.bot.task.watchdog

/** A prompt without an end, as it is kept on disk. Times are wall-clock milliseconds. */
internal data class WatchedTask(
    val conversationId: Long,
    /** What the user asked for, not the text of a later continuation. */
    val request: String,
    /** The prompt options that a continuation repeats, the permission choice included. */
    val options: Map<String, Any?>,
    val startedAt: Long,
    val aliveAt: Long = startedAt,
    /** Interruptions in a row, without a run of [TaskWatchdog.HEALTHY_MS] between them. */
    val failures: Int = 0,
    /** When the task continues; null while it runs. */
    val resumeAt: Long? = null,
)

/**
 * Decides which tasks continue after an interruption, and when.
 *
 * Every prompt is on disk from its start to its end. So a stored task without [WatchedTask.resumeAt]
 * was running when the process died. This class starts nothing itself, see [TaskWatchdogRuntime].
 */
internal class TaskWatchdog(
    stored: List<WatchedTask>,
    private val save: (List<WatchedTask>) -> Unit,
    private val now: () -> Long,
) {
    /** One run of a task, [isResume] when it continues one. A run that was replaced or stopped cannot change the task any more. */
    class Run internal constructor(val conversationId: Long, val isResume: Boolean)

    private val tasks = LinkedHashMap<Long, WatchedTask>()
    private val runs = HashMap<Long, Run>()
    private val resuming = HashSet<Long>()

    init {
        stored.forEach { tasks[it.conversationId] = it }
        stored.filter { it.resumeAt == null }.forEach { interrupted(it) }
        if (stored.isNotEmpty()) persist()
    }

    @get:Synchronized
    val isActive: Boolean get() = tasks.isNotEmpty()

    @get:Synchronized
    val nextResumeAt: Long?
        get() = tasks.values.mapNotNull { it.resumeAt }.minOrNull()

    @Synchronized
    fun conversationIds(): List<Long> = tasks.keys.toList()

    @Synchronized
    fun isRunning(conversationId: Long): Boolean = conversationId in runs

    @Synchronized
    fun isCurrent(run: Run): Boolean = runs[run.conversationId] === run

    /** Null when the conversation already has a run, which then stays the watched one. */
    @Synchronized
    fun begin(conversationId: Long, request: String, options: Map<String, Any?>, isResume: Boolean): Run? {
        if (conversationId in runs) return null
        val previous = tasks[conversationId]
        // Stopped between the decision to continue and the prompt.
        if (isResume && previous == null) return null
        val time = now()
        tasks[conversationId] = if (isResume && previous != null) {
            previous.copy(startedAt = time, aliveAt = time, resumeAt = null)
        } else {
            WatchedTask(conversationId, request, options, startedAt = time)
        }
        resuming -= conversationId
        persist()
        return Run(conversationId, isResume).also { runs[conversationId] = it }
    }

    /** Returns the task when the user should hear that it does not get on. The watchdog keeps trying. */
    @Synchronized
    fun end(run: Run, interrupted: Boolean): WatchedTask? {
        if (runs[run.conversationId] !== run) return null
        runs -= run.conversationId
        val task = tasks[run.conversationId] ?: return null
        val stuck = if (interrupted) {
            interrupted(task.copy(aliveAt = now()))
        } else {
            tasks -= run.conversationId
            null
        }
        persist()
        return stuck
    }

    /** Records that this process still lives, so that a later death counts from here. */
    @Synchronized
    fun beat() {
        if (runs.isEmpty()) return
        val time = now()
        runs.keys.forEach { id -> tasks[id]?.let { tasks[id] = it.copy(aliveAt = time) } }
        persist()
    }

    /**
     * The tasks to continue now. Each one needs a [resumeEnded] afterwards. On disk they count as
     * running, so a process that dies in the attempt does not repeat it without a longer wait.
     */
    @Synchronized
    fun takeDue(): List<WatchedTask> {
        val time = now()
        val due = tasks.values.filter { task -> task.resumeAt.let { it != null && it <= time } }
        due.forEach {
            resuming += it.conversationId
            tasks[it.conversationId] = it.copy(startedAt = time, aliveAt = time, resumeAt = null)
        }
        if (due.isNotEmpty()) persist()
        return due
    }

    /** A continuation that did not even get to its prompt counts as one more interruption. */
    @Synchronized
    fun resumeEnded(conversationId: Long): WatchedTask? {
        if (!resuming.remove(conversationId)) return null
        val stuck = tasks[conversationId]?.let(::interrupted)
        persist()
        return stuck
    }

    /** The user stopped the task, or it cannot continue: whatever its run reports, it is over. */
    @Synchronized
    fun forget(conversationId: Long) {
        runs -= conversationId
        resuming -= conversationId
        if (tasks.remove(conversationId) != null) persist()
    }

    private fun interrupted(task: WatchedTask): WatchedTask? {
        val failures = if (task.resumeAt == null && task.aliveAt - task.startedAt >= HEALTHY_MS) 1 else task.failures + 1
        val delay = RESUME_DELAYS_MS[(failures - 1).coerceAtMost(RESUME_DELAYS_MS.lastIndex)]
        val waiting = task.copy(failures = failures, resumeAt = now() + delay)
        tasks[task.conversationId] = waiting
        return waiting.takeIf { failures == NOTIFY_FAILURES }
    }

    private fun persist() = save(tasks.values.toList())

    companion object {
        /** A run of this length made progress, and the count of interruptions starts again. */
        const val HEALTHY_MS = 10 * 60_000L

        /** The user hears once about a task that does not get on, after about two hours. */
        const val NOTIFY_FAILURES = 8

        /** The last one repeats without an end: only the user or a permanent error ends a task. */
        val RESUME_DELAYS_MS = listOf(10_000L, 30_000L, 2 * 60_000L, 5 * 60_000L, 10 * 60_000L, 30 * 60_000L)
    }
}
