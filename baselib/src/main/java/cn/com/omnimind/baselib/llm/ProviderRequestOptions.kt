package cn.com.omnimind.baselib.llm

import com.google.gson.annotations.SerializedName
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import okhttp3.OkHttpClient
import java.util.concurrent.TimeUnit

/**
 * Optional per-provider request tuning. An unset field leaves the request,
 * client and retry budget exactly as they are without this feature.
 */
data class ProviderRequestOptions(
    /** JSON object text, merged shallowly into the top level of the request body. */
    @field:SerializedName("extraBody")
    val extraBody: String? = null,
    @field:SerializedName("timeoutSeconds")
    val timeoutSeconds: Int? = null,
    @field:SerializedName("maxRetries")
    val maxRetries: Int? = null,
) {
    fun isEmpty(): Boolean = extraBody == null && timeoutSeconds == null && maxRetries == null

    /** Normalizes user input; error messages never contain the extra body. */
    fun validated(): ProviderRequestOptions {
        require(timeoutSeconds == null || timeoutSeconds in TIMEOUT_SECONDS_RANGE) {
            "timeoutSeconds must be between 1 and 3600"
        }
        require(maxRetries == null || maxRetries in MAX_RETRIES_RANGE) {
            "maxRetries must be between 0 and 5"
        }
        return copy(
            extraBody = extraBody?.trim()?.takeIf { it.isNotEmpty() }
                ?.let(::parseExtraBody)?.takeIf { it.isNotEmpty() }?.toString()
        )
    }

    /** Stored values that are no longer valid are ignored field by field. */
    internal fun sanitized(): ProviderRequestOptions = ProviderRequestOptions(
        extraBody = runCatching {
            ProviderRequestOptions(extraBody = extraBody).validated().extraBody
        }.getOrNull(),
        timeoutSeconds = timeoutSeconds?.takeIf { it in TIMEOUT_SECONDS_RANGE },
        maxRetries = maxRetries?.takeIf { it in MAX_RETRIES_RANGE },
    )

    fun mergeInto(payload: JsonObject, anthropic: Boolean = false): JsonObject {
        val extra = extraBody?.let(::parseExtraBody) ?: return payload
        val merged = LinkedHashMap<String, JsonElement>(payload)
        merged.putAll(extra)
        // Anthropic rejects sampling parameters while thinking is active.
        val thinkingType = ((merged["thinking"] as? JsonObject)?.get("type") as? JsonPrimitive)
            ?.contentOrNull
        if (anthropic && thinkingType != null && thinkingType != "disabled") {
            ANTHROPIC_SAMPLING_KEYS.forEach(merged::remove)
        }
        return JsonObject(merged)
    }

    fun mergeInto(requestJson: String, anthropic: Boolean = false): String {
        if (extraBody == null) return requestJson
        return mergeInto(Json.parseToJsonElement(requestJson) as JsonObject, anthropic).toString()
    }

    /** Derived clients share the connection pool and dispatcher of [client]. */
    fun applyTimeout(client: OkHttpClient): OkHttpClient {
        val seconds = timeoutSeconds?.toLong() ?: return client
        return client.newBuilder()
            .connectTimeout(seconds, TimeUnit.SECONDS)
            .writeTimeout(seconds, TimeUnit.SECONDS)
            .readTimeout(seconds, TimeUnit.SECONDS)
            .build()
    }

    /** The extra body may carry credentials, so callers must ask for it explicitly. */
    fun toMap(includeExtraBody: Boolean): Map<String, Any?> = mapOf(
        "extraBody" to extraBody.takeIf { includeExtraBody },
        "hasExtraBody" to (extraBody != null),
        "timeoutSeconds" to timeoutSeconds,
        "maxRetries" to maxRetries,
    )

    companion object {
        const val MAX_RETRIES_LIMIT = 5
        private val TIMEOUT_SECONDS_RANGE = 1..3600
        private val MAX_RETRIES_RANGE = 0..MAX_RETRIES_LIMIT
        private val ANTHROPIC_SAMPLING_KEYS = listOf("temperature", "top_p", "top_k")
        private val RESERVED_KEYS = setOf(
            "model", "messages", "stream", "tools", "input", "instructions", "system",
        )
        private val JSON_NUMBER = Regex("-?(0|[1-9][0-9]*)(\\.[0-9]+)?([eE][+-]?[0-9]+)?")

        /** Reads the method-channel payload; an absent key keeps [existing], null clears it. */
        fun fromMap(
            raw: Map<*, *>,
            existing: ProviderRequestOptions = ProviderRequestOptions(),
        ): ProviderRequestOptions {
            val extraBody = if (raw.containsKey("extraBody")) raw["extraBody"] else existing.extraBody
            require(extraBody == null || extraBody is String) { "extraBody must be JSON text" }
            return ProviderRequestOptions(
                extraBody = extraBody as String?,
                timeoutSeconds = wholeNumber(raw, "timeoutSeconds", existing.timeoutSeconds),
                maxRetries = wholeNumber(raw, "maxRetries", existing.maxRetries),
            ).validated()
        }

        private fun wholeNumber(raw: Map<*, *>, key: String, existing: Int?): Int? {
            if (!raw.containsKey(key)) return existing
            val value = raw[key] ?: return null
            require(value is Int || (value is Long && value in Int.MIN_VALUE..Int.MAX_VALUE)) {
                "$key must be a whole number"
            }
            return (value as Number).toInt()
        }

        private fun parseExtraBody(text: String): JsonObject {
            // The parser's own message quotes the input, so it is not passed on.
            val root = runCatching { Json.parseToJsonElement(text) }.getOrNull()
            require(root is JsonObject && hasOnlyJsonLiterals(root)) {
                "extraBody must be a valid JSON object"
            }
            val reserved = root.keys.filter { it in RESERVED_KEYS }
            require(reserved.isEmpty()) {
                "extraBody must not set: ${reserved.joinToString(", ")}"
            }
            return root
        }

        /** The tree parser accepts bare words such as `yes` or `NaN` as values. */
        private fun hasOnlyJsonLiterals(element: JsonElement): Boolean = when (element) {
            is JsonObject -> element.values.all(::hasOnlyJsonLiterals)
            is JsonArray -> element.all(::hasOnlyJsonLiterals)
            JsonNull -> true
            is JsonPrimitive -> element.isString || element.content == "true" ||
                element.content == "false" || JSON_NUMBER.matches(element.content)
        }
    }
}
