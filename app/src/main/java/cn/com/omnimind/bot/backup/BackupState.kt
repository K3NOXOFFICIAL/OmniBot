package cn.com.omnimind.bot.backup

import cn.com.omnimind.bot.agent.AgentPersonalization
import cn.com.omnimind.baselib.llm.ChatGptOAuthProvider
import cn.com.omnimind.baselib.llm.ModelProviderProfile
import cn.com.omnimind.baselib.llm.OmniOfficialProvider
import cn.com.omnimind.baselib.llm.ProviderRequestOptions
import cn.com.omnimind.baselib.llm.SceneModelBindingEntry
import cn.com.omnimind.baselib.llm.SceneModelBindingStore
import cn.com.omnimind.baselib.llm.SceneVoiceConfig
import cn.com.omnimind.baselib.llm.SceneVoiceConfigStore
import cn.com.omnimind.bot.agent.web.WebHttpMethod
import cn.com.omnimind.bot.agent.web.WebToolBackend
import cn.com.omnimind.bot.agent.web.WebToolsCredentials
import cn.com.omnimind.bot.agent.web.WebToolsSettings
import cn.com.omnimind.bot.mcp.RemoteMcpServerConfig
import cn.com.omnimind.bot.mcp.RemoteMcpTransport
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.intOrNull

enum class BackupCategory(val key: String) {
    PROVIDERS("providers"), MCP("mcp"), MODELS("models"), SETTINGS("settings"), VARIABLES("variables")
}

data class BackupItem(val category: BackupCategory, val name: String)

data class BackupWarning(val kind: Kind, val item: BackupItem) {
    enum class Kind {
        INVALID_ENTRY, ACCOUNT_PROVIDER_SKIPPED, PROVIDER_MISSING, CREDENTIAL_REQUIRED,
        VARIABLE_VALUE_REQUIRED, FELL_BACK_TO_BUILTIN,
    }
}

data class BackupMergeResult(
    val state: BackupState,
    val overwrites: List<BackupItem>,
    val warnings: List<BackupWarning>,
)

/** Everything a backup can hold. Contains credentials: never log it. */
data class BackupState(
    val providers: List<ModelProviderProfile> = emptyList(),
    val mcpServers: List<RemoteMcpServerConfig> = emptyList(),
    val bindings: Map<String, SceneModelBindingEntry> = emptyMap(),
    val titleEnabled: Boolean = true,
    val useOfficialOperation: Boolean = false,
    val manualModelIds: Map<String, List<String>> = emptyMap(),
    val hiddenModelIds: Map<String, List<String>> = emptyMap(),
    val contextThresholds: Map<String, Int> = emptyMap(),
    /** Flutter preferences without the `flutter.` prefix; only [ALLOWED_PREFS]. */
    val prefs: Map<String, JsonPrimitive> = emptyMap(),
    val openClawToken: String = "",
    val soul: String = "",
    val chatPrompt: String = "",
    val personalization: String = "",
    val voice: SceneVoiceConfig = SceneVoiceConfig(),
    val webTools: WebToolsSettings = WebToolsSettings(),
    val webCredentials: WebToolsCredentials = WebToolsCredentials(),
    val variables: Map<String, String> = emptyMap(),
) {
    override fun toString(): String = "BackupState(redacted)"

    fun export(categories: Set<BackupCategory>, includeSecrets: Boolean): JsonObject {
        val sections = linkedMapOf<String, JsonElement>()
        val secrets = linkedMapOf<String, JsonElement>()
        fun add(category: BackupCategory, open: () -> JsonElement, secret: () -> JsonElement?) {
            if (category !in categories) return
            sections[category.key] = open()
            if (includeSecrets) secret()?.let { secrets[category.key] = it }
        }
        val ownProviders = providers.filterNot(::isAccountProvider)
        add(BackupCategory.PROVIDERS, {
            JsonArray(ownProviders.map {
                obj(
                    "id" to it.id, "name" to it.name, "baseUrl" to publicUrl(it.baseUrl).orEmpty(),
                    "sourceType" to it.sourceType, "protocolType" to it.protocolType, "wireApi" to it.wireApi,
                    "timeoutSeconds" to it.requestOptions.timeoutSeconds, "maxRetries" to it.requestOptions.maxRetries,
                )
            })
        }) {
            JsonObject(ownProviders.associate {
                it.id to obj(
                    "url" to it.baseUrl, "key" to it.apiKey, "headers" to it.customHeaders,
                    "extraBody" to it.requestOptions.extraBody,
                )
            })
        }
        add(BackupCategory.MCP, {
            JsonArray(mcpServers.map {
                obj(
                    "id" to it.id, "name" to it.name, "endpointUrl" to publicUrl(it.endpointUrl).orEmpty(),
                    "transport" to it.transport.value, "enabled" to it.enabled,
                )
            })
        }) {
            JsonObject(mcpServers.associate {
                it.id to obj("url" to it.endpointUrl, "key" to it.bearerToken, "headers" to it.headers)
            })
        }
        add(BackupCategory.MODELS, {
            obj(
                "bindings" to bindings.mapValues { (_, it) ->
                    obj("provider" to it.providerProfileId, "model" to it.modelId)
                },
                "titleEnabled" to titleEnabled, "useOfficialOperation" to useOfficialOperation,
                "manual" to manualModelIds, "hidden" to hiddenModelIds, "contextThresholds" to contextThresholds,
            )
        }) { null }
        add(BackupCategory.SETTINGS, {
            val open = prefs.filterKeys(ALLOWED_PREFS::contains).toMutableMap()
            open[OPENCLAW_URL]?.let { open[OPENCLAW_URL] = JsonPrimitive(publicUrl(it.content).orEmpty()) }
            obj(
                "prefs" to open, "soul" to soul, "chatPrompt" to chatPrompt,
                "personalization" to personalization,
                "voice" to obj(
                    "autoPlay" to voice.autoPlay, "voiceId" to voice.voiceId, "stylePreset" to voice.stylePreset,
                    "customStyle" to voice.customStyle, "ttsMode" to voice.ttsMode,
                    "recognitionProvider" to voice.speechRecognitionProviderId,
                    "synthesisProvider" to voice.speechSynthesisProviderId,
                    "synthesisVoice" to voice.speechSynthesisVoiceId,
                    "recognitionModel" to voice.speechRecognitionModelId,
                    "recognitionLanguage" to voice.speechRecognitionLanguage,
                    "synthesisModel" to voice.speechSynthesisModelId,
                    "synthesisInstructions" to voice.speechSynthesisInstructions,
                    "synthesisSpeed" to voice.speechSynthesisSpeed?.toString(),
                ),
                "web" to obj(
                    "searchBackend" to webTools.searchBackend.wireName, "fetchBackend" to webTools.fetchBackend.wireName,
                    "deepSeekUrl" to publicUrl(webTools.deepSeek.baseUrl).orEmpty(),
                    "search" to webTools.customSearch.run {
                        obj(
                            "url" to publicUrl(url).orEmpty(), "method" to method.name, "resultsPath" to resultsPath,
                            "titleField" to titleField, "urlField" to urlField, "snippetField" to snippetField,
                        )
                    },
                    "fetch" to webTools.customFetch.run {
                        obj(
                            "url" to publicUrl(url).orEmpty(), "method" to method.name,
                            "contentField" to contentField, "titleField" to titleField,
                        )
                    },
                ),
            )
        }) {
            obj(
                "voiceCommand" to voice.customCurlCommand,
                "openClaw" to obj("url" to prefs[OPENCLAW_URL]?.content, "key" to openClawToken),
                "deepSeek" to obj("url" to webTools.deepSeek.baseUrl, "key" to webCredentials.deepSeekApiKey),
                "search" to webTools.customSearch.run {
                    obj("url" to url, "key" to webCredentials.customSearchApiKey, "headersText" to headersText, "body" to bodyTemplate)
                },
                "fetch" to webTools.customFetch.run {
                    obj("url" to url, "key" to webCredentials.customFetchApiKey, "headersText" to headersText, "body" to bodyTemplate)
                },
            )
        }
        add(BackupCategory.VARIABLES, { json(variables.keys.toList()) }) { json(variables) }
        if (secrets.isNotEmpty()) sections[BackupArchive.SECRETS_SECTION] = JsonObject(secrets)
        return JsonObject(sections)
    }

    companion object {
        const val OPENCLAW_URL = "openclaw_base_url"

        /** Preference name to whether it is a boolean; all others are strings. */
        val ALLOWED_PREFS: Map<String, Boolean> = mapOf(
            "theme_option" to false, "language_option" to false, "habitual_hand" to false,
            "chat_startup_behavior" to false, "home_greeting_settings" to false,
            "prevent_screen_sleep_during_tasks" to true, "task_completion_notification_enabled" to true,
            "use_independent_chat_send_button" to true, "recent_conversations_only_enabled" to true,
            "openclaw_enabled" to true, OPENCLAW_URL to false,
        )

        fun merge(current: BackupState, sections: JsonObject): BackupMergeResult = Merger(current, sections).run()

        internal fun isAccountProvider(profile: ModelProviderProfile): Boolean =
            ChatGptOAuthProvider.isOAuth(profile.sourceType) || profile.sourceType == OmniOfficialProvider.SOURCE_TYPE ||
                OmniOfficialProvider.isOfficialProfile(profile.id)

        private val URL = Regex("^(https?|wss?)://([^/?#\\s]+)([^?#\\s]*)(?:[?#]\\S*)?$", RegexOption.IGNORE_CASE)

        /** The URL without user info, query and token-like path parts; null if it is not a URL. */
        internal fun publicUrl(raw: String): String? {
            val url = raw.trim()
            val (scheme, authority, path) = URL.matchEntire(url)?.destructured ?: return null
            val host = authority.substringAfterLast('@').lowercase().ifEmpty { return null }
            val safePath = path.split('/').filter { it.isNotEmpty() && !isTokenLike(it) }.joinToString("") { "/$it" }
            // A lone trailing '#' marks a complete request URL and is not a fragment.
            return "${scheme.lowercase()}://$host$safePath" + if (url.endsWith("#")) "#" else ""
        }

        private fun isTokenLike(part: String): Boolean =
            part.startsWith("sk-") || '%' in part || '=' in part ||
                (part.length >= 16 && part.any(Char::isDigit) && part.any(Char::isLetter)) || part.length >= 32
    }
}

private class Merger(private val current: BackupState, private val sections: JsonObject) {
    private val warnings = linkedSetOf<BackupWarning>()
    private val secrets = sections.child(BackupArchive.SECRETS_SECTION)

    private class Endpoint(val url: String, val secret: JsonObject?, val keepStored: Boolean)

    fun run(): BackupMergeResult {
        var next = mergeProviders(current)
        next = mergeMcp(next)
        next = mergeModels(next)
        next = mergeSettings(next)
        next = mergeVariables(next)
        return BackupMergeResult(next, overwrites(next), warnings.toList())
    }

    private fun warn(kind: BackupWarning.Kind, category: BackupCategory, name: String) {
        warnings += BackupWarning(kind, BackupItem(category, name))
    }

    /**
     * A stored credential survives only together with the stored URL. A URL from
     * the file is used only with credentials from the same file, or with none.
     */
    private fun endpoint(storedUrl: String?, fileUrl: String?, secret: JsonObject?): Endpoint? {
        val secretUrl = secret?.text("url")?.takeIf(String::isNotBlank)
        val public = BackupState.publicUrl(secretUrl ?: fileUrl.orEmpty())
        if (public == null && !(secretUrl ?: fileUrl).isNullOrBlank()) return null
        val hasSecret = secretUrl != null && (
            secretUrl != public || !secret.text("key").isNullOrBlank() ||
                !secret.text("headersText").isNullOrBlank() || secret.child("headers").isNotEmpty() ||
                !secret.text("extraBody").isNullOrBlank()
            )
        if (hasSecret) return Endpoint(secretUrl!!, secret, false)
        if (storedUrl != null && BackupState.publicUrl(storedUrl).orEmpty() == public.orEmpty()) {
            return Endpoint(storedUrl, null, true)
        }
        return Endpoint(public.orEmpty(), secret, false)
    }

    private fun mergeProviders(state: BackupState): BackupState {
        val category = BackupCategory.PROVIDERS
        val result = state.providers.associateByTo(linkedMapOf()) { it.id }
        for (raw in sections.list(category.key)) {
            val id = raw.text("id")?.trim().orEmpty()
            val name = raw.text("name").orEmpty().ifBlank { id }
            val old = result[id]
            val imported = ModelProviderProfile(id = id, name = name, sourceType = raw.text("sourceType") ?: "custom")
            if (BackupState.isAccountProvider(imported) || old?.let(BackupState::isAccountProvider) == true) {
                warn(BackupWarning.Kind.ACCOUNT_PROVIDER_SKIPPED, category, name)
                continue
            }
            val target = endpoint(old?.baseUrl, raw.text("baseUrl"), secrets.child(category.key).child(id))
            if (id.isEmpty() || target == null) {
                warn(BackupWarning.Kind.INVALID_ENTRY, category, name)
                continue
            }
            result[id] = imported.copy(
                baseUrl = target.url,
                apiKey = if (target.keepStored) old!!.apiKey else target.secret?.text("key").orEmpty(),
                customHeaders = if (target.keepStored) old!!.customHeaders else target.secret.headers(),
                protocolType = raw.text("protocolType") ?: imported.protocolType,
                wireApi = raw.text("wireApi") ?: imported.wireApi,
                requestOptions = mergeRequestOptions(old?.requestOptions ?: ProviderRequestOptions(), raw, target, name),
            )
            if (target.url.isNotEmpty() && result.getValue(id).run { apiKey.isBlank() && customHeaders.isEmpty() }) {
                warn(BackupWarning.Kind.CREDENTIAL_REQUIRED, category, name)
            }
        }
        return state.copy(providers = result.values.toList())
    }

    /** The extra body can hold credentials, so it follows the same rule as the key. */
    private fun mergeRequestOptions(
        old: ProviderRequestOptions, raw: JsonObject, target: Endpoint, name: String,
    ): ProviderRequestOptions {
        // The store rejects the whole import for one invalid option.
        fun valid(options: ProviderRequestOptions) = runCatching { options.validated() }.getOrElse {
            warn(BackupWarning.Kind.INVALID_ENTRY, BackupCategory.PROVIDERS, name)
            ProviderRequestOptions()
        }
        // Backups from older versions do not have these fields.
        fun number(key: String, stored: Int?) = if (key in raw) (raw[key] as? JsonPrimitive)?.intOrNull else stored
        return ProviderRequestOptions(
            extraBody = if (target.keepStored) old.extraBody
            else valid(ProviderRequestOptions(extraBody = target.secret?.text("extraBody"))).extraBody,
            timeoutSeconds = valid(
                ProviderRequestOptions(timeoutSeconds = number("timeoutSeconds", old.timeoutSeconds)),
            ).timeoutSeconds,
            maxRetries = valid(ProviderRequestOptions(maxRetries = number("maxRetries", old.maxRetries))).maxRetries,
        )
    }

    private fun mergeMcp(state: BackupState): BackupState {
        val category = BackupCategory.MCP
        val result = state.mcpServers.associateByTo(linkedMapOf()) { it.id }
        for (raw in sections.list(category.key)) {
            val id = raw.text("id")?.trim().orEmpty()
            val name = raw.text("name").orEmpty().ifBlank { id }
            val old = result[id]
            val target = endpoint(old?.endpointUrl, raw.text("endpointUrl"), secrets.child(category.key).child(id))
            if (id.isEmpty() || target == null || target.url.isEmpty()) {
                warn(BackupWarning.Kind.INVALID_ENTRY, category, name)
                continue
            }
            val base = old?.takeIf { target.keepStored } ?: RemoteMcpServerConfig(
                id = id, name = name, endpointUrl = target.url,
                bearerToken = target.secret?.text("key").orEmpty(), headers = target.secret.headers(),
            )
            result[id] = base.copy(
                name = name, transport = RemoteMcpTransport.fromValue(raw.text("transport")),
                enabled = raw.bool("enabled") ?: base.enabled,
            )
            if (old != null && (old.bearerToken.isNotBlank() || old.headers.isNotEmpty()) &&
                base.bearerToken.isBlank() && base.headers.isEmpty()
            ) {
                warn(BackupWarning.Kind.CREDENTIAL_REQUIRED, category, name)
            }
        }
        return state.copy(mcpServers = result.values.toList())
    }

    private fun mergeModels(state: BackupState): BackupState {
        val category = BackupCategory.MODELS
        val raw = sections[category.key] as? JsonObject ?: return state
        val ids = state.providers.mapTo(HashSet()) { it.id }
        fun known(id: String, name: String) = (id in ids).also {
            if (!it) warn(BackupWarning.Kind.PROVIDER_MISSING, category, name)
        }
        val bindings = state.bindings.toMutableMap()
        raw.child("bindings").forEach { (scene, value) ->
            val provider = (value as? JsonObject)?.text("provider").orEmpty()
            val model = (value as? JsonObject)?.text("model").orEmpty()
            if (!SceneModelBindingStore.isValidSceneId(scene) || !SceneModelBindingStore.isValidModelName(model)) {
                warn(BackupWarning.Kind.INVALID_ENTRY, category, scene)
            } else if (known(provider, scene)) {
                bindings[scene] = SceneModelBindingEntry(scene, provider, model)
            }
        }
        fun modelIds(key: String) = raw.child(key).mapNotNull { (id, value) ->
            (value as? JsonArray)?.takeIf { known(id, id) }?.mapNotNull { it.string() }?.let { id to it }
        }
        return state.copy(
            bindings = bindings,
            titleEnabled = raw.bool("titleEnabled") ?: state.titleEnabled,
            useOfficialOperation = raw.bool("useOfficialOperation") ?: state.useOfficialOperation,
            manualModelIds = state.manualModelIds + modelIds("manual"),
            hiddenModelIds = state.hiddenModelIds + modelIds("hidden"),
            contextThresholds = state.contextThresholds + raw.child("contextThresholds").mapNotNull { (id, value) ->
                (value as? JsonPrimitive)?.intOrNull?.takeIf { it > 0 }?.let { id to it }
            },
        )
    }

    private fun mergeSettings(state: BackupState): BackupState {
        val category = BackupCategory.SETTINGS
        val raw = sections[category.key] as? JsonObject ?: return state
        val secret = secrets.child(category.key)
        val prefs = state.prefs.toMutableMap()
        raw.child("prefs").forEach { (key, value) ->
            val isBoolean = BackupState.ALLOWED_PREFS[key]
            val valid = value is JsonPrimitive && value !is JsonNull &&
                if (isBoolean == true) !value.isString && value.booleanOrNull != null else value.isString
            if (isBoolean == null || !valid) warn(BackupWarning.Kind.INVALID_ENTRY, category, key)
            else if (key != BackupState.OPENCLAW_URL) prefs[key] = value as JsonPrimitive
        }
        var token = state.openClawToken
        raw.child("prefs").text(BackupState.OPENCLAW_URL)?.let { url ->
            val target = endpoint(state.prefs[BackupState.OPENCLAW_URL]?.content, url, secret.child("openClaw"))
            if (target == null) {
                warn(BackupWarning.Kind.INVALID_ENTRY, category, BackupState.OPENCLAW_URL)
            } else if (!target.keepStored) {
                prefs[BackupState.OPENCLAW_URL] = JsonPrimitive(target.url)
                token = target.secret?.text("key").orEmpty()
                if (token.isBlank() && target.url.isNotEmpty()) {
                    warn(BackupWarning.Kind.CREDENTIAL_REQUIRED, category, BackupState.OPENCLAW_URL)
                }
            }
        }
        val merged = state.copy(
            prefs = prefs, openClawToken = token,
            soul = raw.text("soul") ?: state.soul, chatPrompt = raw.text("chatPrompt") ?: state.chatPrompt,
            personalization = raw.text("personalization")?.let { AgentPersonalization.decode(it).encode() }
                ?: state.personalization,
            voice = (raw["voice"] as? JsonObject)?.let { mergeVoice(state, it, secret) } ?: state.voice,
        )
        return (raw["web"] as? JsonObject)?.let { mergeWeb(merged, it, secret) } ?: merged
    }

    private fun mergeVoice(state: BackupState, raw: JsonObject, secret: JsonObject): SceneVoiceConfig {
        val old = state.voice
        fun provider(key: String, stored: String?): String? {
            val id = raw.text(key)?.takeIf(String::isNotBlank) ?: return stored
            if (state.providers.any { it.id == id }) return id
            warn(BackupWarning.Kind.PROVIDER_MISSING, BackupCategory.SETTINGS, "voice")
            return stored
        }
        val merged = old.copy(
            autoPlay = raw.bool("autoPlay") ?: old.autoPlay, voiceId = raw.text("voiceId") ?: old.voiceId,
            stylePreset = raw.text("stylePreset") ?: old.stylePreset,
            customStyle = raw.text("customStyle") ?: old.customStyle, ttsMode = raw.text("ttsMode") ?: old.ttsMode,
            customCurlCommand = secret.text("voiceCommand")?.takeIf(String::isNotBlank) ?: old.customCurlCommand,
            speechRecognitionProviderId = provider("recognitionProvider", old.speechRecognitionProviderId),
            speechSynthesisProviderId = provider("synthesisProvider", old.speechSynthesisProviderId),
            speechSynthesisVoiceId = raw.text("synthesisVoice") ?: old.speechSynthesisVoiceId,
            speechRecognitionModelId = raw.text("recognitionModel") ?: old.speechRecognitionModelId,
            speechRecognitionLanguage = raw.text("recognitionLanguage") ?: old.speechRecognitionLanguage,
            speechSynthesisModelId = raw.text("synthesisModel") ?: old.speechSynthesisModelId,
            speechSynthesisInstructions = raw.text("synthesisInstructions") ?: old.speechSynthesisInstructions,
            speechSynthesisSpeed = raw.text("synthesisSpeed")?.toDoubleOrNull() ?: old.speechSynthesisSpeed,
        )
        if (merged.ttsMode != SceneVoiceConfigStore.TTS_MODE_CUSTOM_CURL || merged.customCurlCommand.isNotBlank()) return merged
        warn(BackupWarning.Kind.FELL_BACK_TO_BUILTIN, BackupCategory.SETTINGS, "voice")
        return merged.copy(ttsMode = SceneVoiceConfigStore.TTS_MODE_BUILTIN)
    }

    private fun mergeWeb(state: BackupState, raw: JsonObject, secret: JsonObject): BackupState {
        val old = state.webTools
        val keys = state.webCredentials
        fun target(name: String, stored: String, url: String?) = endpoint(stored, url, secret.child(name))
            ?: Endpoint(stored, null, true).also { warn(BackupWarning.Kind.INVALID_ENTRY, BackupCategory.SETTINGS, name) }
        fun key(target: Endpoint, stored: String) = if (target.keepStored) stored else target.secret?.text("key").orEmpty()

        val deep = target("deepSeek", old.deepSeek.baseUrl, raw.text("deepSeekUrl") ?: old.deepSeek.baseUrl)
        val deepKey = key(deep, keys.deepSeekApiKey)
        // Without its own key this backend sends the DeepSeek provider's key to the configured URL.
        val redirects = !deep.keepStored && deepKey.isBlank()
        if (redirects) warn(BackupWarning.Kind.CREDENTIAL_REQUIRED, BackupCategory.SETTINGS, "deepSeek")
        val rawSearch = raw.child("search")
        val search = target("search", old.customSearch.url, rawSearch.text("url") ?: old.customSearch.url)
        val rawFetch = raw.child("fetch")
        val fetch = target("fetch", old.customFetch.url, rawFetch.text("url") ?: old.customFetch.url)
        fun hidden(target: Endpoint, name: String, stored: String, default: String) =
            if (target.keepStored) stored else target.secret?.text(name) ?: default
        val blank = WebToolsSettings()
        val settings = WebToolsSettings(
            searchBackend = raw.text("searchBackend")?.let(WebToolBackend::fromWire) ?: old.searchBackend,
            fetchBackend = raw.text("fetchBackend")?.let(WebToolBackend::fromWire) ?: old.fetchBackend,
            deepSeek = if (redirects) blank.deepSeek else old.deepSeek.copy(baseUrl = deep.url),
            customSearch = old.customSearch.copy(
                url = search.url, method = rawSearch.text("method")?.let(WebHttpMethod::fromWire) ?: old.customSearch.method,
                headersText = hidden(search, "headersText", old.customSearch.headersText, ""),
                bodyTemplate = hidden(search, "body", old.customSearch.bodyTemplate, blank.customSearch.bodyTemplate),
                resultsPath = rawSearch.text("resultsPath") ?: old.customSearch.resultsPath,
                titleField = rawSearch.text("titleField") ?: old.customSearch.titleField,
                urlField = rawSearch.text("urlField") ?: old.customSearch.urlField,
                snippetField = rawSearch.text("snippetField") ?: old.customSearch.snippetField,
            ),
            customFetch = old.customFetch.copy(
                url = fetch.url, method = rawFetch.text("method")?.let(WebHttpMethod::fromWire) ?: old.customFetch.method,
                headersText = hidden(fetch, "headersText", old.customFetch.headersText, ""),
                bodyTemplate = hidden(fetch, "body", old.customFetch.bodyTemplate, blank.customFetch.bodyTemplate),
                contentField = rawFetch.text("contentField") ?: old.customFetch.contentField,
                titleField = rawFetch.text("titleField") ?: old.customFetch.titleField,
            ),
        )
        return state.copy(
            webTools = settings,
            webCredentials = WebToolsCredentials(
                deepKey, key(search, keys.customSearchApiKey), key(fetch, keys.customFetchApiKey),
            ),
        )
    }

    private fun mergeVariables(state: BackupState): BackupState {
        val category = BackupCategory.VARIABLES
        val values = secrets.child(category.key)
        val result = state.variables.toMutableMap()
        (sections[category.key] as? JsonArray).orEmpty().mapNotNull { it.string() }.forEach { name ->
            val value = values.text(name)
            if (!VARIABLE.matches(name)) warn(BackupWarning.Kind.INVALID_ENTRY, category, name)
            else if (value != null) result[name] = value
            else if (name !in result) warn(BackupWarning.Kind.VARIABLE_VALUE_REQUIRED, category, name)
        }
        return state.copy(variables = result)
    }

    private fun overwrites(next: BackupState): List<BackupItem> = buildList {
        fun <K, V> changed(category: BackupCategory, old: Map<K, V>, new: Map<K, V>, name: (K, V) -> String) =
            old.forEach { (key, value) -> if (new[key] != value) add(BackupItem(category, name(key, value))) }
        fun single(category: BackupCategory, name: String, old: Any?, new: Any?) {
            if (old != new) add(BackupItem(category, name))
        }
        changed(BackupCategory.PROVIDERS, current.providers.associateBy { it.id }, next.providers.associateBy { it.id }) { _, it -> it.name }
        changed(BackupCategory.MCP, current.mcpServers.associateBy { it.id }, next.mcpServers.associateBy { it.id }) { _, it -> it.name }
        for (map in listOf(BackupState::bindings, BackupState::manualModelIds, BackupState::hiddenModelIds, BackupState::contextThresholds)) {
            changed(BackupCategory.MODELS, map(current), map(next)) { key, _ -> key }
        }
        single(BackupCategory.MODELS, "titleEnabled", current.titleEnabled, next.titleEnabled)
        single(BackupCategory.MODELS, "useOfficialOperation", current.useOfficialOperation, next.useOfficialOperation)
        changed(BackupCategory.SETTINGS, current.prefs, next.prefs) { key, _ -> key }
        single(BackupCategory.SETTINGS, "openclaw_token", current.openClawToken, next.openClawToken)
        single(BackupCategory.SETTINGS, "soul", current.soul, next.soul)
        single(BackupCategory.SETTINGS, "chatPrompt", current.chatPrompt, next.chatPrompt)
        single(BackupCategory.SETTINGS, "personalization", current.personalization, next.personalization)
        single(BackupCategory.SETTINGS, "voice", current.voice, next.voice)
        single(BackupCategory.SETTINGS, "webTools", current.webTools to current.webCredentials, next.webTools to next.webCredentials)
        changed(BackupCategory.VARIABLES, current.variables, next.variables) { key, _ -> key }
    }.distinct()

    private companion object {
        val VARIABLE = Regex("[A-Za-z_][A-Za-z0-9_]*")
    }
}

private fun obj(vararg fields: Pair<String, Any?>): JsonObject = json(fields.toMap()) as JsonObject

internal fun json(value: Any?): JsonElement = when (value) {
    null -> JsonNull
    is JsonElement -> value
    is Boolean -> JsonPrimitive(value)
    is Number -> JsonPrimitive(value)
    is Map<*, *> -> JsonObject(value.entries.associate { (key, item) -> key.toString() to json(item) })
    is List<*> -> JsonArray(value.map(::json))
    else -> JsonPrimitive(value.toString())
}

private fun JsonElement?.string(): String? = (this as? JsonPrimitive)?.takeIf { it.isString }?.content
private fun JsonObject.text(key: String): String? = this[key].string()
private fun JsonObject.bool(key: String): Boolean? = (this[key] as? JsonPrimitive)?.takeIf { !it.isString }?.booleanOrNull
private fun JsonObject.child(key: String): JsonObject = this[key] as? JsonObject ?: JsonObject(emptyMap())
private fun JsonObject.list(key: String): List<JsonObject> = (this[key] as? JsonArray).orEmpty().filterIsInstance<JsonObject>()
private fun JsonObject?.headers(): Map<String, String> =
    this?.child("headers").orEmpty().mapNotNull { (name, value) -> value.string()?.let { name to it } }.toMap()
