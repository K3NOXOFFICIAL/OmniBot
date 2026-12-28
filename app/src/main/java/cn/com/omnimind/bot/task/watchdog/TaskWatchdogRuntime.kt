package cn.com.omnimind.bot.task.watchdog

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.annotation.VisibleForTesting
import cn.com.omnimind.baselib.database.DatabaseHelper
import cn.com.omnimind.baselib.i18n.LocalizedText
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.agent.runtime.AcpPromptInputCompatibilityAdapter
import cn.com.omnimind.bot.agent.runtime.AgentRuntimeManager
import cn.com.omnimind.bot.agent.runtime.REQUIRE_APPROVAL_ARG
import cn.com.omnimind.bot.task.runtime.TaskRuntime
import cn.com.omnimind.bot.util.TaskRuntimeSettings
import cn.com.omnimind.bot.webchat.WebAgentRunApproval
import cn.com.omnimind.bot.webchat.WebAgentRunBridge
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/** Set to false for a prompt whose caller handles an interruption itself. */
internal const val AUTO_RESUME_ARG = "autoResume"

/** Marks the prompt of a continuation. */
private const val RESUMED_ARG = "resumedByWatchdog"

/**
 * Keeps Agent tasks going until they end.
 *
 * While there is a task, this holds the foreground service and the wake lock, also between an
 * interruption and the continuation. An alarm starts the process again when Android kills it.
 */
internal class TaskWatchdogRuntime(
    private val context: Context,
    private val scope: CoroutineScope,
    private val resume: suspend (WatchedTask) -> Unit,
    private val stop: suspend (conversationId: Long) -> Unit,
) {
    companion object {
        private const val TAG = "TaskWatchdog"
        private const val RUNTIME_ID = "task_watchdog"
        private const val CHECK_MS = 10 * 60_000L
        private const val MAX_REQUEST_CHARS = 4_000
        private val storedOptions = setOf(
            "agentId", "cwd", "approvalPolicy", "approvalsReviewer", "sandboxPolicy", "model", "effort",
            "collaborationMode", "conversationMode", REQUIRE_APPROVAL_ARG,
        )

        @Volatile
        private var instance: TaskWatchdogRuntime? = null

        fun get(context: Context): TaskWatchdogRuntime = instance ?: synchronized(this) {
            instance ?: create(context.applicationContext).also { instance = it }
        }

        /** Continues what ran when the process died. Every start of the process comes through here. */
        fun hasTasks(): Boolean = instance?.watchdog?.isActive == true

        fun restore(context: Context) {
            if (!TaskWatchdogStore(context).isEmpty()) get(context).update()
        }

        private fun create(context: Context): TaskWatchdogRuntime {
            val bridge by lazy {
                WebAgentRunBridge(context, AgentRuntimeManager.getInstance(context), listenerKey = "watchdog")
            }
            return TaskWatchdogRuntime(
                context,
                CoroutineScope(SupervisorJob() + Dispatchers.IO),
                resume = { task -> resumeWith(bridge, task) },
                stop = { AgentRuntimeManager.getInstance(context).stopConversation(it) },
            )
        }

        private suspend fun resumeWith(bridge: WebAgentRunBridge, task: WatchedTask) {
            val conversation = checkNotNull(DatabaseHelper.getConversationById(task.conversationId)) { "Conversation not found" }
            val ask = task.options[REQUIRE_APPROVAL_ARG] == true
            bridge.startRun(
                taskId = "resume_${UUID.randomUUID()}",
                conversationId = task.conversationId,
                conversationMode = task.options["conversationMode"]?.toString()
                    ?: conversation.mode,
                userMessage = continuation(task.request),
                attachments = emptyList(),
                cwd = null,
                agentId = task.options["agentId"]?.toString(),
                approval = if (ask) WebAgentRunApproval.ASK else WebAgentRunApproval.ALLOW_WITHOUT_PROMPT,
                // The options of the interrupted prompt decide, so a continuation never gets more rights.
                promptOptions = task.options + (RESUMED_ARG to true),
            )
        }

        @VisibleForTesting
        internal fun continuation(request: String): String =
            "[Automatic] This task was interrupted: the app, the Agent or the connection stopped. " +
                "Continue it where it stopped. First check what is already done, and do not repeat " +
                "finished steps or actions with side effects.\n\nThe request was:\n" + request

        private fun alarm(context: Context) = PendingIntent.getBroadcast(
            context, 0, Intent(context, TaskWatchdogReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private val store = TaskWatchdogStore(context)
    private val watchdog = TaskWatchdog(store.load(), store::save, System::currentTimeMillis)

    /** Can hold credentials, so it stays in memory. */
    private val environments = ConcurrentHashMap<Long, Any>()

    /** The prompt of each run, from before its Agent starts. */
    private val prompts = ConcurrentHashMap<TaskWatchdog.Run, Job>()
    private var held = false
    private var timer: Job? = null

    /**
     * Runs [prompt], a whole `session/prompt` request, and continues the task if it is interrupted.
     * [hasTurn] tells whether the Agent already works on a prompt of the conversation.
     */
    suspend fun watch(
        args: Map<String, Any?>,
        hasTurn: suspend (conversationId: Long) -> Boolean = { false },
        prompt: suspend (Map<String, Any?>) -> Any?,
    ): Any? {
        val plainArgs = args - AUTO_RESUME_ARG - RESUMED_ARG
        val conversationId = (args["conversationId"] as? Number)?.toLong()?.takeIf { it > 0 }
        if (conversationId == null || args[AUTO_RESUME_ARG] == false) return prompt(plainArgs)
        val isResume = args[RESUMED_ARG] == true
        // A new message wins over a continuation whose Agent still starts.
        val superseded = if (isResume || !watchdog.isRunning(conversationId) || hasTurn(conversationId)) {
            emptyMap()
        } else {
            prompts.filterKeys { it.conversationId == conversationId && it.isResume }
        }
        superseded.keys.forEach { watchdog.end(it, interrupted = false) }
        val run = watchdog.begin(
            conversationId, AcpPromptInputCompatibilityAdapter.normalize(args)["text"]?.toString().orEmpty().take(MAX_REQUEST_CHARS),
            args.filterKeys { it in storedOptions }, isResume,
        )
        if (run == null) {
            if (isResume) throw CancellationException("The task was stopped or replaced")
            return prompt(plainArgs)
        }
        if (!isResume) {
            environments.remove(conversationId)
            args["terminalEnvironment"]?.let { environments[conversationId] = it }
        }
        update()
        var interrupted = false
        try {
            val environment = environments[conversationId]?.let { mapOf("terminalEnvironment" to it) }.orEmpty()
            return coroutineScope {
                val work = async(start = CoroutineStart.LAZY) {
                    superseded.values.forEach { it.cancelAndJoin() }
                    prompt(plainArgs + environment)
                }
                prompts[run] = work
                // Stopped before this line: nobody could cancel the work.
                if (!watchdog.isCurrent(run)) work.cancel()
                work.await()
            }.also { interrupted = it is Map<*, *> && TaskInterruption.isInterrupted(it) }
        } catch (error: Throwable) {
            // Every stop by the user forgets the run first. So here the app closed the Agent.
            val closedByHost = error is CancellationException && currentCoroutineContext().isActive
            interrupted = closedByHost || TaskInterruption.isInterrupted(error, isResume)
            throw error
        } finally {
            prompts.remove(run)
            if (interrupted) OmniLog.w(TAG, "Task of conversation $conversationId was interrupted")
            watchdog.end(run, interrupted)?.let(::notifyStuck)
            update()
        }
    }

    /** The user stopped this task. Without a turn, [hasTurn], only this can stop its prompt. */
    fun forget(conversationId: Long, hasTurn: Boolean = true) {
        watchdog.forget(conversationId)
        if (!hasTurn) prompts.forEach { (run, job) -> if (run.conversationId == conversationId) job.cancel() }
        update()
    }

    fun conversationIds(): List<Long> = watchdog.conversationIds()

    fun stopAll() {
        watchdog.conversationIds().forEach { id ->
            val running = watchdog.isRunning(id)
            watchdog.forget(id)
            if (running) scope.launch {
                runCatching { stop(id) }.onFailure { OmniLog.e(TAG, "Unable to stop the task of conversation $id", it) }
            }
        }
        update()
    }

    /** Brings the lease, the alarm and the timer in line with the tasks. */
    @Synchronized
    fun update() {
        timer?.cancel()
        if (!watchdog.isActive) {
            if (held) {
                held = false
                environments.clear()
                TaskRuntime.finish(context, RUNTIME_ID)
                TaskRuntimeSettings.onTaskFinished(context)
                alarms().cancel(alarm(context))
            }
            return
        }
        if (!held) {
            held = true
            TaskRuntimeSettings.onTaskStarted(context)
            TaskRuntime.start(context, RUNTIME_ID)
        }
        // Android can refuse the service while the app is in the background. An alarm permits it.
        TaskRuntime.ensureService(context)
        armAlarm()
        timer = scope.launch {
            val untilResume = watchdog.nextResumeAt?.let { it - System.currentTimeMillis() } ?: CHECK_MS
            delay(untilResume.coerceIn(0, CHECK_MS))
            // The next update() cancels this job, so the work belongs to the scope.
            scope.launch {
                watchdog.beat()
                watchdog.takeDue().forEach { task -> scope.launch { continueTask(task) } }
                update()
            }
        }
    }

    private suspend fun continueTask(task: WatchedTask) {
        OmniLog.i(TAG, "Continuing the task of conversation ${task.conversationId}, interruption ${task.failures}")
        try {
            resume(task)
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            OmniLog.w(TAG, "The continued task of conversation ${task.conversationId} failed: ${error.message}")
            // Nothing is left to continue, for example a deleted conversation.
            if (!watchdog.isRunning(task.conversationId) && !TaskInterruption.isInterrupted(error, isResume = true)) {
                watchdog.forget(task.conversationId)
            }
        } finally {
            watchdog.resumeEnded(task.conversationId)?.let(::notifyStuck)
            update()
        }
    }

    private fun notifyStuck(task: WatchedTask) {
        OmniLog.e(TAG, "The task of conversation ${task.conversationId} was interrupted ${task.failures} times in a row")
        TaskRuntimeSettings.notifyTaskFinished(
            context,
            title = LocalizedText("任务多次中断", "Task keeps being interrupted").resolve(context),
            message = LocalizedText("将每 30 分钟重试。点击查看。", "Omnibot tries again every 30 minutes. Tap to view.")
                .resolve(context),
            conversationId = task.conversationId,
            conversationMode = task.options["conversationMode"]?.toString(),
        )
    }

    private fun armAlarm() {
        val at = System.currentTimeMillis() + CHECK_MS
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms().canScheduleExactAlarms()
        runCatching {
            // Only an exact alarm permits a foreground service from the background.
            if (exact) alarms().setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm(context))
            else alarms().setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm(context))
        }.onFailure { OmniLog.e(TAG, "Unable to arm the watchdog alarm", it) }
    }

    private fun alarms() = context.getSystemService(AlarmManager::class.java)
}

class TaskWatchdogReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) = TaskWatchdogRuntime.get(context).update()
}
