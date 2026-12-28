package cn.com.omnimind.bot.task.watchdog

import android.content.Context
import cn.com.omnimind.baselib.util.OmniLog
import org.json.JSONArray
import org.json.JSONObject

internal class TaskWatchdogStore(context: Context) {
    private val prefs = context.getSharedPreferences("task_watchdog", Context.MODE_PRIVATE)

    fun isEmpty(): Boolean = !prefs.contains(KEY)

    fun load(): List<WatchedTask> = runCatching {
        val stored = JSONArray(prefs.getString(KEY, null) ?: return emptyList())
        List(stored.length()) { read(stored.getJSONObject(it)) }
    }.onFailure { OmniLog.e("TaskWatchdog", "The stored tasks are unreadable", it) }.getOrDefault(emptyList())

    /** Written through at once: the process may be killed at any time. */
    fun save(tasks: List<WatchedTask>) {
        val edit = prefs.edit()
        if (tasks.isEmpty()) edit.remove(KEY) else edit.putString(KEY, JSONArray(tasks.map(::write)).toString())
        if (!edit.commit()) OmniLog.e("TaskWatchdog", "Unable to store ${tasks.size} running tasks")
    }

    private fun write(task: WatchedTask) = JSONObject()
        .put("conversationId", task.conversationId)
        .put("request", task.request)
        .put("options", JSONObject(task.options))
        .put("startedAt", task.startedAt)
        .put("aliveAt", task.aliveAt)
        .put("failures", task.failures)
        .put("resumeAt", task.resumeAt)

    private fun read(json: JSONObject) = WatchedTask(
        conversationId = json.getLong("conversationId"),
        request = json.getString("request"),
        options = map(json.getJSONObject("options")),
        startedAt = json.getLong("startedAt"),
        aliveAt = json.getLong("aliveAt"),
        failures = json.getInt("failures"),
        resumeAt = if (json.has("resumeAt")) json.getLong("resumeAt") else null,
    )

    private fun map(json: JSONObject): Map<String, Any?> =
        json.keys().asSequence().associateWith { value(json.get(it)) }

    private fun value(json: Any?): Any? = when (json) {
        is JSONObject -> map(json)
        is JSONArray -> List(json.length()) { value(json.get(it)) }
        JSONObject.NULL -> null
        else -> json
    }

    private companion object {
        const val KEY = "tasks_v1"
    }
}
