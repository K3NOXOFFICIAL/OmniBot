package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.bot.agent.AgentPersonalization
import cn.com.omnimind.bot.agent.AgentPersonalizationBlock
import cn.com.omnimind.bot.agent.AgentPromptSettingsStore
import java.util.concurrent.ConcurrentHashMap

/**
 * Sends the personalization with the prompts of external Agents. Every prompt path uses it: local
 * ACP, remote Codex and Na. The built-in Agent gets the same block through its system prompt.
 */
internal class AgentPersonalizationDelivery(
    private val profiles: AcpAgentProfileStore,
    private val read: () -> AgentPersonalization = AgentPromptSettingsStore::readPersonalization,
) {
    private val contextLosses = ConcurrentHashMap<String, Int>()
    private val contextUsed = ConcurrentHashMap<String, Long>()

    /** [block] belongs to one prompt; it counts as delivered only after [finished] reports success. */
    class Prompt(val block: String?, private val onAccepted: () -> Unit = {}) {
        /** [stopReason] is the lowercase ACP reason, or null if the Agent never answered. */
        fun finished(stopReason: String?) {
            if (stopReason != null && stopReason !in NOT_ACCEPTED) onAccepted()
        }
    }

    /** Agents recognize a command only on its own, so a command never carries the block. */
    fun next(agentId: String, sessionId: String, text: String): Prompt {
        if (agentId == AcpAgentProfileStore.XIAOWAN_AGENT_ID) return Prompt(null)
        if (isAcpCommandText(text)) {
            if (text.trim().split(WHITESPACE, 2).first().lowercase() in CONTEXT_COMMANDS) contextLost(sessionId)
            return Prompt(null)
        }
        val losses = contextLosses[sessionId]
        val delivery = AgentPersonalizationBlock.next(
            read().render(agentId), profiles.deliveredPersonalization(sessionId)
        )
        return Prompt(delivery.block) {
            // A compaction during this very turn may already have removed the block again.
            val lost = delivery.delivered != null && contextLosses[sessionId] != losses
            save(sessionId, if (lost) LOST else delivery.delivered)
        }
    }

    /** ACP has no compaction event; a context that shrinks by more than half was compacted or cleared. */
    fun onContextUsage(sessionId: String, used: Long) {
        val before = contextUsed.put(sessionId, used) ?: return
        if (used < before / 2) contextLost(sessionId)
    }

    fun onRemoteEvent(sessionId: String, method: String, params: Map<String, Any?>) {
        if (method == "thread/compacted") return contextLost(sessionId)
        val update = params["update"] as? Map<*, *> ?: return
        if (method != "session/update" || update["sessionUpdate"] != "usage_update") return
        (update["used"] as? Number)?.let { onContextUsage(sessionId, it.toLong()) }
    }

    /** The Agent may have forgotten the block, so the next ordinary prompt carries it again. */
    fun contextLost(sessionId: String) {
        contextLosses.merge(sessionId, 1, Int::plus)
        if (profiles.deliveredPersonalization(sessionId) != null) save(sessionId, LOST)
    }

    private fun save(sessionId: String, delivered: String?) {
        if (delivered != profiles.deliveredPersonalization(sessionId)) {
            profiles.saveDeliveredPersonalization(sessionId, delivered)
        }
    }

    private companion object {
        // Matches no fingerprint. Unlike null it still tells the Agent when the user removed the settings,
        // because a compaction summary can keep the old ones.
        const val LOST = ""
        val NOT_ACCEPTED = setOf("cancelled", "refusal", "error")
        val CONTEXT_COMMANDS = setOf("/clear", "/compact", "/new", "/reset")
        val WHITESPACE = Regex("\\s+")
    }
}

/** A remote message without the host's own block in the echoed user text; null if it held nothing else. */
internal fun withoutPersonalizationEcho(message: LinkedHashMap<String, Any?>): LinkedHashMap<String, Any?>? {
    val params = message["params"] as? Map<*, *> ?: return message
    val update = params["update"] as? Map<*, *> ?: return message
    val content = update["content"] as? Map<*, *> ?: return message
    val text = content["text"] as? String ?: return message
    if (update["sessionUpdate"] != "user_message_chunk") return message
    val visible = AgentPersonalizationBlock.strip(text)
    if (visible == text) return message
    if (visible.isBlank()) return null
    return LinkedHashMap(message).apply {
        put("params", params + ("update" to (update + ("content" to (content + ("text" to visible))))))
    }
}
