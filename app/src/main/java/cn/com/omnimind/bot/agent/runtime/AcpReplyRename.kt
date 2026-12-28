package cn.com.omnimind.bot.agent.runtime

/**
 * Finds a `/rename <name>` that the Agent wrote in its reply. Agents print the
 * command because they cannot run it. Only the first or the last line of a
 * message counts, so an explanation or a code block that shows the command does
 * not rename the conversation.
 */
internal class AcpReplyRename {
    private val message = StringBuilder()
    private var messageId: String? = null
    private var found: String? = null

    @Synchronized
    fun append(id: String?, text: String) {
        if (id != null && messageId != null && id != messageId) endMessage()
        if (id != null) messageId = id
        message.append(text)
        val excess = message.length - MAX_CHARS
        // Keep the head and the tail; the middle never counts.
        if (excess > 0) message.delete(MAX_CHARS / 2, MAX_CHARS / 2 + excess)
    }

    /** Ends the current message, for example at a tool call. */
    @Synchronized
    fun endMessage() {
        val lines = message.lines().map(String::trim).filter(String::isNotEmpty)
        message.setLength(0)
        messageId = null
        found = sequenceOf(lines.lastOrNull(), lines.firstOrNull())
            .filterNotNull()
            .mapNotNull(::acpRenameCommandTitle)
            .firstOrNull { it.length <= MAX_TITLE_CHARS } ?: found
    }

    /** The latest name of the reply, or null. */
    @Synchronized
    fun title(): String? {
        endMessage()
        return found
    }

    private companion object {
        const val MAX_CHARS = 8_192
        const val MAX_TITLE_CHARS = 120
    }
}
