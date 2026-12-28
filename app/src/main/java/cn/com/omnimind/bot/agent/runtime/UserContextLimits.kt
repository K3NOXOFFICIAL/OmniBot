package cn.com.omnimind.bot.agent.runtime

import android.content.Context
import cn.com.omnimind.baselib.llm.ProviderModelOption
import cn.com.omnimind.bot.agent.AgentConversationContextCompactor.Companion.DEFAULT_PROMPT_TOKEN_THRESHOLD
import com.google.gson.Gson
import com.google.gson.JsonParser
import java.util.concurrent.ConcurrentHashMap

/**
 * Context limit the user last chose for each model. New conversations start
 * with it and every Harness is launched with it. The app backup includes this map.
 */
internal object UserContextLimits {
    private const val PREFERENCES = "FlutterSharedPreferences"
    private const val KEY = "flutter.manual_model_context_thresholds"
    private const val CHOSEN_DEFAULT_KEY = "flutter.conversations_with_chosen_default_context_limit"

    @Synchronized
    fun remember(context: Context, modelId: String?, limit: Int) {
        if (modelId.isNullOrBlank() || limit <= 0) return
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).edit()
            // The newest entry stays last; [latest] reads it.
            .putString(KEY, Gson().toJson(read(context) - modelId + (modelId to limit)))
            .apply()
    }

    fun forModel(context: Context, modelId: String?): Int? =
        modelId?.let { read(context)[it] }

    /** The limit the user set last, for any model; null when the user never set one. */
    fun latest(context: Context): Int? = read(context).values.lastOrNull()

    /** Limit for a new conversation or a launch without a conversation. */
    fun defaultFor(context: Context, modelId: String?): Int? = forModel(context, modelId) ?: latest(context)

    /**
     * Records that the user chose [limit] for the conversation. A conversation created before
     * the user set any limit stores [DEFAULT_PROMPT_TOKEN_THRESHOLD] as a fallback, so only
     * that value needs a record; any other stored value is a choice by itself.
     */
    @Synchronized
    fun chosen(context: Context, conversationId: Long, limit: Int) {
        val ids = chosenDefaults(context)
        val next = if (limit == DEFAULT_PROMPT_TOKEN_THRESHOLD) ids + conversationId else ids - conversationId
        if (next != ids) {
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).edit()
                .putString(CHOSEN_DEFAULT_KEY, Gson().toJson(next)).apply()
        }
    }

    /** True when the user chose the [limit] stored for the conversation; false for the creation fallback. */
    fun isChosen(context: Context, conversationId: Long, limit: Int): Boolean =
        limit != DEFAULT_PROMPT_TOKEN_THRESHOLD || conversationId in chosenDefaults(context)

    private fun chosenDefaults(context: Context): Set<Long> = runCatching {
        JsonParser.parseString(
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).getString(CHOSEN_DEFAULT_KEY, null),
        ).asJsonArray.map { it.asLong }.toSet()
    }.getOrDefault(emptySet())

    /**
     * A Harness gets the user's limit instead of the catalog value. The limit belongs
     * to the conversation, so it holds for each model that the conversation can select.
     */
    fun apply(models: List<ProviderModelOption>, limit: Int?): List<ProviderModelOption> =
        if (limit == null) models else models.map { it.copy(contextLimit = limit) }

    internal fun parse(json: String?): Map<String, Int> = runCatching {
        JsonParser.parseString(json).asJsonObject.entrySet().mapNotNull { (id, value) ->
            runCatching { value.asInt }.getOrNull()?.takeIf { it > 0 }?.let { id to it }
        }.toMap()
    }.getOrDefault(emptyMap())

    private fun read(context: Context): Map<String, Int> = parse(
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).getString(KEY, null),
    )
}

/** Context limit that each Agent process, and each conversation in it, really received. */
internal class AppliedContextLimits {
    private class Process(val limit: Int?) {
        val conversations = ConcurrentHashMap<Long, Int>()
    }

    private val processes = ConcurrentHashMap<String, Process>()

    fun launched(agentId: String, limit: Int?) {
        processes[agentId] = Process(limit)
    }

    fun applied(agentId: String, conversationId: Long, limit: Int) {
        processes.computeIfAbsent(agentId) { Process(null) }.conversations[conversationId] = limit
    }

    /** A new or reloaded session starts with the launch value again. */
    fun sessionReplaced(agentId: String, conversationId: Long) {
        processes[agentId]?.conversations?.remove(conversationId)
    }

    fun launchLimit(agentId: String): Int? = processes[agentId]?.limit

    fun current(agentId: String, conversationId: Long): Int? =
        processes[agentId]?.let { it.conversations[conversationId] ?: it.limit }
}
