package cn.com.omnimind.bot.agent

import java.security.MessageDigest

/**
 * Carries the personalization as one marked block, in the built-in Agent's system prompt or in a prompt
 * to an external Harness. A Harness gets it once for each session, and again after the settings changed.
 */
internal object AgentPersonalizationBlock {
    private const val TAG = "omnibot-personalization"
    private const val OPEN = "<$TAG>"
    private const val CLOSE = "</$TAG>"
    private const val CLEARED = "The user removed their personalization. Ignore the earlier one."
    private val BLOCK = Regex("\\s*$OPEN.*?$CLOSE\\s*", RegexOption.DOT_MATCHES_ALL)

    /** @property block text to send, or null; @property delivered value to store for the session. */
    data class Delivery(val block: String?, val delivered: String?)

    fun next(rendered: String, delivered: String?): Delivery {
        if (rendered.isBlank()) {
            return Delivery(delivered?.let { wrap(CLEARED) }, null)
        }
        val fingerprint = MessageDigest.getInstance("SHA-256").digest(rendered.toByteArray())
            .joinToString("") { "%02x".format(it) }
        return Delivery(wrap(rendered).takeIf { fingerprint != delivered }, fingerprint)
    }

    /** Removes the block from an Agent's echo of the prompt, so it never enters the visible history. */
    fun strip(text: String): String = if (OPEN in text) BLOCK.replace(text, "") else text

    // The user's own text must not be able to end the block early. The replacement shares no edge with
    // the tag, so a nested tag ("omnibot-omnibot-personalization") cannot collapse into a new one.
    fun wrap(body: String) = "$OPEN\n${body.replace(TAG, "preferences", ignoreCase = true)}\n$CLOSE"
}
