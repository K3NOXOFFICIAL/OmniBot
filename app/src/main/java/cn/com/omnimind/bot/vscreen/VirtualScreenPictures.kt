package cn.com.omnimind.bot.vscreen

import java.security.MessageDigest

/**
 * Hashes of the latest pictures handed out over MCP, so that an echo of one is
 * recognised wherever an agent puts it. In memory only.
 */
internal class VirtualScreenPictures {
    private val hashes = object : LinkedHashMap<String, Unit>() {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, Unit>) = size > MAX_PICTURES
    }

    fun remember(base64: String) = hash(base64).let { synchronized(hashes) { hashes[it] = Unit } }

    /** [text] with [replacement] for every remembered picture, also inside JSON or a data URL. */
    fun replaceIn(text: String, replacement: String): String {
        if (text.length < MIN_LENGTH || synchronized(hashes) { hashes.isEmpty() }) return text
        return base64Run.replace(text) { run ->
            val known = hash(run.value).let { synchronized(hashes) { it in hashes } }
            if (known) replacement else run.value
        }
    }

    /** JSON may escape the slashes, and padding is optional. */
    private fun hash(base64: String): String =
        MessageDigest.getInstance("SHA-256").digest(base64.replace("\\", "").trimEnd('=').toByteArray())
            .joinToString("") { "%02x".format(it) }

    private companion object {
        const val MAX_PICTURES = 256
        const val MIN_LENGTH = 100
        val base64Run = Regex("[A-Za-z0-9+/\\\\]{$MIN_LENGTH,}+={0,2}")
    }
}
