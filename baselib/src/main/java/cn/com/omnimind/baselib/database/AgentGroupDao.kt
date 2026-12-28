package cn.com.omnimind.baselib.database

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Transaction
import androidx.room.Update

@Dao
interface AgentGroupDao {
    @Insert
    suspend fun insertGroup(group: AgentGroup): Long

    @Insert
    suspend fun insertMembers(members: List<AgentGroupMember>)

    @Insert
    suspend fun insertMessage(message: AgentGroupMessage): Long

    @Update
    suspend fun updateGroup(group: AgentGroup)

    @Update
    suspend fun updateMembers(members: List<AgentGroupMember>)

    @Query("SELECT * FROM agent_groups ORDER BY updatedAt DESC, id DESC")
    suspend fun getGroups(): List<AgentGroup>

    @Query("SELECT * FROM agent_groups WHERE id = :groupId")
    suspend fun getGroup(groupId: Long): AgentGroup?

    @Query("SELECT * FROM agent_group_members WHERE groupId = :groupId ORDER BY position, id")
    suspend fun getMembers(groupId: Long): List<AgentGroupMember>

    @Query("SELECT * FROM agent_group_members WHERE id = :memberId")
    suspend fun getMember(memberId: Long): AgentGroupMember?

    @Query("UPDATE agent_groups SET updatedAt = :at WHERE id = :groupId")
    suspend fun touch(groupId: Long, at: Long)

    @Query("UPDATE agent_groups SET state = :state, updatedAt = :at WHERE id = :groupId")
    suspend fun setState(groupId: Long, state: String, at: Long)

    @Query("DELETE FROM agent_groups WHERE id = :groupId")
    suspend fun deleteGroup(groupId: Long)

    @Query("DELETE FROM agent_group_members WHERE id = :memberId")
    suspend fun deleteMember(memberId: Long)

    @Query(
        """
        SELECT * FROM (
            SELECT * FROM agent_group_messages
            WHERE groupId = :groupId AND (:beforeSeq IS NULL OR seq < :beforeSeq)
            ORDER BY seq DESC LIMIT :limit
        ) ORDER BY seq
        """
    )
    suspend fun getMessages(groupId: Long, beforeSeq: Long?, limit: Int): List<AgentGroupMessage>

    @Query("SELECT COALESCE(MAX(seq), 0) FROM agent_group_messages WHERE groupId = :groupId")
    suspend fun lastSeq(groupId: Long): Long

    // A failed turn does not count: its member may not have received the messages.
    @Query(
        """
        SELECT * FROM agent_group_messages
        WHERE groupId = :groupId AND state = 'done'
          AND (authorMemberId IS NULL OR authorMemberId != :memberId)
          AND seq > (
            SELECT COALESCE(MAX(seq), 0) FROM agent_group_messages
            WHERE groupId = :groupId AND authorMemberId = :memberId AND state IN ('done', 'passed')
          )
        ORDER BY seq
        """
    )
    suspend fun getUnseenMessages(groupId: Long, memberId: Long): List<AgentGroupMessage>

    @Query(
        """
        SELECT COUNT(*) FROM agent_group_messages
        WHERE groupId = :groupId AND authorMemberId IS NOT NULL
          AND seq > (
            SELECT COALESCE(MAX(seq), 0) FROM agent_group_messages
            WHERE groupId = :groupId AND authorMemberId IS NULL
          )
        """
    )
    suspend fun countTurnsSinceUser(groupId: Long): Int

    @Query(
        """
        SELECT authorMemberId FROM agent_group_messages
        WHERE groupId = :groupId AND state = 'pending' ORDER BY seq DESC LIMIT 1
        """
    )
    suspend fun getActiveMemberId(groupId: Long): Long?

    /** Only a pending turn can end, so a late reply cannot change a cancelled one. */
    @Query(
        """
        UPDATE agent_group_messages SET state = :state, text = :text, sourceEntryId = :sourceEntryId
        WHERE id = :messageId AND state = 'pending'
        """
    )
    suspend fun finishMessage(messageId: Long, state: String, text: String, sourceEntryId: String?): Int

    @Query("SELECT id FROM agent_groups WHERE state IN ('running', 'waiting_approval')")
    suspend fun getInterruptedGroupIds(): List<Long>

    @Query("UPDATE agent_group_messages SET state = 'failed' WHERE groupId = :groupId AND state = 'pending'")
    suspend fun failPendingMessages(groupId: Long)

    @Transaction
    suspend fun createGroup(group: AgentGroup, members: List<AgentGroupMember>): Long {
        val groupId = insertGroup(group)
        insertMembers(members.map { it.copy(groupId = groupId) })
        return groupId
    }

    @Transaction
    suspend fun changeGroup(groupId: Long, change: (AgentGroup) -> AgentGroup) {
        getGroup(groupId)?.let { updateGroup(change(it)) }
    }

    @Transaction
    suspend fun changeMembers(groupId: Long, change: (List<AgentGroupMember>) -> List<AgentGroupMember>) {
        updateMembers(change(getMembers(groupId)))
    }

    @Transaction
    suspend fun appendMessage(message: AgentGroupMessage): AgentGroupMessage {
        val next = message.copy(seq = lastSeq(message.groupId) + 1)
        touch(message.groupId, message.createdAt)
        return next.copy(id = insertMessage(next))
    }

    @Transaction
    suspend fun pauseInterruptedGroups(at: Long): List<Long> = getInterruptedGroupIds().onEach {
        failPendingMessages(it)
        setState(it, AgentGroup.STATE_PAUSED, at)
    }
}
