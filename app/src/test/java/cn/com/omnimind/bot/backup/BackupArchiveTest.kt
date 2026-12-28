package cn.com.omnimind.bot.backup

import cn.com.omnimind.bot.backup.BackupException.Reason
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class BackupArchiveTest {
    private val plain = Json.parseToJsonElement(
        """{"settings":{"language_option":"zh"},"providers":[{"id":"p1","name":"Größe 模型"}]}""",
    ).jsonObject
    private val withSecrets = Json.parseToJsonElement(
        """{"providers":[{"id":"p1"}],"secrets":{"providers":{"p1":"sample-credential"}}}""",
    ).jsonObject
    private val password = "correct horse".toCharArray()

    @Test
    fun plainRoundTrip() {
        val file = BackupArchive.encode(plain, null)
        assertFalse(BackupArchive.isEncrypted(file))
        assertEquals(plain, BackupArchive.decode(file, null))
    }

    @Test
    fun encryptedRoundTripHidesContentAndUsesFreshSaltAndNonce() {
        val first = BackupArchive.encode(withSecrets, password)
        val second = BackupArchive.encode(withSecrets, password)
        assertTrue(BackupArchive.isEncrypted(first))
        assertEquals(withSecrets, BackupArchive.decode(first, password))
        assertFalse(first.decodeToString().contains("sample-credential"))
        assertFalse(first.decodeToString().contains("providers"))
        listOf("salt", "nonce").forEach { assertFalse(field(first, it) == field(second, it)) }
    }

    @Test
    fun secretsAreNeverWrittenOrAcceptedInPlain() {
        assertThrows(IllegalArgumentException::class.java) {
            BackupArchive.encode(withSecrets, null)
        }
        // The checksum covers the payload, so only the section rule can reject this file.
        val payload = withSecrets.toString().toByteArray()
        val digest = java.security.MessageDigest.getInstance("SHA-256").digest(payload)
            .joinToString("") { "%02x".format(it) }
        val crafted = "OMNIBOT-BACKUP 1\n{\"sha256\":\"$digest\"}\n".toByteArray() + payload
        assertFails(Reason.CORRUPT) { BackupArchive.decode(crafted, null) }
    }

    @Test
    fun wrongMissingAndShortPasswordsAreRejected() {
        val file = BackupArchive.encode(withSecrets, password)
        assertFails(Reason.WRONG_PASSWORD_OR_TAMPERED) {
            BackupArchive.decode(file, "incorrect horse".toCharArray())
        }
        assertFails(Reason.PASSWORD_REQUIRED) { BackupArchive.decode(file, null) }
        assertFails(Reason.PASSWORD_TOO_SHORT) {
            BackupArchive.encode(withSecrets, "short".toCharArray())
        }
    }

    @Test
    fun changedPayloadHeaderOrLengthIsRejected() {
        val file = BackupArchive.encode(withSecrets, password)
        val flipped = file.copyOf().also { it[it.lastIndex] = (it.last().toInt() xor 1).toByte() }
        // Same parsed values, different header bytes: only the authentication can notice.
        val headerEdited = file.toString(Charsets.ISO_8859_1)
            .replaceFirst("{\"encryption\"", "{ \"encryption\"")
            .toByteArray(Charsets.ISO_8859_1)
        listOf(flipped, headerEdited, file.copyOf(file.size - 1), file + 0).forEach { changed ->
            assertFails(Reason.WRONG_PASSWORD_OR_TAMPERED) {
                BackupArchive.decode(changed, password)
            }
        }
    }

    @Test
    fun weakOrExcessiveIterationCountsAreRejectedBeforeKeyDerivation() {
        val file = BackupArchive.encode(withSecrets, password).toString(Charsets.ISO_8859_1)
        listOf("1000", "2000000000").forEach { count ->
            val changed = file.replaceFirst("\"iterations\":600000", "\"iterations\":$count")
            assertFails(Reason.CORRUPT) {
                BackupArchive.decode(changed.toByteArray(Charsets.ISO_8859_1), password)
            }
        }
    }

    @Test
    fun damagedForeignAndNewerFilesAreRejected() {
        val file = BackupArchive.encode(plain, null)
        assertFails(Reason.CORRUPT) { BackupArchive.decode(file.copyOf(file.size - 1), null) }
        assertFails(Reason.NOT_A_BACKUP) { BackupArchive.decode("{}".toByteArray(), null) }
        assertFails(Reason.UNSUPPORTED_VERSION) {
            BackupArchive.decode("OMNIBOT-BACKUP 2\n{}\n{}".toByteArray(), null)
        }
    }

    private fun field(file: ByteArray, name: String): String =
        Regex("\"$name\":\"([^\"]+)\"").find(file.toString(Charsets.ISO_8859_1))!!.groupValues[1]

    private fun assertFails(reason: Reason, block: () -> Unit) {
        assertEquals(reason, assertThrows(BackupException::class.java) { block() }.reason)
    }
}
