package cn.com.omnimind.bot.terminal

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import android.content.Context
import java.util.UUID

class EmbeddedTerminalAutoStartManager(
    private val context: Context
) {
    data class TaskRunResult(
        val taskId: String,
        val started: Boolean,
        val alreadyRunning: Boolean,
        val message: String,
        val sessionId: String
    ) {
        fun toMap(): Map<String, Any?> = mapOf(
            "taskId" to taskId,
            "started" to started,
            "alreadyRunning" to alreadyRunning,
            "message" to message,
            "sessionId" to sessionId
        )
    }

    private val store = AutoStartTaskStore(context)
    private val runtime get() = ServiceWatchdogRuntime.get(context)

    var startAfterReboot: Boolean by store::startAfterReboot

    suspend fun listTasks(): List<Map<String, Any?>> = store.load().map { snapshot(it) }

    /** Reads the task fields of a channel call. An absent field keeps its default. */
    suspend fun saveTask(fields: Map<String, Any?>): Map<String, Any?> {
        fun int(key: String, default: Int) = (fields[key] as? Number)?.toInt() ?: default
        val tasks = store.load()
        val requestedId = (fields["id"] as? String)?.trim()
        val existing = tasks.firstOrNull { it.id == requestedId }
        val defaults = existing ?: StoredAutoStartTask(UUID.randomUUID().toString(), "", "")
        val task = StoredAutoStartTask(
            id = defaults.id,
            name = (fields["name"] as? String).orEmpty(),
            command = (fields["command"] as? String).orEmpty(),
            workingDirectory = fields["workingDirectory"] as? String,
            enabled = fields["enabled"] != false,
            watchdog = fields["watchdog"] as? Boolean ?: defaults.watchdog,
            restartDelaySeconds = int("restartDelaySeconds", defaults.restartDelaySeconds),
            maxRestarts = int("maxRestarts", defaults.maxRestarts),
            windowMinutes = int("windowMinutes", defaults.windowMinutes),
            healthType = fields["healthType"] as? String ?: defaults.healthType,
            healthTarget = fields["healthTarget"] as? String ?: defaults.healthTarget,
            healthIntervalSeconds = int("healthIntervalSeconds", defaults.healthIntervalSeconds),
            healthFailureThreshold = int("healthFailureThreshold", defaults.healthFailureThreshold)
        ).validated()
        store.save(if (existing == null) tasks + task else tasks.map { if (it.id == task.id) task else it })
        runtime.onTaskSaved(task)
        return snapshot(task)
    }

    suspend fun deleteTask(taskId: String) {
        val task = find(taskId) ?: return
        store.save(store.load().filterNot { it.id == task.id })
        runtime.delete(task)
    }

    suspend fun runTaskNow(taskId: String): TaskRunResult =
        find(taskId)?.let { runtime.start(it) } ?: notFound(taskId)

    suspend fun restartTask(taskId: String): TaskRunResult =
        find(taskId)?.let { runtime.restart(it) } ?: notFound(taskId)

    suspend fun stopTask(taskId: String) {
        find(taskId)?.let { runtime.stop(it) }
    }

    suspend fun runEnabledTasksOnAppOpen() = runtime.startEnabled()

    private fun find(taskId: String) = store.load().firstOrNull { it.id == taskId.trim() }

    private fun notFound(taskId: String) = TaskRunResult(
        taskId = taskId.trim(),
        started = false,
        alreadyRunning = false,
        message = t("未找到对应的自启动任务。", "The auto-start task was not found."),
        sessionId = ""
    )

    private suspend fun snapshot(task: StoredAutoStartTask): Map<String, Any?> {
        val (status, lastOutput) = runtime.status(task.id)
        return mapOf(
            "id" to task.id,
            "name" to task.name,
            "command" to task.command,
            "workingDirectory" to task.workingDirectory,
            "enabled" to task.enabled,
            "watchdog" to task.watchdog,
            "restartDelaySeconds" to task.restartDelaySeconds,
            "maxRestarts" to task.maxRestarts,
            "windowMinutes" to task.windowMinutes,
            "healthType" to task.healthType,
            "healthTarget" to task.healthTarget,
            "healthIntervalSeconds" to task.healthIntervalSeconds,
            "healthFailureThreshold" to task.healthFailureThreshold,
            "running" to (ReTerminalSessionBridge.getSession(context, task.sessionId)?.isRunning == true),
            "sessionId" to task.sessionId,
            "state" to status.state.wire,
            "restartCount" to status.restartCount,
            "lastExitAt" to status.lastExitAt,
            "lastExitCode" to status.lastExitCode,
            "lastHealthError" to status.lastHealthError,
            "lastOutput" to lastOutput
        )
    }
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
