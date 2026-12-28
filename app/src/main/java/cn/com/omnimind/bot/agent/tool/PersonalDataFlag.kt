package cn.com.omnimind.bot.agent

import android.content.Context

/**
 * Whether a run of this conversation has read personal data. The data stays in the
 * history, so the flag is stored and never cleared. An unidentified conversation
 * counts as read.
 */
internal class PersonalDataFlag(context: Context, conversationId: Long?) {
    private val key = conversationId?.takeIf { it > 0 }?.toString()
    private val preferences = key?.let {
        context.getSharedPreferences("agent_personal_data_read", Context.MODE_PRIVATE)
    }

    fun get(): Boolean = preferences?.getBoolean(key, false) ?: true

    /** commit, not apply: the flag must be on disk before the data reaches the history. */
    fun set() {
        preferences?.edit()?.putBoolean(key, true)?.commit()
    }
}
