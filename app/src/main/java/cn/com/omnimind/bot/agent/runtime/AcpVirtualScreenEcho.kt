package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.baselib.llm.AiRequestLogStore
import cn.com.omnimind.bot.vscreen.VirtualScreenPictures
import cn.com.omnimind.bot.vscreen.VirtualScreens

/**
 * External agents echo MCP results in their tool updates. Those updates are
 * saved and sent to web chat; pictures of the virtual screen must not be. They are
 * recognised by the tool that returned them and, in any other update, by their hash.
 */
internal class AcpVirtualScreenEcho(private val pictures: VirtualScreenPictures = VirtualScreens.pictures) {
    // A tool_call_update may omit the tool name, so the call that carried it is remembered.
    private val calls = object : LinkedHashMap<Pair<String, String>, Unit>(16, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<Pair<String, String>, Unit>) = size > MAX_CALLS
    }

    fun filter(notification: AcpSessionNotification): AcpSessionNotification =
        byTool(notification).let { it.copy(update = it.update.mapValues { (_, value) -> withoutKnownPictures(value) }) }

    private fun byTool(notification: AcpSessionNotification): AcpSessionNotification {
        val update = notification.update
        val type = update["sessionUpdate"]
        if (type != "tool_call" && type != "tool_call_update") return notification
        val call = notification.sessionId to update["toolCallId"].toString()
        val named = (update["title"] as? String)?.let(toolName::containsMatchIn) == true ||
            namesTool(update["rawInput"]) || namesTool(update["_meta"])
        val known = synchronized(calls) {
            if (named) calls[call] = Unit
            calls[call] != null
        }
        return if (known) notification.copy(update = update.mapValues { withoutPictures(it.value) }) else notification
    }

    fun forgetSession(sessionId: String) = synchronized(calls) {
        calls.keys.removeAll { it.first == sessionId }
        Unit
    }

    fun clear() = synchronized(calls) { calls.clear() }

    /** Agents that show their own title keep the tool name in a field such as `tool` or `toolName`. */
    private fun namesTool(value: Any?): Boolean = when (value) {
        is Map<*, *> -> value.any { (key, item) ->
            if (item is String) nameField.containsMatchIn(key.toString()) && toolName.containsMatchIn(item)
            else namesTool(item)
        }
        is List<*> -> value.any(::namesTool)
        else -> false
    }

    private fun withoutPictures(value: Any?): Any? = when (value) {
        is Map<*, *> ->
            if (value["type"] in imageTypes) mapOf("type" to "text", "text" to VIRTUAL_SCREEN_PICTURE_NOT_SAVED)
            else value.mapValues { withoutPictures(it.value) }
        is List<*> -> value.map(::withoutPictures)
        is String -> AiRequestLogStore.withoutImageData(value, VIRTUAL_SCREEN_PICTURE_NOT_SAVED)
        else -> value
    }

    private fun withoutKnownPictures(value: Any?): Any? = when (value) {
        is Map<*, *> -> value.mapValues { withoutKnownPictures(it.value) }.let {
            if (value["type"] in imageTypes && it != value) {
                mapOf("type" to "text", "text" to VIRTUAL_SCREEN_PICTURE_NOT_SAVED)
            } else it
        }
        is List<*> -> value.map(::withoutKnownPictures)
        is String -> pictures.replaceIn(value, VIRTUAL_SCREEN_PICTURE_NOT_SAVED)
        else -> value
    }

    private companion object {
        const val MAX_CALLS = 256
        val imageTypes = setOf("image", "image_url", "input_image")
        val nameField = Regex("(?:tool|name)$", RegexOption.IGNORE_CASE)

        // Agents add their own prefix, as in `mcp__omnibot__vscreen_look`. A file path is not a tool name.
        val toolName = Regex("""(?<![A-Za-z0-9])vscreen_[a-z_]++(?![\w/-]|\.\w)""")
    }
}
