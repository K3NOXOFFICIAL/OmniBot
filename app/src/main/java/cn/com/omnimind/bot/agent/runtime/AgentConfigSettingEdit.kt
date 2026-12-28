package cn.com.omnimind.bot.agent.runtime

import com.google.gson.GsonBuilder
import com.google.gson.JsonElement
import com.google.gson.JsonObject
import com.google.gson.stream.JsonReader
import com.google.gson.stream.JsonToken
import java.io.StringReader

/** One key of an Agent config file; a null [value] removes the key. */
internal data class AgentConfigSettingEdit(val path: List<String>, val value: Any?) {
    companion object {
        /** Null when the request writes a whole file instead of one key. */
        fun fromArgs(args: Map<String, Any?>): AgentConfigSettingEdit? {
            if ("settingPath" !in args) return null
            val path = (args["settingPath"] as? List<*>)?.map { it as? String }
            require(!path.isNullOrEmpty() && path.none { it.isNullOrBlank() }) { "settingPath is invalid." }
            val value = args["settingValue"]
            require(value == null || value is Boolean || value is Number || value is String) {
                "settingValue must be a switch, a number or a text."
            }
            return AgentConfigSettingEdit(path.filterNotNull(), value)
        }
    }
}

// Null members are user content too, so they are written back.
private val settingGson = GsonBuilder().setPrettyPrinting().serializeNulls().disableHtmlEscaping().create()

/** Changes one key of a JSON file. Every other key keeps its place and value. */
internal fun withJsonSetting(content: String, edit: AgentConfigSettingEdit, fileName: String): String {
    val root = parseStrictJsonObject(content.ifBlank { "{}" }, fileName)
    var parent = root
    for (key in edit.path.dropLast(1)) {
        val child = parent.get(key)
        require(child == null || child.isJsonObject) { "\"$key\" in $fileName is not an object." }
        if (child == null) {
            if (edit.value == null) return content
            parent.add(key, JsonObject())
        }
        parent = parent.getAsJsonObject(key)
    }
    val key = edit.path.last()
    if (edit.value == null) {
        parent.remove(key) ?: return content
    } else {
        parent.add(key, settingGson.toJsonTree(edit.value))
    }
    return settingGson.toJson(root) + "\n"
}

/** Rejects what a lenient parser would silently drop, such as comments or trailing text. */
private fun parseStrictJsonObject(content: String, fileName: String): JsonObject = runCatching {
    val reader = JsonReader(StringReader(content))
    val root = settingGson.getAdapter(JsonElement::class.java).read(reader)
    check(reader.peek() == JsonToken.END_DOCUMENT)
    root.asJsonObject
}.getOrElse {
    // The parser message can quote file content, so it is not passed on.
    throw IllegalArgumentException("$fileName is not a valid JSON object. Repair it in the raw editor first.")
}
