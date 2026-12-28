package cn.com.omnimind.bot.agent.group

import android.content.Context
import cn.com.omnimind.baselib.database.AgentGroup
import cn.com.omnimind.baselib.database.AgentGroupMember
import cn.com.omnimind.baselib.database.AgentGroupMessage
import cn.com.omnimind.baselib.util.OmniLog
import cn.com.omnimind.bot.agent.PersonalDataFlag
import cn.com.omnimind.bot.agent.runtime.AcpAgentProfileStore
import cn.com.omnimind.bot.task.watchdog.AUTO_RESUME_ARG
import cn.com.omnimind.bot.webchat.AgentRunService
import cn.com.omnimind.bot.webchat.ConversationDomainService
import cn.com.omnimind.bot.webchat.RealtimeHub
import cn.com.omnimind.bot.webchat.WebAgentRunApproval
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** Lets the members of a group speak one after the other. */
internal class AgentGroupRouter(
    val repository: AgentGroupRepository,
    private val scope: CoroutineScope,
    private val memberRun: AgentGroupMemberRun,
    private val hasPersonalData: suspend (AgentGroupMember) -> Boolean,
    private val markPersonalData: (AgentGroupMember) -> Unit,
) {
    private val changedGroups = MutableSharedFlow<Long>(extraBufferCapacity = 64)
    private val rounds = ConcurrentHashMap<Long, Job>()
    private val locks = ConcurrentHashMap<Long, Mutex>()

    /** What the user allowed since the last user message. A new process asks again. */
    private val consents = ConcurrentHashMap<Long, Set<HandOver>>()

    // Once per process, and before any round of this process can start.
    private val ready = scope.async { repository.pauseInterruptedGroups() }

    /** Text with personal data goes from one Agent to another. A former member's Agent is null. */
    private data class HandOver(val fromAgentId: String?, val toAgentId: String)

    /** Nobody would answer, so the message is refused instead of ignored. */
    class NobodyAnswersException :
        IllegalArgumentException("Every member that this message asks is muted. Unmute one or mention another member.")

    /** The id of a group after each committed change. */
    val changes: SharedFlow<Long> = changedGroups.asSharedFlow()

    suspend fun awaitReady() {
        ready.await()
    }

    suspend fun changed(groupId: Long) = changedGroups.emit(groupId)

    /** A new message interrupts the turn that still runs. */
    suspend fun sendMessage(groupId: Long, text: String): AgentGroupMessage = locked(groupId) {
        val group = repository.requireGroup(groupId)
        require(text.isNotBlank()) { "The message is empty." }
        if (AgentGroupTurns.asked(group, repository.members(groupId), text).all(AgentGroupMember::muted)) {
            throw NobodyAnswersException()
        }
        interrupt(groupId)
        consents.remove(groupId)
        repository.addUserMessage(groupId, text).also { startRound(groupId) }
    }

    suspend fun stop(groupId: Long) = locked(groupId) {
        if (interrupt(groupId)) setState(groupId, AgentGroup.STATE_PAUSED)
    }

    /**
     * Continues the round of the last user message, within its turn limit. When the group waits for
     * consent, this gives it for the pending hand-over, until the next user message.
     */
    suspend fun resume(groupId: Long) = locked(groupId) {
        val group = repository.requireGroup(groupId)
        when (group.state) {
            AgentGroup.STATE_PAUSED -> Unit
            AgentGroup.STATE_WAITING_CONSENT -> repository.nextSpeaker(group)?.let { speaker ->
                val allowed = handOvers(speaker, repository.members(groupId), receivedBy(speaker))
                consents.merge(groupId, allowed) { old, new -> old + new }
            }
            else -> error("This group is not paused.")
        }
        startRound(groupId)
    }

    suspend fun removeMember(memberId: Long): Map<String, Any?> {
        val groupId = repository.requireMember(memberId).groupId
        return locked(groupId) {
            if (interrupt(groupId)) setState(groupId, AgentGroup.STATE_PAUSED)
            repository.removeMember(memberId).also { changed(groupId) }
        }
    }

    suspend fun deleteGroup(groupId: Long) = locked(groupId) {
        interrupt(groupId)
        consents.remove(groupId)
        repository.deleteGroup(groupId)
        changed(groupId)
    }

    private suspend fun <T> locked(groupId: Long, block: suspend () -> T): T {
        awaitReady()
        return locks.getOrPut(groupId) { Mutex() }.withLock { block() }
    }

    /** True when a round was still running. Its Agent has stopped when this returns. */
    private suspend fun interrupt(groupId: Long): Boolean {
        val round = rounds.remove(groupId) ?: return false
        val running = round.isActive
        round.cancelAndJoin()
        return running
    }

    private suspend fun startRound(groupId: Long) {
        setState(groupId, AgentGroup.STATE_RUNNING)
        rounds[groupId] = scope.launch {
            val end = try {
                runRound(groupId)
            } catch (stopped: CancellationException) {
                throw stopped
            } catch (error: Exception) {
                OmniLog.e(TAG, "A group round failed: ${error.message}")
                AgentGroup.STATE_PAUSED
            }
            setState(groupId, end)
        }
    }

    /** Returns the state that the group ends in. */
    private suspend fun runRound(groupId: Long): String {
        var tokens = 0L
        while (true) {
            val group = repository.requireGroup(groupId)
            val members = repository.members(groupId)
            val speaker = repository.nextSpeaker(group) ?: return AgentGroup.STATE_IDLE
            if (group.tokenBudget?.let { tokens >= it } == true) return AgentGroup.STATE_IDLE
            val unseen = repository.unseenMessages(speaker)
            if (unseen.isEmpty()) return AgentGroup.STATE_IDLE
            val handOvers = handOvers(speaker, members, AgentGroupTurns.recent(unseen))
            // Text that stays with the same Agent needs no consent.
            if (!consents[groupId].orEmpty().containsAll(handOvers.filter { it.fromAgentId != it.toAgentId })) {
                return AgentGroup.STATE_WAITING_CONSENT
            }
            // Set before the run: the text of the others may hold what they read.
            if (handOvers.isNotEmpty()) markPersonalData(speaker)
            val outcome = takeTurn(speaker, AgentGroupTurns.prompt(speaker, members, unseen))
            if (outcome.error != null) return AgentGroup.STATE_PAUSED
            tokens += outcome.tokens
            setState(groupId, AgentGroup.STATE_RUNNING)
        }
    }

    private suspend fun receivedBy(speaker: AgentGroupMember): List<AgentGroupMessage> =
        AgentGroupTurns.recent(repository.unseenMessages(speaker))

    /** From each author in [received] that has read personal data. */
    private suspend fun handOvers(
        speaker: AgentGroupMember,
        members: List<AgentGroupMember>,
        received: List<AgentGroupMessage>,
    ): Set<HandOver> = received.mapNotNull(AgentGroupMessage::authorMemberId).distinct().mapNotNull { authorId ->
        val author = members.find { it.id == authorId }
        // Nobody can tell any more what a removed member had read.
        if (author == null || hasPersonalData(author)) HandOver(author?.agentId, speaker.agentId) else null
    }.toSet()

    private suspend fun takeTurn(speaker: AgentGroupMember, prompt: String): AgentGroupMemberRun.Outcome {
        val groupId = speaker.groupId
        var turn: AgentGroupMessage? = null
        try {
            withContext(NonCancellable) { turn = repository.beginTurn(speaker) }
            changed(groupId)
            val outcome = memberRun.run(speaker, prompt) {
                setState(groupId, AgentGroup.STATE_WAITING_APPROVAL)
            }
            val passed = outcome.text.isBlank() || outcome.text.trim() == AgentGroupTurns.PASS
            when {
                outcome.error != null -> finish(turn, AgentGroupMessage.STATE_FAILED, outcome.error)
                passed -> finish(turn, AgentGroupMessage.STATE_PASSED, "")
                else -> finish(turn, AgentGroupMessage.STATE_DONE, outcome.text)
            }
            return outcome
        } catch (stopped: CancellationException) {
            withContext(NonCancellable) { finish(turn, AgentGroupMessage.STATE_FAILED, "Stopped.") }
            throw stopped
        }
    }

    private suspend fun finish(turn: AgentGroupMessage?, state: String, text: String) {
        if (turn != null && repository.finishTurn(turn, state, text)) changed(turn.groupId)
    }

    private suspend fun setState(groupId: Long, state: String) {
        repository.setState(groupId, state)
        changed(groupId)
    }

    companion object {
        private const val TAG = "AgentGroupRouter"

        @Volatile
        private var instance: AgentGroupRouter? = null

        fun getInstance(context: Context): AgentGroupRouter = instance ?: synchronized(this) {
            instance ?: create(context.applicationContext).also { instance = it }
        }

        private fun create(context: Context): AgentGroupRouter {
            val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
            val conversations = ConversationDomainService(context)
            val runs = AgentRunService.getInstance(context)
            suspend fun messages(member: AgentGroupMember) =
                conversations.listConversationMessages(member.conversationId, AgentGroupRepository.MEMBER_MODE)
            return AgentGroupRouter(
                repository = AgentGroupRepository(context),
                scope = scope,
                memberRun = AgentGroupMemberRun(
                    events = RealtimeHub.stream(),
                    scope = scope,
                    start = { member, taskId, prompt, startedAt ->
                        runs.startConversationRun(
                            member.conversationId,
                            mapOf(
                                "taskId" to taskId,
                                "userMessage" to prompt,
                                "userMessageCreatedAt" to startedAt,
                                // The round goes on without a failed member.
                                AUTO_RESUME_ARG to false,
                            ),
                            WebAgentRunApproval.ASK,
                        )
                    },
                    cancel = { runs.cancelTask(it) },
                    readReply = { member, startedAt ->
                        AgentGroupMemberRun.replyText(messages(member), startedAt)
                    },
                ),
                hasPersonalData = { member ->
                    val flag = PersonalDataFlag(context, member.conversationId)
                    // The tools of other Agents do not pass AgentToolRouter, so nothing sets their flag.
                    if (!flag.get() && member.agentId != AcpAgentProfileStore.XIAOWAN_AGENT_ID &&
                        AgentGroupMemberRun.usedTool(messages(member))
                    ) {
                        flag.set()
                    }
                    flag.get()
                },
                markPersonalData = { PersonalDataFlag(context, it.conversationId).set() },
            )
        }
    }
}
