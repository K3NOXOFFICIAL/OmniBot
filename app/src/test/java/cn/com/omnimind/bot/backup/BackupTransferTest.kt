package cn.com.omnimind.bot.backup

import cn.com.omnimind.bot.mcp.RemoteMcpServerConfig
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class BackupTransferTest {
    @get:Rule
    val folder = TemporaryFolder()

    private var stored = BackupState(soul = "mine", variables = mapOf("TOKEN" to "s3cret-value"))
    private var writeError: Exception? = null
    private val password get() = "long password".toCharArray()

    private val transfer by lazy {
        BackupTransfer(folder.root.resolve("export"), { stored }) { next ->
            writeError?.let { throw it }
            stored = next
            emptyList()
        }
    }

    private fun export(secrets: Boolean, vararg categories: BackupCategory) =
        transfer.export(categories.toSet(), secrets, if (secrets) password else null, "backup")

    @Test
    fun `export without secrets is readable without a password and holds no secret`() {
        val file = export(false, BackupCategory.VARIABLES, BackupCategory.SETTINGS)
        assertFalse(BackupArchive.isEncrypted(file.readBytes()))
        assertFalse("s3cret-value" in file.readText())
    }

    @Test
    fun `export with secrets needs a password`() {
        assertThrows(IllegalArgumentException::class.java) {
            transfer.export(setOf(BackupCategory.VARIABLES), true, null, "backup")
        }
        assertTrue(BackupArchive.isEncrypted(export(true, BackupCategory.VARIABLES).readBytes()))
    }

    @Test
    fun `a new export removes a file that was left behind`() {
        val left = folder.root.resolve("export/old").apply { parentFile!!.mkdirs(); writeText("old") }
        export(false, BackupCategory.SETTINGS)
        assertFalse(left.exists())
    }

    @Test
    fun `preview changes nothing and import merges into the state of that moment`() = runBlocking {
        val file = export(true, BackupCategory.SETTINGS, BackupCategory.VARIABLES).readBytes()
        stored = BackupState(soul = "other")
        val before = stored
        val preview = transfer.preview(file, password)
        assertEquals(before, stored)
        assertTrue((preview["overwrites"] as List<*>).isNotEmpty())
        assertFalse("s3cret-value" in preview.toString())
        assertEquals(false, preview["mcpChanges"])

        stored = stored.copy(variables = mapOf("LATER" to "kept"))
        transfer.import(file, password)
        assertEquals("mine", stored.soul)
        assertEquals(mapOf("LATER" to "kept", "TOKEN" to "s3cret-value"), stored.variables)
    }

    @Test
    fun `preview reports changed MCP servers`() {
        stored = BackupState(mcpServers = listOf(RemoteMcpServerConfig(id = "a", name = "A", endpointUrl = "https://a.example/mcp")))
        val file = export(false, BackupCategory.MCP).readBytes()
        assertEquals(false, transfer.preview(file, null)["mcpChanges"])
        stored = BackupState()
        assertEquals(true, transfer.preview(file, null)["mcpChanges"])
    }

    @Test
    fun `a failed import tells whether the old state came back`() {
        val file = export(false, BackupCategory.SETTINGS).readBytes()
        fun restored(error: Exception): Boolean {
            writeError = error
            return assertThrows(BackupTransfer.WriteFailure::class.java) {
                runBlocking { transfer.import(file, null) }
            }.restored
        }
        assertTrue(restored(IllegalStateException("s3cret-value")))
        assertFalse(restored(IllegalStateException().apply { addSuppressed(IllegalStateException()) }))
    }
}
