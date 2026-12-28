package cn.com.omnimind.baselib.vscreen

/** The task calls of Android behind [VirtualScreenTaskGuard]. */
internal interface VirtualScreenTaskCalls {
    /** The root tasks of all displays from one snapshot, front first on each display. */
    fun allTasks(): List<VirtualScreenTask>
    fun returnToMain(task: VirtualScreenTask, inFront: Boolean)
    fun moveToMain(task: VirtualScreenTask)
    fun removeTask(taskId: Int)
}

/** Keeps the tasks of the user on the main display while the virtual display [displayId] is open. */
internal class VirtualScreenTaskGuard(
    private val displayId: Int,
    private val calls: VirtualScreenTaskCalls,
    private val sleep: (Long) -> Unit,
    private val warn: (String) -> Unit,
) {
    /** Every task seen on the main display, and whether it was in front there the last time. */
    private val mainTasks = HashMap<Int, Boolean>()
    /** Background tasks an app opened by launch brought along. They stay until close. */
    private val lent = HashSet<Int>()
    private val launched = HashSet<String>()
    private var pulls = 0
    private var lastPulled = ""

    /** The app may bring its own background task from the main display. */
    @Synchronized
    fun allowLent(packageName: String) {
        launched += packageName
    }

    /** Puts back what was pulled from the main display and then throws IN_USE. Returns all tasks otherwise. */
    @Synchronized
    fun check(): List<VirtualScreenTask> {
        val tasks = calls.allTasks()
        val pulled = userTasks(tasks).filterNot(::isLent)
        remember(tasks)
        if (pulled.isEmpty()) return tasks
        pulls++
        lastPulled = pulled.mapNotNull { it.topPackage ?: it.packages.firstOrNull() }.distinct().joinToString()
        // Every task gets its try, also after one failed.
        if (pulled.map(::giveBack).any { !it }) notReturned()
        throw inUse()
    }

    /** Runs an input and watches for a pull shortly after it, also one that a capture beside it put back. */
    fun <T> watch(stopped: () -> Boolean, input: () -> T): T {
        check()
        val before = synchronized(this) { pulls }
        val result = input()
        repeat(SETTLE_STEPS + 1) { step ->
            if (stopped()) return result
            if (step > 0) sleep(SETTLE_STEP_MS)
            check()
            synchronized(this) { if (pulls != before) throw inUse() }
        }
        return result
    }

    /** Returns every task of the user and removes the others. Throws while a task of the user is still here. */
    @Synchronized
    fun clear() {
        returnAll()
        here().flatMap { it.taskIds }.distinct().forEach { id ->
            runCatching { calls.removeTask(id) }.onFailure { warn("Could not remove a task: ${it.javaClass.simpleName}") }
        }
        var steps = 0
        while (here().isNotEmpty() && steps++ < CLEAR_STEPS) sleep(SETTLE_STEP_MS)
        // An app may have pulled a task while the others went away.
        returnAll()
    }

    private fun returnAll() {
        val tasks = calls.allTasks()
        val user = userTasks(tasks)
        remember(tasks)
        if (user.map(::giveBack).any { !it }) notReturned()
    }

    private fun here(): List<VirtualScreenTask> = calls.allTasks().filter { it.displayId == displayId }

    private fun userTasks(tasks: List<VirtualScreenTask>): List<VirtualScreenTask> =
        VirtualScreenRules.borrowed(tasks.filter { it.displayId == displayId }, mainTasks.keys)

    private fun wasInFront(task: VirtualScreenTask): Boolean = task.taskIds.any { mainTasks[it] == true }

    private fun isLent(task: VirtualScreenTask): Boolean {
        if (task.taskIds.any { it in lent }) return true
        if (wasInFront(task) || task.packages.none { it in launched }) return false
        lent += task.taskIds
        return true
    }

    private fun remember(tasks: List<VirtualScreenTask>) {
        val main = tasks.filter { it.displayId == VirtualScreenPlatform.MAIN_DISPLAY }
        for (task in main) {
            val inFront = VirtualScreenRules.inFront(main, task)
            task.taskIds.forEach { mainTasks[it] = inFront }
            // Back on the main display it is no longer lent.
            lent -= task.taskIds.toSet()
        }
    }

    private fun giveBack(task: VirtualScreenTask): Boolean {
        val inFront = wasInFront(task)
        repeat(RETURN_TRIES) {
            val moved = attempt { calls.returnToMain(task, inFront) }
            if (moved && !isHere(task)) return true
            sleep(SETTLE_STEP_MS)
        }
        if (isHere(task)) attempt { calls.moveToMain(task) }
        return !isHere(task)
    }

    private fun attempt(move: () -> Unit): Boolean = runCatching(move)
        .onFailure { warn("Could not return a task to the main screen: ${it.javaClass.simpleName}") }.isSuccess

    // Without an answer the task counts as still here, so the display is not released.
    private fun isHere(task: VirtualScreenTask): Boolean =
        runCatching { here().any { other -> other.taskIds.any { it in task.taskIds } } }.getOrDefault(true)

    private fun inUse() = VirtualScreenException(VirtualScreenException.IN_USE, lastPulled)

    private fun notReturned(): Nothing = throw VirtualScreenException(
        VirtualScreenException.FAILED, "An app of the main screen could not be moved back. Try again.",
    )

    private companion object {
        const val RETURN_TRIES = 3
        const val SETTLE_STEPS = 5
        const val SETTLE_STEP_MS = 75L
        const val CLEAR_STEPS = 20
    }
}
