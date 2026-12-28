package cn.com.omnimind.bot.agent.group

import cn.com.omnimind.baselib.database.AgentGroupMember
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.webchat.RealtimeEvent
import java.time.Instant
import java.util.UUID
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Job
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.filter
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

/** One prompt to a member's conversation, from the start to the official end of the turn. */
internal class AgentGroupMemberRun(
    private val events: Flow<RealtimeEvent>,
    private val scope: CoroutineScope,
    private val start: suspend (member: AgentGroupMember, taskId: String, prompt: String, startedAt: Long) -> Unit,
    private val cancel: suspend (taskId: String) -> Unit,
    private val readReply: suspend (member: AgentGroupMember, startedAt: Long) -> String,
) {
    /** [error] is null when the turn succeeded. */
    data class Outcome(val text: String, val tokens: Long, val error: String? = null)

    /** Cancelling the caller cancels the Agent's turn and waits for its end. */
    suspend fun run(member: AgentGroupMember, prompt: String, onApproval: suspend () -> Unit): Outcome {
        val taskId = UUID.randomUUID().toString()
        val startedAt = System.currentTimeMillis()
        val ended = CompletableDeferred<String?>()
        var reportedTokens: Long? = null
        val stopping = AtomicBoolean()
        // The hub has no replay, so subscribe before the run can finish.
        val watcher = scope.launch(start = CoroutineStart.UNDISPATCHED) {
            val end = events
                .filter { it.event == "chat_task_event" && it.data["taskId"] == taskId }
                .onEach { if (it.data["kind"] == "approval_required" && !stopping.get()) onApproval() }
                .first { it.data["kind"] == "completed" || it.data["kind"] == "error" }
            reportedTokens = (end.data["tokens"] as? Number)?.toLong()
            // A completed event with an error is a failure too.
            ended.complete(end.data["error"]?.toString() ?: FAILED.takeIf { end.data["kind"] == "error" })
        }
        // Not a child of the caller: a stop goes through the Agent's own cancel path.
        val starting = scope.launch {
            try {
                start(member, taskId, prompt, startedAt)
            } catch (error: Exception) {
                ended.complete(error.message ?: FAILED)
            }
        }
        try {
            val error = ended.await()
            val text = if (error == null) readReply(member, startedAt) else ""
            // Without a report an estimate counts, so that the token budget still ends the round.
            val tokens = reportedTokens?.takeIf { it > 0 }
                ?: ((prompt.length + text.length) / CHARS_PER_TOKEN).coerceAtLeast(1).toLong()
            return Outcome(text, tokens, error)
        } catch (stopped: CancellationException) {
            stopping.set(true)
            // Not a child of the caller either: a slow cold start may outlast the wait below.
            val cancelling = scope.launch {
                try {
                    cancelRun(taskId, starting, ended)
                } finally {
                    watcher.cancel()
                }
            }
            withContext(NonCancellable) { withTimeoutOrNull(STOP_WAIT_MS) { cancelling.join() } }
            throw stopped
        } finally {
            if (!stopping.get()) withContext(NonCancellable) { watcher.cancelAndJoin() }
        }
    }

    /** Repeats the cancel, because the run is not registered before its start gets that far. */
    private suspend fun cancelRun(taskId: String, starting: Job, ended: CompletableDeferred<String?>) {
        var attemptsAfterStart = 0
        while (!ended.isCompleted && attemptsAfterStart < CANCEL_ATTEMPTS) {
            if (starting.isCompleted) attemptsAfterStart++
            try {
                cancel(taskId)
            } catch (error: Exception) {
                OmniLog.w(TAG, "Cancel of a group turn failed: ${error.message}")
            }
            withTimeoutOrNull(CANCEL_WAIT_MS) { ended.await() }
        }
        if (!ended.isCompleted) OmniLog.w(TAG, "A cancelled group turn did not report its end")
    }

    companion object {
        private const val TAG = "AgentGroupMemberRun"
        private const val FAILED = "The Agent's turn failed."
        private const val CHARS_PER_TOKEN = 4
        private const val CANCEL_ATTEMPTS = 10
        private const val CANCEL_WAIT_MS = 1_000L

        /** The longest that a stop keeps the user waiting. */
        private const val STOP_WAIT_MS = 10_000L

        /** What the Agent wrote since [sinceMillis], from the committed messages. */
        fun replyText(messages: List<Map<String, Any?>>, sinceMillis: Long): String =
            messages.mapNotNull { message ->
                if ((message["user"] as? Number)?.toInt() != 2) return@mapNotNull null
                if ((message["type"] as? Number)?.toInt() != 1) return@mapNotNull null
                val at = runCatching { Instant.parse(message["createAt"].toString()).toEpochMilli() }
                    .getOrNull() ?: return@mapNotNull null
                val text = (message["content"] as? Map<*, *>)?.get("text")?.toString()?.trim()
                if (at < sinceMillis || text.isNullOrEmpty()) null else at to text
            }.sortedBy { it.first }.joinToString("\n\n") { it.second }

        /** Any card except the Agent's thinking. An unknown card counts as a tool. */
        fun usedTool(messages: List<Map<String, Any?>>): Boolean = messages.any { message ->
            val card = (message["content"] as? Map<*, *>)?.get("cardData") as? Map<*, *>
            (message["type"] as? Number)?.toInt() == 2 && card?.get("type") != "deep_thinking"
        }
    }
}
