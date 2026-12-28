package cn.com.omnimind.baselib.database

import androidx.room.Entity
import androidx.room.ForeignKey
import androidx.room.Index
import androidx.room.PrimaryKey

/** A chat of several Agents and the user. Each member has its own normal conversation. */
@Entity(tableName = "agent_groups")
data class AgentGroup(
    @PrimaryKey(autoGenerate = true)
    val id: Long = 0,
    val title: String,
    val turnPolicy: String = POLICY_MENTION,
    /** Member turns that one user message may start. */
    val maxTurns: Int = 6,
    val tokenBudget: Long? = null,
    val state: String = STATE_IDLE,
    val createdAt: Long,
    val updatedAt: Long,
) {
    companion object {
        const val POLICY_MENTION = "mention"
        const val POLICY_ROUND_ROBIN = "round_robin"

        const val STATE_IDLE = "idle"
        const val STATE_RUNNING = "running"
        const val STATE_WAITING_APPROVAL = "waiting_approval"
        const val STATE_PAUSED = "paused"

        /** Paused until the user lets the next speaker's Agent receive text with personal data. */
        const val STATE_WAITING_CONSENT = "waiting_consent"
    }
}

/** Deleting the group or the member's conversation deletes this row. */
@Entity(
    tableName = "agent_group_members",
    foreignKeys = [
        ForeignKey(
            entity = AgentGroup::class,
            parentColumns = ["id"],
            childColumns = ["groupId"],
            onDelete = ForeignKey.CASCADE,
        ),
        ForeignKey(
            entity = Conversation::class,
            parentColumns = ["id"],
            childColumns = ["conversationId"],
            onDelete = ForeignKey.CASCADE,
        ),
    ],
    indices = [
        Index(value = ["groupId"]),
        Index(value = ["conversationId"], unique = true),
    ],
)
data class AgentGroupMember(
    @PrimaryKey(autoGenerate = true)
    val id: Long = 0,
    val groupId: Long,
    val conversationId: Long,
    val agentId: String,
    val displayName: String,
    val role: String,
    val position: Int,
    val muted: Boolean = false,
)

/**
 * One ledger entry. A member's entry is written as pending when its turn starts, so its seq
 * marks what the member had received.
 */
@Entity(
    tableName = "agent_group_messages",
    foreignKeys = [
        ForeignKey(
            entity = AgentGroup::class,
            parentColumns = ["id"],
            childColumns = ["groupId"],
            onDelete = ForeignKey.CASCADE,
        ),
    ],
    indices = [Index(value = ["groupId", "seq"], unique = true)],
)
data class AgentGroupMessage(
    @PrimaryKey(autoGenerate = true)
    val id: Long = 0,
    val groupId: Long,
    val seq: Long = 0,
    /** Null means the user. Not a foreign key: the ledger outlives a removed member. */
    val authorMemberId: Long?,
    val text: String,
    val sourceEntryId: String? = null,
    val state: String,
    val createdAt: Long,
) {
    companion object {
        const val STATE_PENDING = "pending"
        const val STATE_DONE = "done"
        const val STATE_FAILED = "failed"
        const val STATE_PASSED = "passed"
    }
}
