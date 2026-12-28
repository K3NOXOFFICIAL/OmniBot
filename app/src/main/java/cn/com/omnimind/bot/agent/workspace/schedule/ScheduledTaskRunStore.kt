package cn.com.omnimind.bot.agent

import android.content.SharedPreferences
import cn.com.omnimind.baselib.util.OmniLog
import com.google.gson.Gson
import com.google.gson.reflect.TypeToken
import java.util.UUID

/**
 * The last runs of each scheduled task, newest first, kept in the preferences of the task store.
 * A run is open until it has a terminal outcome; terminal outcomes never change.
 */
internal class ScheduledTaskRunStore(private val prefs: SharedPreferences) {
    companion object {
        const val MAX_RUNS_PER_TASK = 50
        const val MAX_FINISHED_ONE_SHOT_RUNS = 20
        const val MAX_ERROR_LENGTH = 200
        const val KEY_RUNS_JSON = "workspace_scheduled_task_runs_json_v1"

        const val COMPLETED = "completed"
        const val FAILED = "failed"
        const val CANCELLED = "cancelled"
        const val NEEDS_APPROVAL = "needs_approval"
        const val INTERRUPTED = "interrupted"
        /** The task was still running at this scheduled time. */
        const val SKIPPED = "skipped"

        private const val TAG = "ScheduledTaskRunStore"

        // Every caller builds its own store, so the lock and the live runs are process-wide.
        private val lock = Any()
        private val liveRunIds = mutableSetOf<String>()
        private val gson = Gson()
    }

    private data class Run(
        val runId: String,
        val taskId: String,
        val title: String,
        val startedAt: Long,
        val endedAt: Long? = null,
        /** Null while the run goes on without a pending approval. */
        val outcome: String? = null,
        val error: String? = null,
        val conversationId: Long? = null,
        /** The one-shot task of this run ran to its end and no longer exists. */
        val oneShotFinished: Boolean = false,
        /** The user started this run. False for runs stored before the field existed. */
        val runNow: Boolean = false,
        /** The stored task when the run began. Null for runs stored before the field existed. */
        val taskVersion: String? = null
    ) {
        val isOpen: Boolean get() = outcome == null || outcome == NEEDS_APPROVAL
    }

    fun start(taskId: String, title: String, runNow: Boolean, taskVersion: String): String = synchronized(lock) {
        val run = Run(
            UUID.randomUUID().toString(), taskId, title, System.currentTimeMillis(), runNow = runNow,
            taskVersion = taskVersion
        )
        liveRunIds += run.runId
        save(listOf(run) + load())
        run.runId
    }

    fun skip(taskId: String, title: String) = update { runs ->
        listOf(
            Run(
                UUID.randomUUID().toString(), taskId, title, System.currentTimeMillis(),
                outcome = SKIPPED
            )
        ) + runs
    }

    fun attachConversation(runId: String, conversationId: Long) =
        updateOpen(runId) { it.copy(conversationId = conversationId) }

    fun needsApproval(runId: String) = updateOpen(runId) { it.copy(outcome = NEEDS_APPROVAL) }

    fun finish(runId: String, outcome: String, error: String? = null) = synchronized(lock) {
        liveRunIds -= runId
        updateOpen(runId) {
            it.copy(
                outcome = outcome,
                error = error?.trim()?.take(MAX_ERROR_LENGTH)?.ifEmpty { null },
                endedAt = System.currentTimeMillis()
            )
        }
    }

    /**
     * Closes the runs that an earlier process left open. Their end time is not known.
     * Returns the tasks whose scheduled run, not one the user started, was interrupted, each
     * with the task version of its newest such run.
     */
    fun interruptStaleRuns(): Map<String, String?> = synchronized(lock) {
        val stale = load().filter { it.isOpen && it.runId !in liveRunIds }
        update { runs -> runs.map { if (it in stale) it.copy(outcome = INTERRUPTED) else it } }
        stale.filterNot { it.runNow }.distinctBy { it.taskId }.associate { it.taskId to it.taskVersion }
    }

    fun moveToFinishedOneShots(taskId: String) = update { runs ->
        val (moved, rest) = runs.partition { !it.oneShotFinished && it.taskId == taskId }
        moved.map { it.copy(oneShotFinished = true) } + rest
    }

    fun clear(taskIds: Collection<String>) = update { runs ->
        runs.filterNot { !it.oneShotFinished && it.taskId in taskIds }
    }

    /** Runs of [taskId], or of the finished one-shot tasks when it is null. */
    fun list(taskId: String?): List<Map<String, Any?>> = synchronized(lock) { load() }
        .filter { if (taskId == null) it.oneShotFinished else !it.oneShotFinished && it.taskId == taskId }
        .map {
            mapOf(
                "runId" to it.runId,
                "taskId" to it.taskId,
                "title" to it.title,
                "startedAt" to it.startedAt,
                "endedAt" to it.endedAt,
                "outcome" to it.outcome,
                "error" to it.error,
                "conversationId" to it.conversationId
            )
        }

    private fun updateOpen(runId: String, change: (Run) -> Run) = update { runs ->
        runs.map { if (it.runId == runId && it.isOpen) change(it) else it }
    }

    private fun update(change: (List<Run>) -> List<Run>) = synchronized(lock) {
        val current = load()
        val next = change(current)
        if (next != current) save(next)
    }

    private fun load(): List<Run> {
        val raw = prefs.getString(KEY_RUNS_JSON, null).orEmpty()
        if (raw.isEmpty()) return emptyList()
        return runCatching {
            gson.fromJson<List<Run>>(raw, object : TypeToken<List<Run>>() {}.type)
        }.getOrElse {
            OmniLog.w(TAG, "parse scheduled task runs failed: ${it.message}")
            emptyList()
        }
    }

    private fun save(runs: List<Run>) {
        val (finished, current) = runs.partition { it.oneShotFinished }
        // Skips count apart: many of them during one long run must not push that run out.
        val kept = current.groupBy { it.taskId to (it.outcome == SKIPPED) }.values
            .flatMap { it.take(MAX_RUNS_PER_TASK) }.toSet()
        val bounded = finished.take(MAX_FINISHED_ONE_SHOT_RUNS) + current.filter { it in kept }
        prefs.edit().putString(KEY_RUNS_JSON, gson.toJson(bounded)).apply()
    }
}
