package cn.com.omnimind.bot.agent.runtime

import android.content.Context
import com.google.gson.JsonParser

/** Set by the runtime manager only: the model of the conversation, as this Agent names it. */
internal const val CONVERSATION_MODEL_ARG = "_conversationModel"
internal const val CONVERSATION_MODEL_IS_LAUNCH_ARG = "_conversationModelIsLaunchModel"

/** A Provider and one of its models. */
internal data class AgentModelSelection(val providerProfileId: String, val modelId: String)

/**
 * Provider and model that the user chose in one conversation. The chat page owns this record; the
 * runtime only reads it. A conversation without a record uses the Dispatch model.
 */
internal object ConversationModelSelections {
    private const val PREFERENCES = "FlutterSharedPreferences"
    private const val KEY = "flutter.conversation_model_overrides_v1"

    fun read(context: Context, conversationId: Long?): AgentModelSelection? {
        if (conversationId == null || conversationId <= 0) return null
        return parse(
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).getString(KEY, null),
            conversationId,
        )
    }

    internal fun parse(json: String?, conversationId: Long): AgentModelSelection? = runCatching {
        val entry = JsonParser.parseString(json).asJsonObject.getAsJsonObject(conversationId.toString())
        AgentModelSelection(
            entry.get("providerProfileId").asString.trim(),
            entry.get("modelId").asString.trim(),
        ).takeIf { it.providerProfileId.isNotEmpty() && it.modelId.isNotEmpty() }
    }.getOrNull()
}

/** What one Agent process was launched with, and every Provider it can serve without a new launch. */
internal class LaunchedProviders(val selection: AgentModelSelection?, val profileIds: Set<String>)

/**
 * True when the running process cannot serve [wanted], because its Provider was an input of the launch.
 */
internal fun needsProviderRelaunch(launchedProviders: Set<String>?, wanted: AgentModelSelection?): Boolean =
    launchedProviders != null && wanted != null && wanted.providerProfileId !in launchedProviders
