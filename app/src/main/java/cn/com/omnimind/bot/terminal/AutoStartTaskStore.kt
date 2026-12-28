package cn.com.omnimind.bot.terminal

import android.content.Context
import cn.com.omnimind.baselib.util.OmniLog

/** Persistent terminal services and the watchdog facts that must survive the process. */
internal class AutoStartTaskStore(private val context: Context) {
    private companion object {
        const val TAG = "EmbeddedTerminalAutoStart"
        const val PREFS_NAME = "embedded_terminal_auto_start"
        const val KEY_TASKS_JSON = "tasks_json"
        const val KEY_ACTIVE_IDS = "watchdog_active_ids"
        const val KEY_START_AFTER_REBOOT = "start_after_reboot"
    }

    private val prefs by lazy {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    }

    var startAfterReboot: Boolean
        get() = prefs.getBoolean(KEY_START_AFTER_REBOOT, false)
        set(value) = prefs.edit().putBoolean(KEY_START_AFTER_REBOOT, value).apply()

    fun load(): List<StoredAutoStartTask> {
        val raw = prefs.getString(KEY_TASKS_JSON, null)?.trim().orEmpty()
        if (raw.isEmpty()) return emptyList()
        return runCatching { StoredAutoStartTask.decodeList(raw) }.getOrElse {
            OmniLog.e(TAG, "Failed to parse terminal auto-start tasks", it)
            emptyList()
        }
    }

    fun save(tasks: List<StoredAutoStartTask>) =
        prefs.edit().putString(KEY_TASKS_JSON, StoredAutoStartTask.encodeList(tasks)).apply()

    fun activeIds(): Set<String> = prefs.getStringSet(KEY_ACTIVE_IDS, null).orEmpty().toSet()

    fun saveActiveIds(ids: Set<String>) {
        if (ids != activeIds()) prefs.edit().putStringSet(KEY_ACTIVE_IDS, ids).apply()
    }
}
