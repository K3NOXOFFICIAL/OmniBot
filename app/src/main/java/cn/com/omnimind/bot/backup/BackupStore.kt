package cn.com.omnimind.bot.backup

import android.content.Context
import cn.com.omnimind.baselib.llm.ModelProviderConfigStore
import cn.com.omnimind.baselib.llm.ModelProviderProfile
import cn.com.omnimind.baselib.llm.OfficialProviderRegistry
import cn.com.omnimind.baselib.llm.OmniOfficialProvider
import cn.com.omnimind.baselib.llm.ProviderCustomHeaderUtils
import cn.com.omnimind.baselib.llm.SceneModelBindingStore
import cn.com.omnimind.baselib.llm.SceneOperationConfig
import cn.com.omnimind.baselib.llm.SceneOperationConfigStore
import cn.com.omnimind.baselib.llm.SceneTitleConfigStore
import cn.com.omnimind.baselib.llm.SceneVoiceConfig
import cn.com.omnimind.baselib.llm.SceneVoiceConfigStore
import cn.com.omnimind.bot.agent.runtime.AgentRuntimeManager
import cn.com.omnimind.bot.agent.AgentPromptSettingsStore
import cn.com.omnimind.bot.agent.web.WebToolBackend
import cn.com.omnimind.bot.agent.web.WebToolsConfigStore
import cn.com.omnimind.bot.agent.web.WebToolsSettings
import cn.com.omnimind.bot.agent.web.WebToolsValidationException
import cn.com.omnimind.bot.mcp.RemoteMcpConfigStore
import cn.com.omnimind.bot.mcp.RemoteMcpDiscoveryRegistry
import com.rk.libcommons.OmnibotTerminalEnvironment
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.intOrNull

/** Reads and writes everything a backup can hold in the app's own stores. */
class BackupStore(context: Context) {
    private val appContext = context.applicationContext

    /** Blocking. Fails if a stored credential cannot be read. */
    fun read(): BackupState = transaction().read()

    /**
     * Stores [next]. On any failure the old state is restored and the failure is
     * rethrown. Returns what had to be stored differently from [next].
     */
    suspend fun write(next: BackupState): List<BackupWarning> =
        withContext(NonCancellable + Dispatchers.IO) { writeLock.withLock { transaction().write(next) } }

    // Web tools can use a provider's key, so providers come first, also in a rollback.
    private fun transaction() = BackupTransaction(
        listOf(
            ProvidersPart(), McpPart(appContext), ModelsPart, FlutterPrefsPart(appContext),
            PromptsPart(appContext), VoicePart, VariablesPart(appContext), WebToolsPart,
        ),
    )

    private companion object {
        val writeLock = Mutex()
    }
}

/** One store, or several that hold one part of the state. */
internal interface BackupPart {
    fun read(state: BackupState): BackupState

    /** What this part stores. Equal values need no write. */
    fun value(state: BackupState): Any

    /** Changes the store from [from] to [to]; fails if the store does not hold [to] afterwards. */
    suspend fun write(from: BackupState, to: BackupState): List<BackupWarning>
}

internal class BackupTransaction(private val parts: List<BackupPart>) {
    fun read(): BackupState = parts.fold(BackupState()) { state, part -> part.read(state) }

    suspend fun write(next: BackupState): List<BackupWarning> {
        val previous = read()
        val attempted = mutableListOf<BackupPart>()
        try {
            return parts.filter { it.value(previous) != it.value(next) }.flatMap {
                attempted += it
                it.write(previous, next)
            }
        } catch (failure: Throwable) {
            for (part in attempted) {
                try {
                    val changed = part.write(next, previous)
                    check(changed.isEmpty()) { "The old state was not restored completely" }
                } catch (rollbackFailure: Throwable) {
                    if (rollbackFailure !== failure) failure.addSuppressed(rollbackFailure)
                }
            }
            throw failure
        }
    }
}

private class ProvidersPart : BackupPart {
    private var editingId: String? = null

    override fun read(state: BackupState): BackupState {
        val profiles = readProfiles()
        editingId = ModelProviderConfigStore.getEditingProfileId()
        return state.copy(providers = profiles)
    }

    override fun value(state: BackupState): Any = state.providers

    override suspend fun write(from: BackupState, to: BackupState): List<BackupWarning> {
        val wanted = providersToStore(from.providers, to.providers)
        ModelProviderConfigStore.replaceProfiles(wanted, editingId, deletedOfficialIds(wanted))
        val stored = readProfiles()
        checkStoredProviders(wanted, stored)
        // The platform provider is not part of the stored list, but it can be selected.
        editingId?.takeIf { id -> stored.any { it.id == id } }?.let(ModelProviderConfigStore::setEditingProfile)
        return emptyList()
    }

    private fun readProfiles(): List<ModelProviderProfile> = ModelProviderConfigStore.listProfiles().also {
        check(ModelProviderConfigStore.areCredentialsReadable()) { "Stored provider credentials cannot be read" }
    }
}

/** Account providers stay in the list, because the store signs out the missing ones. */
internal fun providersToStore(
    from: List<ModelProviderProfile>,
    to: List<ModelProviderProfile>,
): List<ModelProviderProfile> {
    val ids = to.mapTo(HashSet()) { it.id }
    return (to + from.filter { it.id !in ids && BackupState.isAccountProvider(it) })
        .filterNot { OmniOfficialProvider.isOfficialProfile(it.id) }
}

/** The store adds every official provider that is neither listed nor marked as deleted. */
internal fun deletedOfficialIds(profiles: List<ModelProviderProfile>): Set<String> =
    OfficialProviderRegistry.officialProfiles().mapTo(LinkedHashSet()) { it.id } - profiles.mapTo(HashSet()) { it.id }

/** The store renames duplicates and drops endpoints it finds unsafe, both without an error. */
internal fun checkStoredProviders(wanted: List<ModelProviderProfile>, stored: List<ModelProviderProfile>) {
    val storedById = stored.associateBy { it.id }
    for (profile in wanted) {
        val actual = checkNotNull(storedById[profile.id]) { "Provider was not stored: ${profile.name}" }
        if (BackupState.isAccountProvider(profile)) continue
        val url = ModelProviderConfigStore.normalizeBaseUrl(profile.baseUrl).orEmpty()
        check(
            actual.name == profile.name.trim() && actual.baseUrl == url && url.isBlank() == profile.baseUrl.isBlank() &&
                actual.apiKey == profile.apiKey.trim() &&
                actual.customHeaders == ProviderCustomHeaderUtils.sanitizeCustomHeaders(profile.customHeaders) &&
                actual.requestOptions == profile.requestOptions.validated(),
        ) { "Provider was not stored correctly: ${profile.name}" }
    }
    val extra = storedById.keys - wanted.mapTo(HashSet()) { it.id }
    check(extra.all(OmniOfficialProvider::isOfficialProfile)) { "Unexpected providers are stored" }
}

private class McpPart(private val context: Context) : BackupPart {
    override fun read(state: BackupState) = state.copy(mcpServers = RemoteMcpConfigStore.listServers())

    override fun value(state: BackupState): Any = state.mcpServers

    override suspend fun write(from: BackupState, to: BackupState): List<BackupWarning> {
        RemoteMcpConfigStore.replaceServers(to.mcpServers)
        (from.mcpServers + to.mcpServers).distinctBy { it.id }.forEach { RemoteMcpDiscoveryRegistry.invalidate(it.id) }
        AgentRuntimeManager.getInstance(context).invalidateMcpConfiguration()
        return emptyList()
    }
}

/** These stores do not report a failed write. */
private object ModelsPart : BackupPart {
    override fun read(state: BackupState) = state.copy(
        bindings = SceneModelBindingStore.getBindingMap(),
        titleEnabled = SceneTitleConfigStore.isEnabled(),
        useOfficialOperation = SceneOperationConfigStore.getConfig().useOfficialService,
    )

    override fun value(state: BackupState): Any =
        Triple(state.bindings.toMap(), state.titleEnabled, state.useOfficialOperation)

    override suspend fun write(from: BackupState, to: BackupState): List<BackupWarning> {
        SceneModelBindingStore.replaceBindings(to.bindings.values.toList())
        if (from.titleEnabled != to.titleEnabled) SceneTitleConfigStore.save(to.titleEnabled)
        SceneOperationConfigStore.saveConfig(SceneOperationConfig(to.useOfficialOperation))
        val wanted = to.bindings.values.map { Triple(it.sceneId.trim(), it.providerProfileId.trim(), it.modelId.trim()) }
        val stored = SceneModelBindingStore.getBindingEntries().map { Triple(it.sceneId, it.providerProfileId, it.modelId) }
        check(stored.toSet() == wanted.toSet()) { "Model bindings were not stored" }
        check(SceneTitleConfigStore.isEnabled() == to.titleEnabled) { "The title setting was not stored" }
        check(SceneOperationConfigStore.getConfig().useOfficialService == to.useOfficialOperation) {
            "The operation setting was not stored"
        }
        return emptyList()
    }
}

/** Flutter keeps its own copy in memory: it must reload its preferences after a write. */
internal object FlutterPrefs {
    const val VARIABLES = "chat_terminal_environment_variables"
    private const val TOKEN = "openclaw_token"
    private const val MANUAL = "manual_provider_model_ids_v2"
    private const val HIDDEN = "hidden_chat_provider_model_ids_v1"
    private const val THRESHOLDS = "manual_model_context_thresholds"

    fun decode(state: BackupState, stored: (String) -> Any?): BackupState {
        fun map(name: String): JsonObject = (stored(name) as? String)
            ?.let { runCatching { Json.parseToJsonElement(it) }.getOrNull() } as? JsonObject ?: JsonObject(emptyMap())
        fun ids(name: String): Map<String, List<String>> = map(name).mapNotNull { (id, value) ->
            (value as? JsonArray)?.let { list -> id to list.mapNotNull { (it as? JsonPrimitive)?.content } }
        }.toMap()
        return state.copy(
            manualModelIds = ids(MANUAL),
            hiddenModelIds = ids(HIDDEN),
            contextThresholds = map(THRESHOLDS).mapNotNull { (id, value) ->
                (value as? JsonPrimitive)?.intOrNull?.let { id to it }
            }.toMap(),
            prefs = BackupState.ALLOWED_PREFS.mapNotNull { (name, isBoolean) ->
                when (val value = stored(name)) {
                    is Boolean -> if (isBoolean) name to JsonPrimitive(value) else null
                    is String -> if (isBoolean) null else name to JsonPrimitive(value)
                    else -> null
                }
            }.toMap(),
            openClawToken = stored(TOKEN) as? String ?: "",
        )
    }

    fun encode(state: BackupState): Map<String, Any> = buildMap {
        state.prefs.filterKeys(BackupState.ALLOWED_PREFS::contains).forEach { (name, value) ->
            put(name, if (value.isString) value.content else value.content.toBooleanStrict())
        }
        if (state.openClawToken.isNotEmpty()) put(TOKEN, state.openClawToken)
        if (state.manualModelIds.isNotEmpty()) put(MANUAL, json(state.manualModelIds).toString())
        if (state.hiddenModelIds.isNotEmpty()) put(HIDDEN, json(state.hiddenModelIds).toString())
        if (state.contextThresholds.isNotEmpty()) put(THRESHOLDS, json(state.contextThresholds).toString())
    }

    /** Only the names whose value differs; null removes the name. */
    fun changes(from: Map<String, Any>, to: Map<String, Any>): Map<String, Any?> =
        (from.keys + to.keys).filter { from[it] != to[it] }.associateWith { to[it] }

    fun read(context: Context): Map<String, *> = preferences(context).all

    fun key(name: String) = "flutter.$name"

    fun commit(context: Context, changes: Map<String, Any?>) {
        val editor = preferences(context).edit()
        changes.forEach { (name, value) ->
            when (value) {
                null -> editor.remove(key(name))
                is Boolean -> editor.putBoolean(key(name), value)
                else -> editor.putString(key(name), value.toString())
            }
        }
        check(editor.commit()) { "App settings were not stored" }
    }

    private fun preferences(context: Context) =
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
}

private class FlutterPrefsPart(private val context: Context) : BackupPart {
    override fun read(state: BackupState): BackupState {
        val stored = FlutterPrefs.read(context)
        return FlutterPrefs.decode(state) { stored[FlutterPrefs.key(it)] }
    }

    override fun value(state: BackupState): Any = FlutterPrefs.encode(state)

    override suspend fun write(from: BackupState, to: BackupState): List<BackupWarning> {
        FlutterPrefs.commit(context, FlutterPrefs.changes(FlutterPrefs.encode(from), FlutterPrefs.encode(to)))
        return emptyList()
    }
}

private class PromptsPart(private val context: Context) : BackupPart {
    override fun read(state: BackupState) = state.copy(
        soul = AgentPromptSettingsStore.readSoul(context),
        chatPrompt = AgentPromptSettingsStore.readChatPrompt(context),
        personalization = AgentPromptSettingsStore.readPersonalization().encode(),
    )

    override fun value(state: BackupState): Any = Triple(state.soul, state.chatPrompt, state.personalization)

    override suspend fun write(from: BackupState, to: BackupState): List<BackupWarning> {
        AgentPromptSettingsStore.writeSoul(context, to.soul)
        AgentPromptSettingsStore.writeChatPrompt(context, to.chatPrompt)
        AgentPromptSettingsStore.writePersonalization(context, to.personalization)
        return emptyList()
    }
}

private object VoicePart : BackupPart {
    override fun read(state: BackupState) = state.copy(voice = SceneVoiceConfigStore.getConfigOrThrow())

    override fun value(state: BackupState): Any = state.voice

    override suspend fun write(from: BackupState, to: BackupState): List<BackupWarning> =
        saveVoice(from.voice, to.voice) { SceneVoiceConfigStore.saveConfig(it) }
}

/** A command with an insecure URL is refused; the old command then stays and is not used. */
internal fun saveVoice(from: SceneVoiceConfig, to: SceneVoiceConfig, save: (SceneVoiceConfig) -> Unit): List<BackupWarning> {
    try {
        save(to)
        return emptyList()
    } catch (_: IllegalArgumentException) {
        val custom = to.ttsMode == SceneVoiceConfigStore.TTS_MODE_CUSTOM_CURL
        save(
            to.copy(
                customCurlCommand = from.customCurlCommand,
                ttsMode = if (custom) SceneVoiceConfigStore.TTS_MODE_BUILTIN else to.ttsMode,
            ),
        )
        return listOf(fellBack("voice"))
    }
}

private class VariablesPart(private val context: Context) : BackupPart {
    override fun read(state: BackupState) = state.copy(variables = OmnibotTerminalEnvironment.loadUserVariables(context))

    override fun value(state: BackupState): Any = state.variables

    override suspend fun write(from: BackupState, to: BackupState): List<BackupWarning> {
        val items = to.variables.map { (name, value) -> mapOf("key" to name, "value" to value) }
        FlutterPrefs.commit(context, mapOf(FlutterPrefs.VARIABLES to json(items).toString()))
        OmnibotTerminalEnvironment.saveUserVariables(context, to.variables)
        check(OmnibotTerminalEnvironment.loadUserVariables(context) == to.variables) { "Variables were not stored" }
        return emptyList()
    }
}

private object WebToolsPart : BackupPart {
    override fun read(state: BackupState) = state.copy(
        webTools = WebToolsConfigStore.getSettings(),
        webCredentials = WebToolsConfigStore.getCredentialsOrThrow(),
    )

    override fun value(state: BackupState): Any = state.webTools to state.webCredentials

    override suspend fun write(from: BackupState, to: BackupState): List<BackupWarning> =
        saveWebTools(to.webTools) { WebToolsConfigStore.save(it, to.webCredentials) }
}

/** A backend without its key or URL is refused; the built-in one then takes its place. */
internal fun saveWebTools(settings: WebToolsSettings, save: (WebToolsSettings) -> Unit): List<BackupWarning> {
    val builtin = WebToolBackend.BUILTIN
    val candidates = listOf(
        settings, settings.copy(searchBackend = builtin), settings.copy(fetchBackend = builtin),
        settings.copy(searchBackend = builtin, fetchBackend = builtin),
    ).distinct()
    var refused: WebToolsValidationException? = null
    for (candidate in candidates) {
        try {
            save(candidate)
        } catch (failure: WebToolsValidationException) {
            refused = failure
            continue
        }
        return buildList {
            if (candidate.searchBackend != settings.searchBackend) add(fellBack("webSearch"))
            if (candidate.fetchBackend != settings.fetchBackend) add(fellBack("webFetch"))
        }
    }
    throw checkNotNull(refused)
}

private fun fellBack(name: String) =
    BackupWarning(BackupWarning.Kind.FELL_BACK_TO_BUILTIN, BackupItem(BackupCategory.SETTINGS, name))
