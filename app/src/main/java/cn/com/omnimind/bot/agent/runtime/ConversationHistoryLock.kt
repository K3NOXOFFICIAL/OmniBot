package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/** A prompt of a conversation and a change of what its Agent knows exclude each other. */
internal class ConversationHistoryLock {
    private class Entry {
        val change = Mutex()
        val prompts = AtomicInteger()
    }

    private val entries = ConcurrentHashMap<Long, Entry>()

    private fun entry(conversationId: Long) = entries.computeIfAbsent(conversationId) { Entry() }

    /** Waits for a change, so the prompt starts with the new history. */
    suspend fun <T> prompt(conversationId: Long, block: suspend () -> T): T {
        val entry = entry(conversationId)
        entry.change.withLock { entry.prompts.incrementAndGet() }
        try {
            return block()
        } finally {
            entry.prompts.decrementAndGet()
        }
    }

    /** Refuses while a prompt runs, also when its Agent still starts. */
    suspend fun <T> change(
        conversationId: Long,
        hasTurn: suspend (Long) -> Boolean,
        block: suspend () -> T,
    ): T {
        val entry = entry(conversationId)
        return entry.change.withLock {
            check(entry.prompts.get() == 0 && !hasTurn(conversationId)) {
                t("请等待当前回复结束后再试。", "Wait until the current reply has finished, then try again.")
            }
            block()
        }
    }
}

/** These keep the history on a server, so the app can neither shorten nor copy what the Agent knows. */
internal fun requireLocalHistory(conversationMode: String?, agentId: String?) {
    check(agentId != REMOTE_CODEX_AGENT_ID && agentId != NA_AGENT_ID && conversationMode?.trim()?.lowercase() != "openclaw") {
        t(
            "此 Agent 的对话记录保存在服务器上，无法在此删除或创建分支。",
            "This Agent keeps the conversation on its server, so it cannot forget messages or continue in a branch.",
        )
    }
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
