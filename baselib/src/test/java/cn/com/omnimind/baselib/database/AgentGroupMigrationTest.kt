package cn.com.omnimind.baselib.database

import android.app.Application
import android.database.sqlite.SQLiteDatabase
import androidx.room.Room
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class AgentGroupMigrationTest {
    private val context = RuntimeEnvironment.getApplication()

    private fun open() = Room.databaseBuilder(context, AppDatabase::class.java, NAME)
        .addMigrations(*DatabaseHelper.ALL_MIGRATIONS)
        .build()

    @Test
    fun `migration adds the group tables that Room expects and keeps the conversations`() = runBlocking {
        val conversationId = open().run {
            conversationDao().insert(Conversation(title = "Existing")).also { close() }
        }
        // The new tables are the whole difference to the previous version.
        SQLiteDatabase.openDatabase(context.getDatabasePath(NAME).path, null, SQLiteDatabase.OPEN_READWRITE).use {
            it.execSQL("DROP TABLE agent_group_messages")
            it.execSQL("DROP TABLE agent_group_members")
            it.execSQL("DROP TABLE agent_groups")
            it.version = 20
        }

        // Room compares every table with its entity after a migration and throws on a difference.
        val migrated = open()
        try {
            assertEquals("Existing", migrated.conversationDao().getById(conversationId)?.title)
            val dao = migrated.agentGroupDao()
            val groupId = dao.createGroup(
                AgentGroup(title = "Team", createdAt = 1, updatedAt = 1),
                listOf(
                    AgentGroupMember(
                        groupId = 0, conversationId = conversationId, agentId = "a",
                        displayName = "A", role = "", position = 0,
                    )
                ),
            )
            assertEquals(1, dao.getMembers(groupId).size)
            migrated.conversationDao().deleteById(conversationId)
            assertTrue(dao.getMembers(groupId).isEmpty())
        } finally {
            migrated.close()
        }
    }

    private companion object {
        const val NAME = "agent-group-migration-test"
    }
}
