package cn.com.omnimind.bot.agent

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import com.google.gson.GsonBuilder

/** Export formats consume the native history directly; Flutter never hydrates an entire chat to copy it. */
internal object ConversationTranscript {
    private val json = GsonBuilder().setPrettyPrinting().disableHtmlEscaping().serializeNulls().create()

    fun clipboard(messages: List<Map<String, Any?>>): String = messages.asReversed().mapNotNull { message ->
        if ((message["type"] as? Number)?.toInt() != 1) return@mapNotNull null
        val text = (message["content"] as? Map<*, *>)?.get("text")?.toString()?.trim().orEmpty()
        if (text.isEmpty()) return@mapNotNull null
        val role = if ((message["user"] as? Number)?.toInt() == 1) t("用户", "User") else t("助手", "Assistant")
        "$role${t("：", ":")}\n$text"
    }.joinToString("\n\n")

    fun export(conversationId: Long, mode: String, messages: List<Map<String, Any?>>): String =
        json.toJson(linkedMapOf("conversationId" to conversationId, "mode" to mode, "messages" to messages))
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
