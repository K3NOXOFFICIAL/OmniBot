package cn.com.omnimind.bot.agent

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Base64
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.agent.runtime.AgentRuntimeManager
import cn.com.omnimind.bot.agent.runtime.AcpAgentProfileStore
import cn.com.omnimind.bot.webchat.ConversationDomainService
import cn.com.omnimind.bot.webchat.WebAgentRunApproval
import cn.com.omnimind.bot.webchat.WebAgentRunBridge
import cn.com.omnimind.bot.webchat.WebAgentRunOutcome
import cn.com.omnimind.bot.webchat.isCancelledAgentTurn
import com.google.gson.Gson
import com.google.gson.reflect.TypeToken
import kotlinx.coroutines.runBlocking
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayInputStream
import java.io.ObjectInputStream
import java.security.MessageDigest
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.OffsetDateTime
import java.time.ZoneId

class WorkspaceScheduledTaskScheduler(
    private val context: Context
) {
    companion object {
        const val ACTION_SCHEDULED_TASK_TRIGGER =
            "cn.com.omnimind.bot.agent.ACTION_WORKSPACE_SCHEDULED_TASK_TRIGGER"
        const val EXTRA_TASK_ID = "taskId"
        private const val PREVIEW_COUNT = 3

        private const val TAG = "WorkspaceTaskScheduler"
        private const val PREFS_NAME = "workspace_scheduled_tasks_native"
        private const val KEY_TASKS_JSON = "workspace_scheduled_tasks_json_v1"
        private const val FLUTTER_PREFS_NAME = "FlutterSharedPreferences"
        private const val FLUTTER_PREF_PREFIX = "flutter."
        private const val FLUTTER_SCHEDULED_TASKS_KEY = "${FLUTTER_PREF_PREFIX}scheduled_tasks"
        private const val LIST_PREFIX = "VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu"
        private const val JSON_LIST_PREFIX = "$LIST_PREFIX!"
        const val EXTRA_RUN_NOW = "runNow"
        private const val RECURRENCE_KEY = "recurrence"
        private const val SUBAGENT_MODE = "subagent"
        private const val ASK_BEFORE_PRIVILEGED_KEY = "askBeforePrivilegedActions"

        // Every caller builds its own scheduler, so the lock and the active runs are process-wide.
        private val tasksLock = Any()
        private val activeRuns = mutableMapOf<String, ActiveRun>()

        private var sharedRunBridge: WebAgentRunBridge? = null

        // One bridge for all runs: a new one would take over the events of a run still going.
        private fun runBridge(appContext: Context): WebAgentRunBridge = synchronized(tasksLock) {
            sharedRunBridge ?: WebAgentRunBridge(
                context = appContext,
                manager = AgentRuntimeManager.getInstance(appContext),
                listenerKey = "scheduler"
            ).also { sharedRunBridge = it }
        }
    }

    /** REQUESTED reserves a run-now until its broadcast arrives. */
    private enum class ActiveRun { REQUESTED, RUN_NOW, SCHEDULED }

    private data class StoredTask(
        val taskId: String,
        val title: String,
        val targetKind: String = SUBAGENT_MODE,
        val scheduleType: String = "fixed_time",
        val fixedTime: String? = null,
        val countdownMinutes: Int? = null,
        val repeatDaily: Boolean = false,
        val enabled: Boolean = true,
        val nextExecutionTime: Long? = null,
        val subagentConversationId: String? = null,
        val parentConversationId: String? = null,
        val parentConversationMode: String? = null,
        val subagentPrompt: String? = null,
        val notificationEnabled: Boolean = true,
        val createdAt: Long = 0,
        // Off for tasks stored before the switch existed.
        val askBeforePrivilegedActions: Boolean = false,
        /** See [ScheduleRecurrence]; null keeps the fixedTime / countdown / repeatDaily schedule. */
        val recurrence: String? = null,
        /** Null runs the built-in Agent with its selected model. */
        val agentId: String? = null,
        val model: String? = null
    ) {
        val isRecurring: Boolean get() = repeatDaily || recurrence != null
    }

    private val appContext = context.applicationContext
    private val gson = Gson()
    private val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    private val runs = ScheduledTaskRunStore(prefs)
    private val agentRunBridge by lazy { runBridge(appContext) }

    /** Model-facing creation owns the new identity; sync/import retains upsert. */
    fun createTask(rawTask: Map<String, Any?>): Map<String, Any?> {
        return upsertTask(rawTask + mapOf(
            "taskId" to java.util.UUID.randomUUID().toString(),
            "createdAt" to System.currentTimeMillis(),
            ASK_BEFORE_PRIVILEGED_KEY to true
        ))
    }

    /**
     * Write path for Agents, which cannot switch approval off: not by argument, and not by
     * giving new work to a task that runs without approval.
     */
    fun upsertTaskFromAgent(rawTask: Map<String, Any?>): Map<String, Any?> {
        return synchronized(tasksLock) {
            val taskId = rawTask["taskId"]?.toString()?.trim()?.ifEmpty { null }
                ?: rawTask["id"]?.toString()?.trim().orEmpty()
            val existing = loadTaskMapMutable()[taskId]
            val prompt = rawTask["subagentPrompt"]?.toString()?.trim()?.ifEmpty { null }
            val ask = existing == null || existing.askBeforePrivilegedActions ||
                (prompt != null && prompt != existing.subagentPrompt) ||
                ("agentId" in rawTask && textOrNull(rawTask["agentId"]) != existing.agentId)
            // A new plain schedule replaces a recurrence, which would otherwise win silently.
            val replacesRecurrence = RECURRENCE_KEY !in rawTask &&
                listOf("fixedTime", "countdownMinutes", "repeatDaily").any { rawTask[it] != null }
            upsertTask(
                rawTask + (ASK_BEFORE_PRIVILEGED_KEY to ask) +
                    if (replacesRecurrence) mapOf(RECURRENCE_KEY to null) else emptyMap()
            )
        }
    }

    /** The copy starts paused, so it cannot run beside the original before the user edits it. */
    fun duplicateTask(taskId: String, title: String): Map<String, Any?> {
        return synchronized(tasksLock) {
            val source = requireNotNull(loadTaskMapMutable()[taskId.trim()]) {
                "Scheduled task not found: $taskId"
            }
            createTask(taskPayload(source) + mapOf("title" to title, "enabled" to false))
        }
    }

    /** Starts the task through the alarm receiver, so it runs exactly as a scheduled run does. */
    fun requestRunNow(taskId: String): Boolean {
        val normalizedId = taskId.trim()
        synchronized(tasksLock) {
            require(loadTaskMapMutable().containsKey(normalizedId)) {
                "Scheduled task not found: $taskId"
            }
            if (normalizedId in activeRuns) return false
            activeRuns[normalizedId] = ActiveRun.REQUESTED
        }
        appContext.sendBroadcast(
            Intent(appContext, WorkspaceScheduledTaskReceiver::class.java).apply {
                action = ACTION_SCHEDULED_TASK_TRIGGER
                putExtra(EXTRA_TASK_ID, normalizedId)
                putExtra(EXTRA_RUN_NOW, true)
            }
        )
        return true
    }

    fun previewRecurrence(recurrence: String): List<Long> = ScheduleRecurrence.parse(recurrence)
        .preview(System.currentTimeMillis(), ZoneId.systemDefault(), PREVIEW_COUNT)

    fun upsertTask(rawTask: Map<String, Any?>): Map<String, Any?> {
        return synchronized(tasksLock) {
            val taskId = rawTask["taskId"]?.toString()?.trim()
                ?.ifEmpty { null }
                ?: rawTask["id"]?.toString()?.trim().orEmpty()
            require(taskId.isNotEmpty()) { "taskId is empty" }
            val existingMap = loadTaskMapMutable()
            val existing = existingMap[taskId]
            var task = parseTask(rawTask, existing)
            task.recurrence?.let(ScheduleRecurrence::parse)
            if (existing != null && existing.recurrence != task.recurrence) {
                task = task.copy(nextExecutionTime = null)
            }
            if (task.enabled) {
                requireUsableFixedTime(task)
                task = task.copy(
                    nextExecutionTime = resolveNextExecutionAt(
                        task = task,
                        nowMillis = System.currentTimeMillis(),
                        preferExistingFuture = true
                    )
                )
                scheduleAlarm(task)
            } else {
                cancelAlarm(task.taskId)
                task = task.copy(nextExecutionTime = null)
            }
            existingMap[task.taskId] = task
            persistTaskMap(existingMap)
            upsertTaskInFlutterStorage(task)
            mapOf(
                "taskId" to task.taskId,
                "enabled" to task.enabled,
                "targetKind" to task.targetKind,
                "nextExecutionTime" to task.nextExecutionTime
            )
        }
    }

    fun deleteTask(taskId: String): Boolean {
        return synchronized(tasksLock) {
            val normalizedId = taskId.trim()
            if (normalizedId.isEmpty()) return false
            val existingMap = loadTaskMapMutable()
            val removed = existingMap.remove(normalizedId) != null
            cancelAlarm(normalizedId)
            persistTaskMap(existingMap)
            removeTaskFromFlutterStorage(normalizedId)
            runs.clear(listOf(normalizedId))
            removed
        }
    }

    /** Run history of [taskId], or of the finished one-shot tasks when it is null. */
    fun listRuns(taskId: String?): List<Map<String, Any?>> = runs.list(taskId)

    fun listTasks(): List<Map<String, Any?>> {
        return loadTaskMapMutable().values.map(::taskPayload)
    }

    /** Agent-facing, see [upsertTaskFromAgent]. */
    fun updateTask(rawTask: Map<String, Any?>): Map<String, Any?> {
        return synchronized(tasksLock) {
            val taskId = rawTask["taskId"]?.toString()?.trim()?.ifEmpty { null }
                ?: rawTask["id"]?.toString()?.trim().orEmpty()
            require(taskId.isNotEmpty()) { "taskId is empty" }
            require(loadTaskMapMutable().containsKey(taskId)) { "Scheduled task not found: $taskId" }
            upsertTaskFromAgent(rawTask)
        }
    }

    fun syncTasks(rawTasks: List<Map<String, Any?>>): Map<String, Any?> {
        return synchronized(tasksLock) {
            val existingMap = loadTaskMapMutable()
            val nextMap = mutableMapOf<String, StoredTask>()
            rawTasks.forEach { raw ->
                val taskId = raw["taskId"]?.toString()?.trim()
                    ?.ifEmpty { null }
                    ?: raw["id"]?.toString()?.trim().orEmpty()
                if (taskId.isEmpty()) return@forEach
                val stored = existingMap[taskId]
                var task = parseTask(raw, stored)
                // As in rescheduleAllEnabled: the end of its scheduled run decides about a
                // one-shot, unless the user changed it. Only its time would change here.
                if (stored != null && stored.enabled && !stored.isRecurring &&
                    activeRuns[taskId] == ActiveRun.SCHEDULED &&
                    task.copy(nextExecutionTime = null) == stored.copy(nextExecutionTime = null)
                ) {
                    stored.nextExecutionTime?.takeIf { it > System.currentTimeMillis() }
                        ?.let { scheduleAlarm(stored) }
                    nextMap[taskId] = stored
                    return@forEach
                }
                if (task.enabled) {
                    task = task.copy(
                        nextExecutionTime = resolveNextExecutionAt(
                            task = task,
                            nowMillis = System.currentTimeMillis(),
                            preferExistingFuture = true
                        )
                    )
                    scheduleAlarm(task)
                } else {
                    task = task.copy(nextExecutionTime = null)
                    cancelAlarm(taskId)
                }
                nextMap[taskId] = task
            }

            val removedIds = existingMap.keys - nextMap.keys
            removedIds.forEach { removedId -> cancelAlarm(removedId) }
            runs.clear(removedIds)

            persistTaskMap(nextMap)
            mapOf(
                "count" to nextMap.size,
                "enabledCount" to nextMap.values.count { it.enabled }
            )
        }
    }

    fun rescheduleAllEnabled() {
        synchronized(tasksLock) {
            // Also called while runs go on, for example after a time change; those stay open.
            val interrupted = runs.interruptStaleRuns()
            val source = loadTaskMapMutable()
            if (source.isEmpty()) return
            val now = System.currentTimeMillis()
            val nextMap = mutableMapOf<String, StoredTask>()
            source.values.forEach { task ->
                // The run may already have acted, so a one-shot does not run again by itself.
                // A reschedule during the run is kept; a run without a version counts as unchanged.
                if (task.enabled && !task.isRecurring && task.taskId in interrupted &&
                    interrupted[task.taskId].let { it == null || it == version(task) }
                ) {
                    nextMap[task.taskId] = disable(task)
                    return@forEach
                }
                if (!task.enabled) {
                    cancelAlarm(task.taskId)
                    nextMap[task.taskId] = task.copy(nextExecutionTime = null)
                    return@forEach
                }
                // The end of its scheduled run decides about a one-shot. A new time from here
                // would count as an edit, and a run that dies would not disable the task.
                if (!task.isRecurring && activeRuns[task.taskId] == ActiveRun.SCHEDULED) {
                    task.nextExecutionTime?.takeIf { it > now }?.let { scheduleAlarm(task) }
                    nextMap[task.taskId] = task
                    return@forEach
                }
                val nextExecution = resolveNextExecutionAt(
                    task = task,
                    nowMillis = now,
                    preferExistingFuture = true
                )
                if (nextExecution == null) {
                    nextMap[task.taskId] = disable(task)
                    return@forEach
                }
                val normalized = task.copy(nextExecutionTime = nextExecution)
                nextMap[task.taskId] = normalized
                scheduleAlarm(normalized)
            }
            persistTaskMap(nextMap)
        }
    }

    /** Cancels the alarm and shows the task as paused. The caller persists the returned task. */
    private fun disable(task: StoredTask): StoredTask {
        cancelAlarm(task.taskId)
        return task.copy(enabled = false, nextExecutionTime = null)
            .also(::upsertTaskInFlutterStorage)
    }

    /** Changes with every change to the stored task, its time included. */
    private fun version(task: StoredTask): String = MessageDigest.getInstance("SHA-256")
        .digest(gson.toJson(task).toByteArray())
        .joinToString("") { "%02x".format(it) }

    /** [runNow] is a run the user started: it also runs a paused task and leaves the schedule alone. */
    fun onAlarmTriggered(taskId: String, runNow: Boolean = false) {
        val normalizedId = taskId.trim()
        if (normalizedId.isEmpty()) return
        val (current, runId) = synchronized(tasksLock) {
            if (runNow) activeRuns.remove(normalizedId, ActiveRun.REQUESTED)
            val taskMap = loadTaskMapMutable()
            val task = taskMap[normalizedId] ?: return
            if (!task.enabled && !runNow) {
                cancelAlarm(normalizedId)
                return
            }
            val active = activeRuns[normalizedId]
            if (active != null) {
                // A one-shot waits for a run now and is armed again when it ends. A reschedule
                // during its scheduled run may fire it again; that is no occurrence of its own.
                if (!runNow && task.isRecurring) {
                    runs.skip(normalizedId, task.title)
                    advanceSchedule(taskMap, task)
                }
                return
            }
            // Before the run: it may wait for an approval for hours, or die with the process.
            if (!runNow && task.isRecurring) advanceSchedule(taskMap, task)
            val runId = runs.start(normalizedId, task.title, runNow, version(task))
            activeRuns[normalizedId] = if (runNow) ActiveRun.RUN_NOW else ActiveRun.SCHEDULED
            task to runId
        }

        var ranToEnd = false
        try {
            runCatching {
                ranToEnd = executeTask(current, runId)
            }.onFailure {
                // Covers failures before the bridge; a run that the bridge ended keeps its outcome.
                runs.finish(runId, ScheduledTaskRunStore.FAILED, it.message ?: it.javaClass.simpleName)
                OmniLog.e(TAG, "execute scheduled task failed: ${it.message}")
            }
        } finally {
            synchronized(tasksLock) {
                activeRuns.remove(normalizedId)
                finishRun(current, ranToEnd, runNow)
            }
        }
    }

    /** Arms the occurrence after the one that is due now; a task without one is kept disabled. */
    private fun advanceSchedule(taskMap: MutableMap<String, StoredTask>, task: StoredTask) {
        val nextExecution = if (task.isRecurring) {
            resolveNextExecutionAt(
                task = task,
                nowMillis = System.currentTimeMillis(),
                preferExistingFuture = false
            )
        } else {
            null
        }
        val advanced = if (nextExecution == null) {
            disable(task)
        } else {
            task.copy(nextExecutionTime = nextExecution).also(::upsertTaskInFlutterStorage)
        }
        taskMap[task.taskId] = advanced
        persistTaskMap(taskMap)
        scheduleAlarm(advanced)
    }

    /** Applies the outcome to the stored task, which may have changed while [executed] ran. */
    private fun finishRun(executed: StoredTask, ranToEnd: Boolean, runNow: Boolean) {
        val taskId = executed.taskId
        val taskMap = loadTaskMapMutable()
        val latest = taskMap[taskId] ?: return
        val now = System.currentTimeMillis()
        if (runNow || latest.copy(nextExecutionTime = null) != executed.copy(nextExecutionTime = null)) {
            // The edit scheduled itself, and a manual run changes no schedule. Only the alarm of
            // a one-shot that fired during the run needs a new one.
            if (!latest.isRecurring && latest.enabled &&
                (latest.nextExecutionTime ?: now) < now
            ) {
                scheduleAlarm(latest)
            }
            return
        }

        // The next occurrence was armed when this one started.
        if (latest.isRecurring) return
        if (!ranToEnd) {
            // Keep the task so it can be enabled again. No automatic retry: the run may have
            // failed after it already acted on the device.
            taskMap[taskId] = disable(latest)
            persistTaskMap(taskMap)
        } else {
            taskMap.remove(taskId)
            persistTaskMap(taskMap)
            cancelAlarm(taskId)
            removeTaskFromFlutterStorage(taskId)
            runs.moveToFinishedOneShots(taskId)
        }
    }

    /** False when the user cancelled the run. */
    private fun executeTask(task: StoredTask, runId: String): Boolean {
        return executeSubagentTask(task, runId)
    }

    private fun taskPayload(task: StoredTask): Map<String, Any?> = linkedMapOf(
        "taskId" to task.taskId,
        "title" to task.title,
        "createdAt" to task.createdAt,
        "targetKind" to task.targetKind,
        "scheduleType" to task.scheduleType,
        "fixedTime" to task.fixedTime,
        "countdownMinutes" to task.countdownMinutes,
        "repeatDaily" to task.repeatDaily,
        "enabled" to task.enabled,
        "nextExecutionTime" to task.nextExecutionTime,
        "subagentConversationId" to task.subagentConversationId,
        "parentConversationId" to task.parentConversationId,
        "parentConversationMode" to task.parentConversationMode,
        "subagentPrompt" to task.subagentPrompt,
        "notificationEnabled" to task.notificationEnabled,
        ASK_BEFORE_PRIVILEGED_KEY to task.askBeforePrivilegedActions,
        RECURRENCE_KEY to task.recurrence,
        "agentId" to task.agentId,
        "model" to task.model,
    )

    private fun executeSubagentTask(task: StoredTask, runId: String): Boolean {
        val prompt = task.subagentPrompt?.trim().orEmpty()
        require(prompt.isNotEmpty()) { "subagentPrompt is empty" }
        val conversationId = createSubagentRunConversation(task)
        runs.attachConversation(runId, conversationId)
        val args = mutableMapOf<String, Any?>(
            "taskId" to "subagent_schedule_${System.currentTimeMillis()}_${task.taskId}",
            "userMessage" to prompt,
            "conversationId" to conversationId,
            "conversationMode" to SUBAGENT_MODE,
            "scheduledTaskId" to task.taskId,
            "scheduledTaskTitle" to task.title,
            "scheduleNotificationEnabled" to task.notificationEnabled
        )
        val response = runBlocking {
            agentRunBridge.startRun(
                taskId = args["taskId"].toString(),
                conversationId = conversationId,
                conversationMode = SUBAGENT_MODE,
                userMessage = prompt,
                attachments = emptyList(),
                cwd = null,
                agentId = task.agentId ?: AcpAgentProfileStore.XIAOWAN_AGENT_ID,
                model = task.model,
                approval = if (task.askBeforePrivilegedActions) {
                    WebAgentRunApproval.ASK
                } else {
                    WebAgentRunApproval.ALLOW_WITHOUT_PROMPT
                },
                approvalNotificationTitle = args["scheduledTaskTitle"].toString(),
                onOutcome = { outcome, error -> recordOutcome(runId, outcome, error) },
            )
        }
        // A turn that ended with an error returns normally; only a failed launch throws.
        val error = response["error"]
        check(response["completed"] != true || error == null) { error.toString() }
        return !isCancelledAgentTurn(response)
    }

    private fun recordOutcome(runId: String, outcome: WebAgentRunOutcome, error: String?) {
        when (outcome) {
            WebAgentRunOutcome.NEEDS_APPROVAL -> runs.needsApproval(runId)
            WebAgentRunOutcome.COMPLETED -> runs.finish(runId, ScheduledTaskRunStore.COMPLETED)
            WebAgentRunOutcome.FAILED -> runs.finish(runId, ScheduledTaskRunStore.FAILED, error)
            WebAgentRunOutcome.CANCELLED -> runs.finish(runId, ScheduledTaskRunStore.CANCELLED)
        }
    }

    private fun createSubagentRunConversation(task: StoredTask): Long {
        val parentConversationId = task.parentConversationId?.trim()?.toLongOrNull()
            ?: task.subagentConversationId?.trim()?.toLongOrNull()
        val parentConversationMode = task.parentConversationMode
            ?.trim()
            ?.ifEmpty { null }
        return runBlocking {
            val conversation = ConversationDomainService(appContext).createConversation(
                title = task.title.ifBlank { t("SubAgent 定时任务", "SubAgent scheduled task") },
                mode = SUBAGENT_MODE,
                parentConversationId = parentConversationId?.takeIf { it > 0L },
                parentConversationMode = parentConversationMode,
                scheduledTaskId = task.taskId,
                agentId = task.agentId ?: AcpAgentProfileStore.XIAOWAN_AGENT_ID,
            )
            requireNotNull(conversation["id"] as? Number).toLong()
        }
    }

    private fun parseTask(rawTask: Map<String, Any?>, existing: StoredTask?): StoredTask {
        val taskId = rawTask["taskId"]?.toString()?.trim()
            ?.ifEmpty { null }
            ?: rawTask["id"]?.toString()?.trim().orEmpty()
        require(taskId.isNotEmpty()) { "taskId is empty" }

        val requestedTargetKind = rawTask["targetKind"]?.toString()?.trim().orEmpty()
            .ifEmpty { existing?.targetKind ?: SUBAGENT_MODE }
            .lowercase()
        require(requestedTargetKind == SUBAGENT_MODE) { "targetKind only supports subagent" }
        val scheduleType = normalizeScheduleType(
            rawTask["scheduleType"]?.toString()
                ?: rawTask["type"]?.toString()
                ?: existing?.scheduleType
        )
        val fixedTime = rawTask["fixedTime"]?.toString()?.trim()?.ifEmpty { null }
            ?: existing?.fixedTime
        val countdownMinutes = toInt(rawTask["countdownMinutes"]) ?: existing?.countdownMinutes
        val repeatDaily = (rawTask["repeatDaily"] as? Boolean) ?: existing?.repeatDaily ?: false
        val enabled = when (val value = rawTask["enabled"] ?: rawTask["isEnabled"]) {
            is Boolean -> value
            else -> existing?.enabled ?: true
        }
        val nextExecutionTime = toLong(rawTask["nextExecutionTime"]) ?: existing?.nextExecutionTime

        val title = rawTask["title"]?.toString()?.trim().orEmpty()
            .ifEmpty { existing?.title ?: t("定时任务", "Scheduled task") }
        val subagentConversationId =
            rawTask["subagentConversationId"]?.toString()?.trim()?.ifEmpty { null }
                ?: existing?.subagentConversationId
        val parentConversationId =
            rawTask["parentConversationId"]?.toString()?.trim()?.ifEmpty { null }
                ?: rawTask["subagentParentConversationId"]?.toString()?.trim()?.ifEmpty { null }
                ?: existing?.parentConversationId
        val parentConversationMode =
            rawTask["parentConversationMode"]?.toString()?.trim()?.ifEmpty { null }
                ?: rawTask["subagentParentConversationMode"]?.toString()?.trim()?.ifEmpty { null }
                ?: existing?.parentConversationMode
        val subagentPrompt = rawTask["subagentPrompt"]?.toString()?.trim()?.ifEmpty { null }
            ?: existing?.subagentPrompt
        val notificationEnabled = (rawTask["notificationEnabled"] as? Boolean)
            ?: existing?.notificationEnabled
            ?: true

        return StoredTask(
            taskId = taskId,
            title = title,
            targetKind = SUBAGENT_MODE,
            scheduleType = scheduleType,
            fixedTime = fixedTime,
            countdownMinutes = countdownMinutes,
            repeatDaily = repeatDaily,
            enabled = enabled,
            nextExecutionTime = nextExecutionTime,
            subagentConversationId = subagentConversationId,
            parentConversationId = parentConversationId,
            parentConversationMode = parentConversationMode,
            subagentPrompt = subagentPrompt,
            notificationEnabled = notificationEnabled,
            createdAt = toLong(rawTask["createdAt"]) ?: existing?.createdAt ?: 0,
            askBeforePrivilegedActions = (rawTask[ASK_BEFORE_PRIVILEGED_KEY] as? Boolean)
                ?: existing?.askBeforePrivilegedActions
                ?: false,
            recurrence = optionalText(rawTask, RECURRENCE_KEY, existing?.recurrence),
            agentId = optionalText(rawTask, "agentId", existing?.agentId),
            model = optionalText(rawTask, "model", existing?.model)
        )
    }

    private fun textOrNull(value: Any?): String? = value?.toString()?.trim()?.ifEmpty { null }

    /** A key that is present but null clears the value; a missing key keeps it. */
    private fun optionalText(rawTask: Map<String, Any?>, key: String, existing: String?): String? =
        if (key in rawTask) textOrNull(rawTask[key]) else existing

    private fun loadFlutterScheduledTaskMaps(): MutableList<MutableMap<String, Any?>> {
        val flutterPrefs =
            appContext.getSharedPreferences(FLUTTER_PREFS_NAME, Context.MODE_PRIVATE)
        val raw = flutterPrefs.getString(FLUTTER_SCHEDULED_TASKS_KEY, null).orEmpty().trim()
        if (raw.isEmpty()) {
            val legacySet = flutterPrefs.getStringSet(FLUTTER_SCHEDULED_TASKS_KEY, null)
            if (legacySet.isNullOrEmpty()) {
                return mutableListOf()
            }
            return legacySet.mapNotNull { item ->
                runCatching { JSONObject(item) }.getOrNull()?.let { json ->
                    val map = mutableMapOf<String, Any?>()
                    json.keys().forEach { key ->
                        val value = json.opt(key)
                        map[key] = if (value == JSONObject.NULL) null else value
                    }
                    map
                }
            }.toMutableList()
        }

        val encodedList = when {
            raw.startsWith(JSON_LIST_PREFIX) -> {
                val jsonPayload = raw.removePrefix(JSON_LIST_PREFIX)
                val jsonArray = runCatching { JSONArray(jsonPayload) }.getOrElse { JSONArray() }
                buildList {
                    for (index in 0 until jsonArray.length()) {
                        add(jsonArray.optString(index))
                    }
                }
            }

            raw.startsWith(LIST_PREFIX) -> decodeLegacyStringList(raw.removePrefix(LIST_PREFIX))
            else -> emptyList()
        }
        return encodedList.mapNotNull { item ->
            runCatching { JSONObject(item) }.getOrNull()?.let { json ->
                val map = mutableMapOf<String, Any?>()
                json.keys().forEach { key ->
                    val value = json.opt(key)
                    map[key] = if (value == JSONObject.NULL) null else value
                }
                map
            }
        }.toMutableList()
    }

    private fun decodeLegacyStringList(encoded: String): List<String> {
        return runCatching {
            ObjectInputStream(ByteArrayInputStream(Base64.decode(encoded, Base64.DEFAULT))).use {
                @Suppress("UNCHECKED_CAST")
                (it.readObject() as? List<Any?>).orEmpty().mapNotNull { item -> item?.toString() }
            }
        }.getOrElse {
            OmniLog.w(TAG, "decode legacy flutter list failed: ${it.message}")
            emptyList()
        }
    }

    private fun writeFlutterScheduledTaskMaps(tasks: List<Map<String, Any?>>) {
        val flutterPrefs =
            appContext.getSharedPreferences(FLUTTER_PREFS_NAME, Context.MODE_PRIVATE)
        val rawList = tasks.map { task -> JSONObject(task).toString() }
        val payload = JSON_LIST_PREFIX + JSONArray(rawList).toString()
        flutterPrefs.edit().putString(FLUTTER_SCHEDULED_TASKS_KEY, payload).apply()
    }

    private fun upsertTaskInFlutterStorage(task: StoredTask) {
        val list = loadFlutterScheduledTaskMaps()
        val index = list.indexOfFirst { item ->
            val id = item["id"]?.toString()?.trim().orEmpty()
            id == task.taskId
        }
        val payload = if (index >= 0) {
            list[index].toMutableMap()
        } else {
            mutableMapOf()
        }
        payload["id"] = task.taskId
        payload["title"] = task.title
        payload["createdAt"] = task.createdAt
        payload["targetKind"] = task.targetKind
        payload["type"] = if (task.scheduleType == "countdown") "countdown" else "fixedTime"
        payload["fixedTime"] = task.fixedTime
        payload["countdownMinutes"] = task.countdownMinutes
        payload["repeatDaily"] = task.repeatDaily
        payload["isEnabled"] = task.enabled
        payload["nextExecutionTime"] = task.nextExecutionTime
        payload["subagentConversationId"] = task.subagentConversationId
        payload["parentConversationId"] = task.parentConversationId
        payload["parentConversationMode"] = task.parentConversationMode
        payload["subagentPrompt"] = task.subagentPrompt
        payload["notificationEnabled"] = task.notificationEnabled
        payload[ASK_BEFORE_PRIVILEGED_KEY] = task.askBeforePrivilegedActions
        payload[RECURRENCE_KEY] = task.recurrence
        payload["agentId"] = task.agentId
        payload["model"] = task.model
        if (index >= 0) {
            list[index] = payload
        } else {
            list.add(payload)
        }
        writeFlutterScheduledTaskMaps(list)
    }

    private fun removeTaskFromFlutterStorage(taskId: String) {
        val list = loadFlutterScheduledTaskMaps()
        val next = list.filterNot { item ->
            item["id"]?.toString()?.trim().orEmpty() == taskId
        }
        writeFlutterScheduledTaskMaps(next)
    }

    private fun normalizeScheduleType(raw: String?): String {
        val normalized = raw?.trim().orEmpty()
        return when (normalized.lowercase()) {
            "countdown" -> "countdown"
            "fixed_time", "fixedtime", "fixed" -> "fixed_time"
            "scheduledtasktype.fixedtime" -> "fixed_time"
            "scheduledtasktype.countdown" -> "countdown"
            else -> "fixed_time"
        }
    }

    private fun resolveNextExecutionAt(
        task: StoredTask,
        nowMillis: Long,
        preferExistingFuture: Boolean
    ): Long? {
        if (!task.enabled) return null
        task.recurrence?.let { raw ->
            return runCatching {
                ScheduleRecurrence.parse(raw)
                    .nextAfter(nowMillis, ZoneId.systemDefault(), task.nextExecutionTime)
            }.getOrNull()
        }
        if (task.scheduleType == "countdown") {
            val existing = task.nextExecutionTime
            if (preferExistingFuture && existing != null && existing > nowMillis) {
                return existing
            }
            val minutes = task.countdownMinutes?.coerceAtLeast(1) ?: 1
            return nowMillis + minutes * 60_000L
        }

        val zone = ZoneId.systemDefault()
        val (date, time) = parseFixedTime(task.fixedTime, zone) ?: return nowMillis + 60_000L
        val now = LocalDateTime.now(zone)
        var target = (date ?: now.toLocalDate()).atTime(time)
        if (!target.isAfter(now)) {
            // An overdue dated one-shot has no later occurrence: run it late, do not lose it.
            if (date != null && !task.repeatDaily) return nowMillis + 60_000L
            target = now.toLocalDate().atTime(time)
            if (!target.isAfter(now)) {
                target = target.plusDays(1)
            }
        }
        return target.atZone(zone).toInstant().toEpochMilli()
    }

    /** Accepts "HH:mm" (no date) and ISO date-times, with or without a UTC offset. */
    private fun parseFixedTime(raw: String?, zone: ZoneId): Pair<LocalDate?, LocalTime>? {
        val value = raw?.trim().orEmpty()
        val dateTime = runCatching { LocalDateTime.parse(value) }.getOrNull()
            ?: runCatching {
                OffsetDateTime.parse(value).atZoneSameInstant(zone).toLocalDateTime()
            }.getOrNull()
        if (dateTime != null) return dateTime.toLocalDate() to dateTime.toLocalTime()
        val parts = value.split(":")
        if (parts.size != 2) return null
        val hour = parts[0].toIntOrNull()?.coerceIn(0, 23) ?: return null
        val minute = parts[1].toIntOrNull()?.coerceIn(0, 59) ?: return null
        return null to LocalTime.of(hour, minute)
    }

    private fun requireUsableFixedTime(task: StoredTask) {
        if (task.recurrence != null) return
        if (task.scheduleType == "countdown" || task.fixedTime.isNullOrBlank()) return
        val zone = ZoneId.systemDefault()
        val parsed = parseFixedTime(task.fixedTime, zone)
        require(parsed != null) {
            "fixedTime must be HH:mm or an ISO date-time: ${task.fixedTime}"
        }
        val (date, time) = parsed
        require(task.repeatDaily || date == null || date.atTime(time).isAfter(LocalDateTime.now(zone))) {
            "fixedTime is in the past: ${task.fixedTime}"
        }
    }

    private fun scheduleAlarm(task: StoredTask) {
        val triggerAt = task.nextExecutionTime ?: return
        val alarmManager = appContext.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = buildPendingIntent(task.taskId)
        alarmManager.cancel(pendingIntent)
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    triggerAt,
                    pendingIntent
                )
            }
        }.onFailure {
            OmniLog.w(TAG, "setExact failed, fallback set(): ${it.message}")
            alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAt, pendingIntent)
        }
    }

    private fun cancelAlarm(taskId: String) {
        val alarmManager = appContext.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarmManager.cancel(buildPendingIntent(taskId))
    }

    private fun buildPendingIntent(taskId: String): PendingIntent {
        val intent = Intent(appContext, WorkspaceScheduledTaskReceiver::class.java).apply {
            action = ACTION_SCHEDULED_TASK_TRIGGER
            putExtra(EXTRA_TASK_ID, taskId)
        }
        return PendingIntent.getBroadcast(
            appContext,
            ("workspace_scheduled_task_" + taskId).hashCode(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag()
        )
    }

    private fun immutableFlag(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE
        } else {
            0
        }
    }

    private fun loadTaskMapMutable(): MutableMap<String, StoredTask> {
        val raw = prefs.getString(KEY_TASKS_JSON, null).orEmpty().trim()
        if (raw.isEmpty()) return mutableMapOf()
        val list = runCatching {
            val type = object : TypeToken<List<StoredTask>>() {}.type
            gson.fromJson<List<StoredTask>>(raw, type)
        }.getOrElse {
            OmniLog.w(TAG, "parse scheduled tasks failed: ${it.message}")
            emptyList()
        }
        return list
            .filter {
                it.targetKind.equals(SUBAGENT_MODE, ignoreCase = true) &&
                    !it.subagentPrompt.isNullOrBlank()
            }
            .associateBy { it.taskId }
            .toMutableMap()
    }

    private fun persistTaskMap(tasks: Map<String, StoredTask>) {
        val payload = tasks.values.sortedBy { it.taskId }
        prefs.edit().putString(KEY_TASKS_JSON, gson.toJson(payload)).apply()
    }

    private fun toInt(value: Any?): Int? {
        return when (value) {
            is Int -> value
            is Long -> value.toInt()
            is Double -> value.toInt()
            is Float -> value.toInt()
            is String -> value.toIntOrNull()
            else -> null
        }
    }

    private fun toLong(value: Any?): Long? {
        return when (value) {
            is Long -> value
            is Int -> value.toLong()
            is Double -> value.toLong()
            is Float -> value.toLong()
            is String -> value.toLongOrNull()
            else -> null
        }
    }
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
