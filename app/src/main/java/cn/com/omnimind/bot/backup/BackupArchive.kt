package cn.com.omnimind.bot.backup

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import java.security.GeneralSecurityException
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

/** Messages never contain archive content, so they are safe to log and show. */
class BackupException(val reason: Reason) : Exception(reason.name) {
    enum class Reason {
        NOT_A_BACKUP,
        UNSUPPORTED_VERSION,
        CORRUPT,
        PASSWORD_REQUIRED,
        PASSWORD_TOO_SHORT,

        /** AES-GCM cannot tell a wrong password from a modified file. */
        WRONG_PASSWORD_OR_TAMPERED,
    }
}

/**
 * Backup file: a magic line, a one-line JSON header, then the payload.
 *
 * The payload is a JSON object with one entry per category. It is plain JSON,
 * or AES-256-GCM ciphertext under a key derived from the user's password. All
 * bytes before an encrypted payload are authenticated with it. A plain payload
 * carries a checksum, which finds damage but not deliberate changes.
 */
object BackupArchive {
    const val MIN_PASSWORD_LENGTH = 8
    const val MAX_FILE_BYTES = 16 * 1024 * 1024

    /** Payload entry that holds every credential; it is never written in plain. */
    const val SECRETS_SECTION = "secrets"

    private const val MAGIC = "OMNIBOT-BACKUP"
    private const val VERSION = 1
    private const val MAX_HEADER_BYTES = 4096
    private const val KDF = "PBKDF2WithHmacSHA256"
    private const val ITERATIONS = 600_000

    /** Bounds the work that a crafted header can request before authentication. */
    private val ACCEPTED_ITERATIONS = ITERATIONS..5_000_000
    private const val CIPHER = "AES/GCM/NoPadding"
    private const val SALT_BYTES = 16
    private const val NONCE_BYTES = 12
    private const val TAG_BITS = 128
    private const val NEWLINE = '\n'.code.toByte()

    fun isEncrypted(file: ByteArray): Boolean = parse(file).encryption != null

    fun encode(sections: JsonObject, password: CharArray?): ByteArray {
        require(password != null || SECRETS_SECTION !in sections) {
            "Secrets need an encrypted backup"
        }
        val payload = sections.toString().toByteArray()
        if (password == null) {
            return prefix(buildJsonObject { put("sha256", sha256(payload)) }) + payload
        }
        if (password.size < MIN_PASSWORD_LENGTH) fail(BackupException.Reason.PASSWORD_TOO_SHORT)
        val random = SecureRandom()
        val salt = ByteArray(SALT_BYTES).also(random::nextBytes)
        val nonce = ByteArray(NONCE_BYTES).also(random::nextBytes)
        val prefix = prefix(
            buildJsonObject {
                put(
                    "encryption",
                    buildJsonObject {
                        put("kdf", KDF)
                        put("iterations", ITERATIONS)
                        put("salt", Base64.getEncoder().encodeToString(salt))
                        put("cipher", CIPHER)
                        put("nonce", Base64.getEncoder().encodeToString(nonce))
                    },
                )
            },
        )
        val cipher = cipher(Cipher.ENCRYPT_MODE, password, salt, ITERATIONS, nonce)
        cipher.updateAAD(prefix)
        return prefix + cipher.doFinal(payload)
    }

    /** Returns the sections only after the whole file passed its integrity check. */
    fun decode(file: ByteArray, password: CharArray?): JsonObject {
        val parsed = parse(file)
        val encryption = parsed.encryption
        val payload = if (encryption == null) {
            parsed.payload.also {
                if (parsed.header.text("sha256") != sha256(it)) fail(BackupException.Reason.CORRUPT)
            }
        } else {
            if (password == null || password.isEmpty()) {
                fail(BackupException.Reason.PASSWORD_REQUIRED)
            }
            decrypt(encryption, parsed, password)
        }
        val sections = runCatching { Json.parseToJsonElement(payload.decodeToString()).jsonObject }
            .getOrElse { fail(BackupException.Reason.CORRUPT) }
        if (encryption == null && SECRETS_SECTION in sections) fail(BackupException.Reason.CORRUPT)
        return sections
    }

    private fun decrypt(encryption: JsonObject, parsed: Parsed, password: CharArray): ByteArray {
        val iterations = (encryption["iterations"] as? JsonPrimitive)?.intOrNull
        val salt = encryption.bytes("salt")
        val nonce = encryption.bytes("nonce")
        if (encryption.text("kdf") != KDF || encryption.text("cipher") != CIPHER ||
            iterations == null || iterations !in ACCEPTED_ITERATIONS ||
            salt?.size != SALT_BYTES || nonce?.size != NONCE_BYTES
        ) {
            fail(BackupException.Reason.CORRUPT)
        }
        return try {
            val cipher = cipher(Cipher.DECRYPT_MODE, password, salt, iterations, nonce)
            cipher.updateAAD(parsed.prefix)
            cipher.doFinal(parsed.payload)
        } catch (_: GeneralSecurityException) {
            fail(BackupException.Reason.WRONG_PASSWORD_OR_TAMPERED)
        }
    }

    private class Parsed(val prefix: ByteArray, val header: JsonObject, val payload: ByteArray) {
        val encryption: JsonObject? = header["encryption"] as? JsonObject
    }

    private fun parse(file: ByteArray): Parsed {
        val magic = "$MAGIC ".toByteArray()
        if (file.size > MAX_FILE_BYTES || file.size < magic.size ||
            !file.copyOf(magic.size).contentEquals(magic)
        ) {
            fail(BackupException.Reason.NOT_A_BACKUP)
        }
        val versionEnd = lineEnd(file, 0)
        val version = file.decodeToString(magic.size, versionEnd).toIntOrNull()
            ?: fail(BackupException.Reason.CORRUPT)
        if (version != VERSION) fail(BackupException.Reason.UNSUPPORTED_VERSION)
        val headerEnd = lineEnd(file, versionEnd + 1)
        val header = runCatching {
            Json.parseToJsonElement(file.decodeToString(versionEnd + 1, headerEnd)).jsonObject
        }.getOrElse { fail(BackupException.Reason.CORRUPT) }
        return Parsed(
            prefix = file.copyOfRange(0, headerEnd + 1),
            header = header,
            payload = file.copyOfRange(headerEnd + 1, file.size),
        )
    }

    private fun lineEnd(file: ByteArray, start: Int): Int {
        for (index in start until minOf(file.size, start + MAX_HEADER_BYTES)) {
            if (file[index] == NEWLINE) return index
        }
        fail(BackupException.Reason.CORRUPT)
    }

    private fun prefix(header: JsonObject): ByteArray = "$MAGIC $VERSION\n$header\n".toByteArray()

    private fun cipher(
        mode: Int,
        password: CharArray,
        salt: ByteArray,
        iterations: Int,
        nonce: ByteArray,
    ): Cipher {
        val spec = PBEKeySpec(password, salt, iterations, 256)
        val key = try {
            SecretKeyFactory.getInstance(KDF).generateSecret(spec).encoded
        } finally {
            spec.clearPassword()
        }
        return Cipher.getInstance(CIPHER).apply {
            init(mode, SecretKeySpec(key, "AES"), GCMParameterSpec(TAG_BITS, nonce))
        }
    }

    private fun JsonObject.text(key: String): String? =
        runCatching { this[key]?.jsonPrimitive?.contentOrNull }.getOrNull()

    private fun JsonObject.bytes(key: String): ByteArray? =
        text(key)?.let { runCatching { Base64.getDecoder().decode(it) }.getOrNull() }

    private fun sha256(bytes: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(bytes)
            .joinToString("") { "%02x".format(java.util.Locale.ROOT, it) }

    private fun fail(reason: BackupException.Reason): Nothing = throw BackupException(reason)
}
