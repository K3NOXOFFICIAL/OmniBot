package cn.com.omnimind.bot.assistant

import android.content.Intent
import cn.com.omnimind.bot.agent.runtime.AcpAgentProfileStore
import cn.com.omnimind.bot.webchat.AgentRunService
import cn.com.omnimind.bot.webchat.ConversationDomainService
import cn.com.omnimind.bot.webchat.RealtimeEvent
import cn.com.omnimind.bot.webchat.WebAgentRunApproval
import kotlinx.coroutines.Job
import java.util.UUID
import kotlin.math.sqrt

internal enum class AssistantGate { NOT_SELECTED, LOCKED, NEEDS_TAP, NEEDS_MICROPHONE, READY }

/**
 * Order matters: nothing about the user is read or shown before the device is unlocked, and the
 * microphone is neither requested nor used before the user asked for it ([listenRequested]).
 */
internal fun assistantGate(
    selected: Boolean,
    locked: Boolean,
    listenRequested: Boolean,
    microphone: Boolean,
) = when {
    !selected -> AssistantGate.NOT_SELECTED
    locked -> AssistantGate.LOCKED
    !listenRequested -> AssistantGate.NEEDS_TAP
    !microphone -> AssistantGate.NEEDS_MICROPHONE
    else -> AssistantGate.READY
}

/** One-time, in-process proof that the system's assistant session made a launch. */
internal object AssistantLaunch {
    private const val EXTRA_TOKEN = "assistant_launch_token"
    private var pending: String? = null

    fun authorize(intent: Intent): Intent {
        val token = UUID.randomUUID().toString()
        pending = token
        return intent.putExtra(EXTRA_TOKEN, token)
    }

    /** True once per authorized launch; an unknown token leaves the pending one valid. */
    fun consume(intent: Intent?): Boolean {
        val token = intent?.getStringExtra(EXTRA_TOKEN)
        if (token == null || token != pending) return false
        pending = null
        return true
    }
}

/** Owns the user content of the sheet, so that none of it can appear over the lock screen. */
internal class AssistantContent(
    private val isLocked: () -> Boolean,
    private val setText: (String) -> Unit,
    private val speak: (String) -> Unit,
    private val setOpenChatVisible: (Boolean) -> Unit,
    private val setShowWhenLocked: (Boolean) -> Unit,
) {
    private var concealed = false
    private var hasConversation = false
    private var events: Job? = null

    val canShow get() = !concealed && !isLocked()

    fun setAwaitingUnlock(awaiting: Boolean) {
        concealed = awaiting
        if (awaiting) {
            // Remove everything first: the window may appear over the lock screen right after.
            events?.cancel()
            events = null
            setText("")
            setOpenChatVisible(false)
            setShowWhenLocked(true)
        } else {
            setShowWhenLocked(false)
            setOpenChatVisible(hasConversation)
        }
    }

    /** Attaches the event collector of the current turn, replacing that of an earlier one. */
    fun follow(turn: Job) {
        events?.cancel()
        events = turn
        hasConversation = true
        setOpenChatVisible(!concealed)
    }

    fun update(text: String) {
        if (canShow) setText(text)
    }

    /** Shows and speaks the outcome of a turn. */
    fun announce(text: String) {
        if (text.isBlank() || !canShow) return
        setText(text)
        speak(text)
    }
}

/** Agent runs refuse a conversation without an agent identity. */
internal suspend fun createAssistantConversation(conversations: ConversationDomainService, text: String) =
    conversations.createConversation(
        title = text.take(40), mode = "agent", agentId = AcpAgentProfileStore.XIAOWAN_AGENT_ID,
    )

/** A spoken request can be misheard, so its run never acts without the user's approval. */
internal suspend fun startAssistantRun(runs: AgentRunService, conversationId: Long, text: String) =
    runs.startConversationRun(conversationId, mapOf("userMessage" to text), WebAgentRunApproval.ASK)

internal sealed interface AssistantRunUpdate {
    data class Reply(val text: String) : AssistantRunUpdate
    data object ApprovalRequired : AssistantRunUpdate
    data object Completed : AssistantRunUpdate
    data class Failed(val message: String?) : AssistantRunUpdate
}

@Suppress("UNCHECKED_CAST")
internal fun assistantRunUpdate(event: RealtimeEvent): AssistantRunUpdate? = when (event.event) {
    "messages_replaced" -> latestAssistantReply(event.data["messages"] as? List<Map<String, Any?>> ?: emptyList())
        .ifEmpty { null }?.let(AssistantRunUpdate::Reply)
    "chat_task_event" -> when (event.data["kind"]) {
        "approval_required" -> AssistantRunUpdate.ApprovalRequired
        "completed" -> AssistantRunUpdate.Completed
        "error" -> AssistantRunUpdate.Failed(event.data["error"]?.toString())
        else -> null
    }
    else -> null
}

/** Newest assistant text of a snapshot sorted newest first; empty while the turn has none yet. */
internal fun latestAssistantReply(messages: List<Map<String, Any?>>): String {
    for (message in messages) {
        val user = (message["user"] as? Number)?.toInt()
        if (user == 1) return ""
        if ((message["type"] as? Number)?.toInt() != 1) continue
        val text = (message["content"] as? Map<*, *>)?.get("text")?.toString()?.trim().orEmpty()
        if (text.isNotEmpty()) return text
    }
    return ""
}

/** Detects the pause after an utterance in 16 kHz mono PCM16-LE frames. */
internal class SpeechEndpointDetector(
    private val silenceMs: Long = 1_500,
    private val noSpeechMs: Long = 8_000,
    private val threshold: Double = 500.0,
) {
    private var heardSpeech = false
    private var quietMs = 0L

    /** Returns true once the utterance ended or nobody spoke. */
    fun accept(frame: ByteArray): Boolean {
        val samples = frame.size / 2
        if (samples == 0) return false
        var sum = 0.0
        for (i in 0 until samples) {
            val sample = (frame[i * 2].toInt() and 0xff) or (frame[i * 2 + 1].toInt() shl 8)
            sum += sample.toDouble() * sample
        }
        if (sqrt(sum / samples) >= threshold) {
            heardSpeech = true
            quietMs = 0
        } else {
            quietMs += samples / 16
        }
        return quietMs >= if (heardSpeech) silenceMs else noSpeechMs
    }
}
