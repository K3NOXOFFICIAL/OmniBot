package cn.com.omnimind.bot.agent.group

import android.content.Context
import cn.com.omnimind.baselib.database.AgentGroup
import cn.com.omnimind.baselib.database.AgentGroupDao
import cn.com.omnimind.baselib.database.AgentGroupMember
import cn.com.omnimind.baselib.database.AgentGroupMessage
import cn.com.omnimind.baselib.database.DatabaseHelper
import cn.com.omnimind.bot.agent.runtime.AcpAgentProfileStore
import cn.com.omnimind.bot.agent.runtime.REQUIRE_APPROVAL_ARG
import cn.com.omnimind.bot.agent.runtime.requireEnforceableApproval
import cn.com.omnimind.bot.webchat.ConversationDomainService

/** The groups, their members and the message ledger. It starts no Agent. */
internal class AgentGroupRepository(
    private val dao: AgentGroupDao,
    /** Throws with the reason when the Agent cannot be made to ask for approval. */
    private val requireEligible: (agentId: String) -> Unit,
    private val createConversation: suspend (title: String, agentId: String) -> Long,
    private val archiveConversation: suspend (conversationId: Long) -> Unit,
    private val now: () -> Long = System::currentTimeMillis,
) {
    constructor(context: Context) : this(context, ConversationDomainService(context))

    private constructor(context: Context, conversations: ConversationDomainService) : this(
        dao = DatabaseHelper.agentGroupDao(),
        requireEligible = { agentId ->
            requireEnforceableApproval(
                agentId,
                mapOf(REQUIRE_APPROVAL_ARG to true),
                AcpAgentProfileStore(context)::requireProfile,
            )
        },
        createConversation = { title, agentId ->
            val created = conversations.createConversation(title = title, mode = MEMBER_MODE, agentId = agentId)
            (created["id"] as Number).toLong()
        },
        archiveConversation = { conversations.setConversationArchived(it, true) },
    )

    data class NewMember(val agentId: String, val displayName: String, val role: String)

    suspend fun listGroups(): List<Map<String, Any?>> = dao.getGroups().map { toPayload(it) }

    suspend fun getGroup(groupId: Long): Map<String, Any?> = toPayload(requireGroup(groupId))

    suspend fun createGroup(
        title: String,
        turnPolicy: String,
        maxTurns: Int,
        tokenBudget: Long?,
        members: List<NewMember>,
    ): Map<String, Any?> {
        val at = now()
        val group = validated(
            AgentGroup(
                title = title,
                turnPolicy = turnPolicy,
                maxTurns = maxTurns,
                tokenBudget = tokenBudget,
                createdAt = at,
                updatedAt = at,
            )
        )
        require(members.size in MIN_MEMBERS..MAX_MEMBERS) { MEMBER_COUNT }
        // Check every member before the first conversation exists.
        val accepted = members.fold(emptyList<NewMember>()) { others, member ->
            others + accept(member, others.map(NewMember::displayName))
        }
        val rows = accepted.mapIndexed { index, member -> newRow(0, group.title, member, index) }
        return getGroup(dao.createGroup(group, rows))
    }

    suspend fun updateGroup(groupId: Long, change: (AgentGroup) -> AgentGroup): Map<String, Any?> {
        requireGroup(groupId)
        // The state belongs to the turns, not to the settings.
        dao.changeGroup(groupId) { validated(change(it)).copy(id = it.id, state = it.state, updatedAt = now()) }
        return getGroup(groupId)
    }

    suspend fun addMember(groupId: Long, member: NewMember): Map<String, Any?> {
        val group = requireGroup(groupId)
        val members = dao.getMembers(groupId)
        require(members.size < MAX_MEMBERS) { MEMBER_COUNT }
        val accepted = accept(member, members.map(AgentGroupMember::displayName))
        val position = (members.maxOfOrNull(AgentGroupMember::position) ?: -1) + 1
        dao.insertMembers(listOf(newRow(groupId, group.title, accepted, position)))
        dao.touch(groupId, now())
        return getGroup(groupId)
    }

    suspend fun updateMember(
        memberId: Long,
        displayName: String? = null,
        role: String? = null,
        muted: Boolean? = null,
        position: Int? = null,
    ): Map<String, Any?> {
        val groupId = requireMember(memberId).groupId
        dao.changeMembers(groupId) { members ->
            val (own, others) = members.partition { it.id == memberId }
            val member = own.single()
            val updated = member.copy(
                displayName = displayName?.let { validName(it, others.map(AgentGroupMember::displayName)) }
                    ?: member.displayName,
                role = role?.let(::validRole) ?: member.role,
                muted = muted ?: member.muted,
            )
            val index = position?.coerceIn(0, others.size) ?: members.indexOf(member)
            (others.take(index) + updated + others.drop(index))
                .mapIndexed { order, item -> item.copy(position = order) }
        }
        dao.touch(groupId, now())
        return getGroup(groupId)
    }

    suspend fun removeMember(memberId: Long): Map<String, Any?> {
        val member = requireMember(memberId)
        require(dao.getMembers(member.groupId).size > MIN_MEMBERS) { MEMBER_COUNT }
        dao.deleteMember(memberId)
        dao.touch(member.groupId, now())
        archiveConversation(member.conversationId)
        return getGroup(member.groupId)
    }

    /** The member conversations stay, archived. */
    suspend fun deleteGroup(groupId: Long) {
        val members = dao.getMembers(groupId)
        dao.deleteGroup(groupId)
        members.forEach { archiveConversation(it.conversationId) }
    }

    /** Newest last. */
    suspend fun listMessages(groupId: Long, beforeSeq: Long?, limit: Int): List<Map<String, Any?>> =
        dao.getMessages(groupId, beforeSeq, limit.coerceIn(1, MAX_PAGE)).map(::toPayload)

    suspend fun addUserMessage(groupId: Long, text: String): AgentGroupMessage {
        requireGroup(groupId)
        require(text.isNotBlank()) { "The message is empty." }
        return append(groupId, null, text, AgentGroupMessage.STATE_DONE)
    }

    /** What the member has not received yet. Read this before [beginTurn]. */
    suspend fun unseenMessages(member: AgentGroupMember): List<AgentGroupMessage> =
        dao.getUnseenMessages(member.groupId, member.id)

    suspend fun beginTurn(member: AgentGroupMember): AgentGroupMessage =
        append(member.groupId, member.id, "", AgentGroupMessage.STATE_PENDING)

    /** False when the turn had already ended, for example because the user stopped it. */
    suspend fun finishTurn(
        turn: AgentGroupMessage,
        state: String,
        text: String,
        sourceEntryId: String? = null,
    ): Boolean {
        val changed = dao.finishMessage(turn.id, state, text, sourceEntryId) == 1
        if (changed) dao.touch(turn.groupId, now())
        return changed
    }

    /** The last user message and the turns after it. [TURN_LIMITS] bounds them. */
    suspend fun currentRound(groupId: Long): List<AgentGroupMessage> {
        val latest = dao.getMessages(groupId, null, TURN_LIMITS.last + 1)
        return latest.drop(latest.indexOfLast { it.authorMemberId == null }.coerceAtLeast(0))
    }

    /** Null when the round is over. */
    suspend fun nextSpeaker(group: AgentGroup): AgentGroupMember? =
        AgentGroupTurns.nextSpeaker(group, members(group.id), currentRound(group.id))

    /** Why the Agent cannot join a group, or null when it can. */
    fun ineligibleReason(agentId: String): String? =
        runCatching { requireEligible(agentId) }.exceptionOrNull()?.let { it.message ?: it.javaClass.simpleName }

    suspend fun setState(groupId: Long, state: String) = dao.setState(groupId, state, now())

    /** For the process start: no turn survives it, and only the user resumes a group. */
    suspend fun pauseInterruptedGroups(): List<Long> = dao.pauseInterruptedGroups(now())

    suspend fun requireGroup(groupId: Long): AgentGroup =
        requireNotNull(dao.getGroup(groupId)) { "This group does not exist." }

    suspend fun members(groupId: Long): List<AgentGroupMember> = dao.getMembers(groupId)

    suspend fun turnsUsed(groupId: Long): Int = dao.countTurnsSinceUser(groupId)

    fun toPayload(message: AgentGroupMessage): Map<String, Any?> = mapOf(
        "id" to message.id,
        "groupId" to message.groupId,
        "seq" to message.seq,
        "authorMemberId" to message.authorMemberId,
        "text" to message.text,
        "state" to message.state,
        "createdAt" to message.createdAt,
    )

    private suspend fun toPayload(group: AgentGroup): Map<String, Any?> = mapOf(
        "id" to group.id,
        "title" to group.title,
        "turnPolicy" to group.turnPolicy,
        "maxTurns" to group.maxTurns,
        "tokenBudget" to group.tokenBudget,
        "state" to group.state,
        // While the group waits for consent, this is the member that would receive the text.
        "activeMemberId" to if (group.state == AgentGroup.STATE_WAITING_CONSENT) {
            nextSpeaker(group)?.id
        } else {
            dao.getActiveMemberId(group.id)
        },
        "turnsUsed" to dao.countTurnsSinceUser(group.id),
        "updatedAt" to group.updatedAt,
        "members" to dao.getMembers(group.id).map {
            mapOf(
                "id" to it.id,
                "conversationId" to it.conversationId,
                "agentId" to it.agentId,
                "displayName" to it.displayName,
                "role" to it.role,
                "position" to it.position,
                "muted" to it.muted,
            )
        },
    )

    suspend fun requireMember(memberId: Long): AgentGroupMember =
        requireNotNull(dao.getMember(memberId)) { "This group member does not exist." }

    private suspend fun append(groupId: Long, authorMemberId: Long?, text: String, state: String) =
        dao.appendMessage(
            AgentGroupMessage(
                groupId = groupId,
                authorMemberId = authorMemberId,
                text = text,
                state = state,
                createdAt = now(),
            )
        )

    private suspend fun newRow(groupId: Long, groupTitle: String, member: NewMember, position: Int) =
        AgentGroupMember(
            groupId = groupId,
            conversationId = createConversation("$groupTitle: ${member.displayName}", member.agentId),
            agentId = member.agentId,
            displayName = member.displayName,
            role = member.role,
            position = position,
        )

    private fun accept(member: NewMember, takenNames: List<String>): NewMember {
        requireEligible(member.agentId)
        return member.copy(
            displayName = validName(member.displayName, takenNames),
            role = validRole(member.role),
        )
    }

    private fun validated(group: AgentGroup): AgentGroup {
        val title = group.title.trim()
        require(title.length in 1..MAX_TITLE) { "The group needs a title of 1 to $MAX_TITLE characters." }
        require(group.turnPolicy in POLICIES) { "Unknown turn policy: ${group.turnPolicy}" }
        require(group.maxTurns in TURN_LIMITS) {
            "The turn limit must be between ${TURN_LIMITS.first} and ${TURN_LIMITS.last}."
        }
        require(group.tokenBudget?.let { it > 0 } ?: true) { "The token budget must be above 0." }
        return group.copy(title = title)
    }

    /** The name is part of the label on every message, so it must not be able to look like one. */
    private fun validName(name: String, taken: List<String>): String {
        val trimmed = name.trim()
        require(NAME.matches(trimmed)) {
            "A member name has 1 to 40 letters, digits, spaces, dots, hyphens or underscores."
        }
        require(trimmed.lowercase() !in RESERVED_NAMES) { "The name \"$trimmed\" is reserved." }
        require(taken.none { it.equals(trimmed, ignoreCase = true) }) {
            "The name \"$trimmed\" is already used in this group."
        }
        return trimmed
    }

    private fun validRole(role: String): String = role.trim().also {
        require(it.length <= MAX_ROLE) { "A member role has at most $MAX_ROLE characters." }
    }

    companion object {
        const val MEMBER_MODE = "agent"
        private const val MIN_MEMBERS = 2
        private const val MAX_MEMBERS = 6
        private const val MEMBER_COUNT = "A group has $MIN_MEMBERS to $MAX_MEMBERS members."
        private const val MAX_TITLE = 100
        private const val MAX_ROLE = 2_000
        private const val MAX_PAGE = 200
        private val TURN_LIMITS = 1..30
        private val POLICIES = setOf(AgentGroup.POLICY_MENTION, AgentGroup.POLICY_ROUND_ROBIN)
        private val NAME = Regex("""[\p{L}\p{M}\p{N} ._-]{1,40}""")
        private val RESERVED_NAMES = setOf("user", "the user")
    }
}
