package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.baselib.llm.ProviderModelOption
import cn.com.omnimind.baselib.llm.OpenAiWireApi
import com.google.gson.JsonParser

internal object CodexConfigAdapter : AgentConfigAdapter {
    override suspend fun readConfig(
        input: AgentProviderMappingInput,
        access: AgentConfigFileAccess,
    ): Map<String, Any?> {
        val configToml = access.read(
            input.setupPath(CODEX_CONFIG_TOML_PATH, AgentRuntimeDefaults.CODEX_HOME),
            "codex-agent-config-read",
        )
        val provider = input.provider
        val authJson = if (input.usesHostManagedProvider) "" else access.read(
            input.setupPath(CODEX_AUTH_JSON_PATH, AgentRuntimeDefaults.CODEX_HOME),
            "codex-agent-auth-read",
        )
        return linkedMapOf(
            "agentId" to input.agentId,
            "kind" to "codex",
            "configPath" to input.setupPath(CODEX_CONFIG_TOML_DISPLAY_PATH, "~/.codex"),
            "authPath" to input.setupPath(CODEX_AUTH_JSON_DISPLAY_PATH, "~/.codex"),
            "baseUrl" to (if (input.usesHostManagedProvider) {
                input.providerProfile?.baseUrl.orEmpty()
            } else provider?.baseUrl ?: extractTomlString(configToml, "base_url").orEmpty()),
            "model" to input.model.orEmpty(),
            "apiKey" to extractOpenAiApiKey(authJson).orEmpty(),
        )
    }

    override fun directConfigWrites(
        input: AgentProviderMappingInput,
        args: Map<String, Any?>,
        providerModels: List<ProviderModelOption>,
    ): List<AgentConfigWrite> {
        if (input.usesHostManagedProvider) {
            val model = resolveAcpLaunchModelForDispatch(providerModels.map { it.id }, input.model)
                ?: throw IllegalArgumentException("Select a Provider model first.")
            val catalog = (providerModels + ProviderModelOption(id = model)).distinctBy { it.id }
            if (input.provider != null) {
                // The manager supplies this process's existing grant when online.
                val configured = input.copy(model = model)
                return launchConfigWrites(configured, map(configured), catalog, "")
            }
            // Saving offline settings must not manufacture a usable route or
            // fetch credentials. The next launch writes its actual relay URL.
            return listOf(AgentConfigWrite(
                path = input.setupPath(CODEX_MODEL_CATALOG_JSON_PATH, AgentRuntimeDefaults.CODEX_HOME),
                content = buildCodexModelCatalogJson(catalog),
                executorKey = "codex-agent-config-write",
            ))
        }
        val baseUrl = args.agentConfigStringValue("baseUrl")
            ?: throw IllegalArgumentException("Base URL is required.")
        val model = args.agentConfigStringValue("model")
            ?: throw IllegalArgumentException("Model ID is required.")
        val apiKey = args.agentConfigStringValue("apiKey")
            ?: throw IllegalArgumentException("API Key is required.")
        val resolvedModel = resolveAcpLaunchModel(
            providerModelIds = providerModels.map(ProviderModelOption::id),
            boundModel = model,
        ) ?: throw IllegalArgumentException(
            "Model must be selected from the current Provider /models response."
        )
        // The complete Codex surface consists of three files and is emitted
        // by launchConfigWrites. This marker lets the manager use the same
        // adapter-owned path without a profile-id switch.
        val provider = input.provider ?: throw IllegalArgumentException(
            "Provider settings are required for Codex configuration."
        )
        val mapping = map(input.copy(
            provider = provider.copy(baseUrl = baseUrl, apiKey = apiKey),
            model = resolvedModel,
        ))
        return listOf(
            AgentConfigWrite(
                path = input.setupPath(CODEX_CONFIG_TOML_PATH, AgentRuntimeDefaults.CODEX_HOME),
                content = buildCodexConfigToml(
                    baseUrl = mapping.codexBaseUrl ?: normalizeCodexBaseUrl(baseUrl),
                    model = mapping.codexModel ?: resolvedModel,
                    wireApi = mapping.codexWireApi ?: OpenAiWireApi.RESPONSES,
                    modelCatalogPath = input.setupPath(CODEX_MODEL_CATALOG_JSON_PATH, AgentRuntimeDefaults.CODEX_HOME),
                    envHttpHeaders = mapping.codexEnvHttpHeaders,
                    authentication = provider.authentication,
                ),
                executorKey = "codex-agent-config-write",
            ),
            AgentConfigWrite(
                path = input.setupPath(CODEX_AUTH_JSON_PATH, AgentRuntimeDefaults.CODEX_HOME),
                content = buildCodexAuthJson(apiKey),
                executorKey = "codex-agent-config-write",
            ),
            AgentConfigWrite(
                path = input.setupPath(CODEX_MODEL_CATALOG_JSON_PATH, AgentRuntimeDefaults.CODEX_HOME),
                content = buildCodexModelCatalogJson(
                    providerModels = providerModels,
                    provider = provider,
                ),
                executorKey = "codex-agent-config-write",
            ),
        )
    }

    override fun map(input: AgentProviderMappingInput): AgentProviderMapping {
        val provider = input.provider
        require(provider?.protocolType != "anthropic") {
            "Codex requires an OpenAI Responses-compatible endpoint; the current Provider is configured as Anthropic."
        }
        val headerBindings = provider?.let { buildAcpHeaderBindings(it.customHeaders) }
        val environment = if (provider == null) {
            mapOf("CODEX_HOME" to (input.home ?: AgentRuntimeDefaults.CODEX_HOME))
        } else {
            mapOf(
                "CODEX_HOME" to (input.home ?: AgentRuntimeDefaults.CODEX_HOME),
                "OPENAI_BASE_URL" to normalizeCodexBaseUrl(provider.baseUrl),
                "OPENAI_API_KEY" to provider.apiKey
            ) + headerBindings?.environment.orEmpty()
        }
        return AgentProviderMapping(
            environment = environment,
            codexModel = input.model?.trim()?.takeIf { it.isNotEmpty() },
            // Current Codex ACP (1.1.x) removed the legacy Chat Completions
            // wire and rejects `wire_api = "chat"` during every request.
            // The shared Provider may still use Chat Completions for the app
            // and other agents, but Codex must receive its official Responses
            // transport setting.
            codexWireApi = provider?.let { OpenAiWireApi.RESPONSES },
            codexBaseUrl = provider?.baseUrl?.let(::normalizeCodexBaseUrl),
            codexEnvHttpHeaders = headerBindings?.envHttpHeaders.orEmpty(),
            // Without a Provider the file belongs to the user; only the limit is written.
            launchConfigPath = input.setupPath(CODEX_CONFIG_TOML_PATH, AgentRuntimeDefaults.CODEX_HOME)
                .takeIf { provider == null && input.contextLimit != null },
            launchConfigExecutorKey = "codex-agent-config-read"
                .takeIf { provider == null && input.contextLimit != null },
        )
    }

    override fun launchConfigWrites(
        input: AgentProviderMappingInput,
        mapping: AgentProviderMapping,
        providerModels: List<ProviderModelOption>,
        existingConfig: String,
    ): List<AgentConfigWrite> {
        val provider = input.provider ?: return listOfNotNull(input.contextLimit?.let { limit ->
            AgentConfigWrite(
                path = input.setupPath(CODEX_CONFIG_TOML_PATH, AgentRuntimeDefaults.CODEX_HOME),
                content = withCodexContextLimit(existingConfig, limit),
                executorKey = "codex-agent-config-write",
            )
        })
        val model = mapping.codexModel ?: return emptyList()
        return buildList {
            add(AgentConfigWrite(
                path = input.setupPath(CODEX_CONFIG_TOML_PATH, AgentRuntimeDefaults.CODEX_HOME),
                content = buildCodexConfigToml(
                    baseUrl = mapping.codexBaseUrl ?: provider.baseUrl,
                    model = model,
                    wireApi = mapping.codexWireApi ?: OpenAiWireApi.RESPONSES,
                    modelCatalogPath = input.setupPath(CODEX_MODEL_CATALOG_JSON_PATH, AgentRuntimeDefaults.CODEX_HOME),
                    envHttpHeaders = mapping.codexEnvHttpHeaders,
                    authentication = provider.authentication,
                ),
                executorKey = "codex-agent-config-write",
            ))
            // env_key bypasses any earlier auth.json without deleting a user's
            // existing login. A process grant must never be persisted there.
            if (!provider.isHostManaged) add(AgentConfigWrite(
                path = input.setupPath(CODEX_AUTH_JSON_PATH, AgentRuntimeDefaults.CODEX_HOME),
                content = buildCodexAuthJson(provider.apiKey),
                executorKey = "codex-agent-config-write",
            ))
            add(AgentConfigWrite(
                path = input.setupPath(CODEX_MODEL_CATALOG_JSON_PATH, AgentRuntimeDefaults.CODEX_HOME),
                content = buildCodexModelCatalogJson(
                    providerModels = providerModels,
                    provider = provider,
                ),
                executorKey = "codex-agent-config-write",
            ))
        }
    }
}

internal const val CLAUDE_HOME = "/root/.claude"

internal object ClaudeCodeConfigAdapter : AgentConfigAdapter {
    /**
     * The shared Provider's catalog would restrict a signed-in account to that
     * Provider's models. Null when settings.json holds no catalog.
     */
    fun withoutModelCatalog(input: AgentProviderMappingInput, settingsJson: String): AgentConfigWrite? {
        if (settingsJson.isBlank()) return null
        val settings = JsonParser.parseString(settingsJson).asJsonObject
        settings.remove("availableModels") ?: return null
        return AgentConfigWrite(
            settingsPath(input), settings.toString(), "claude-model-catalog-write",
        )
    }

    fun settingsPath(input: AgentProviderMappingInput): String =
        input.setupPath(CLAUDE_SETTINGS_CONFIG_PATH, CLAUDE_HOME)

    override fun launchConfigWrites(
        input: AgentProviderMappingInput,
        mapping: AgentProviderMapping,
        providerModels: List<ProviderModelOption>,
        existingConfig: String,
    ): List<AgentConfigWrite> {
        if (input.provider == null) return emptyList()
        val model = input.model ?: return emptyList()
        val settings = if (existingConfig.isBlank()) com.google.gson.JsonObject()
            else JsonParser.parseString(existingConfig).asJsonObject
        settings.add("availableModels", com.google.gson.Gson().toJsonTree(
            (providerModels.map { it.id } + model).filter { it.isNotBlank() }.distinct(),
        ))
        return listOf(AgentConfigWrite(
            input.setupPath(CLAUDE_SETTINGS_CONFIG_PATH, CLAUDE_HOME), settings.toString(), "claude-model-catalog-write",
        ))
    }

    override suspend fun readConfig(
        input: AgentProviderMappingInput,
        access: AgentConfigFileAccess,
    ): Map<String, Any?> = linkedMapOf(
        "agentId" to input.agentId,
        "kind" to "json",
        "path" to input.setupPath(CLAUDE_SETTINGS_JSON_DISPLAY_PATH, "~/.claude"),
        "content" to access.read(
            input.setupPath(CLAUDE_SETTINGS_CONFIG_PATH, CLAUDE_HOME),
            "agent-config-read-${input.agentId}",
        ).ifBlank { DEFAULT_EMPTY_JSON_FILE },
    )

    override suspend fun settingConfigWrites(
        input: AgentProviderMappingInput,
        edit: AgentConfigSettingEdit,
        access: AgentConfigFileAccess,
    ): List<AgentConfigWrite> {
        val path = settingsPath(input)
        val existing = access.read(path, "agent-config-read-${input.agentId}")
        return listOf(AgentConfigWrite(
            path, withJsonSetting(existing, edit, "settings.json"), "agent-config-write-${input.agentId}",
        ))
    }

    override fun map(input: AgentProviderMappingInput): AgentProviderMapping {
        val setupEnvironment = input.home?.let { mapOf("CLAUDE_CONFIG_DIR" to it) }.orEmpty()
        val limitEnvironment = buildMap {
            input.contextLimit?.let { limit ->
                // The first value sizes a gateway model id Claude does not know,
                // the second one (minimum 100000) also applies to known models.
                put("CLAUDE_CODE_MAX_CONTEXT_TOKENS", limit.toString())
                if (limit >= 100_000) put("CLAUDE_CODE_AUTO_COMPACT_WINDOW", limit.toString())
            }
        }
        val provider = input.provider
            ?: return AgentProviderMapping(environment = setupEnvironment + limitEnvironment)
        val model = input.model?.trim()?.takeIf { it.isNotEmpty() }
        val anthropicBaseUrl = normalizeClaudeCodeBaseUrl(provider.baseUrl)
        val customHeaders = provider.customHeaders
            .entries
            .joinToString("\n") { (name, value) -> "$name: $value" }
        // A shared gateway may expose Messages alongside its configured OpenAI
        // route. Pass the selected credentials/model to Claude; the actual
        // request owns compatibility errors, not the Provider's protocol label.
        return AgentProviderMapping(
            launchConfigPath = input.setupPath(CLAUDE_SETTINGS_CONFIG_PATH, CLAUDE_HOME),
            launchConfigExecutorKey = "claude-model-catalog-read",
            environment = buildMap {
                putAll(setupEnvironment)
                put("ANTHROPIC_BASE_URL", anthropicBaseUrl)
                put("ANTHROPIC_API_KEY", provider.apiKey)
                put("ANTHROPIC_AUTH_TOKEN", provider.apiKey)
                if (customHeaders.isNotBlank()) {
                    put("ANTHROPIC_CUSTOM_HEADERS", customHeaders)
                }
                if (model != null) {
                    // Official Claude Code model override. Without this the
                    // CLI falls back to claude-opus and a shared gateway can
                    // reject the request before it reaches the model.
                    put("ANTHROPIC_MODEL", model)
                    put("ANTHROPIC_SMALL_FAST_MODEL", model)
                }
                putAll(limitEnvironment)
            }
        )
    }

    override fun directConfigWrites(
        input: AgentProviderMappingInput,
        args: Map<String, Any?>,
        providerModels: List<ProviderModelOption>,
    ): List<AgentConfigWrite> {
        val content = args.agentConfigStringValuePreservingWhitespace("content")
            ?.ifBlank { DEFAULT_EMPTY_JSON_FILE }
            ?: throw IllegalArgumentException("settings.json content is required.")
        runCatching {
            require(JsonParser.parseString(content).isJsonObject)
        }.getOrElse {
            throw IllegalArgumentException(
                "Claude Code settings.json must contain a valid JSON object.",
                it,
            )
        }
        return listOf(
            AgentConfigWrite(
                path = input.setupPath(CLAUDE_SETTINGS_CONFIG_PATH, CLAUDE_HOME),
                content = content,
                executorKey = "agent-config-write-${input.agentId}",
            ),
        )
    }
}

private fun isAnthropicCompatibleBaseUrl(value: String): Boolean {
    return value.endsWith("/anthropic", ignoreCase = true) ||
        value.endsWith("/apps/anthropic", ignoreCase = true)
}

internal object KimiCodeConfigAdapter : AgentConfigAdapter {
    override fun launchConfigWrites(
        input: AgentProviderMappingInput,
        mapping: AgentProviderMapping,
        providerModels: List<ProviderModelOption>,
        existingConfig: String,
    ): List<AgentConfigWrite> {
        val provider = input.provider ?: return emptyList()
        val model = input.model ?: return emptyList()
        return buildKimiCodeManagedFiles(provider, model, providerModels = providerModels).map { (path, content) ->
            AgentConfigWrite(input.setupPath(path, KIMI_CODE_HOME), content, "kimi-agent-config-write")
        }
    }

    override fun map(input: AgentProviderMappingInput): AgentProviderMapping =
        AgentProviderMapping(environment = kimiCodeBaseEnvironment() +
            input.home?.let { mapOf("KIMI_CODE_HOME" to it) }.orEmpty() +
            if (input.provider?.isHostManaged == true) {
                mapOf("OPENAI_API_KEY" to input.provider.apiKey)
            } else emptyMap())

}

internal object OpenCodeConfigAdapter : AgentConfigAdapter {
    override suspend fun readConfig(
        input: AgentProviderMappingInput,
        access: AgentConfigFileAccess,
    ): Map<String, Any?> = linkedMapOf(
        "agentId" to input.agentId,
        "kind" to "jsonc",
        "path" to input.setupPath(OPENCODE_CONFIG_JSON_DISPLAY_PATH, "~"),
        "content" to access.read(
            input.setupPath(OPENCODE_CONFIG_PATH, "/root"),
            "agent-config-read-${input.agentId}",
        ).ifBlank { DEFAULT_EMPTY_JSON_FILE },
    )

    override fun map(input: AgentProviderMappingInput): AgentProviderMapping {
        // OpenCode resolves config, login and state through the XDG base directories.
        val setupEnvironment = input.home?.let {
            mapOf(
                "XDG_CONFIG_HOME" to "$it/.config",
                "XDG_DATA_HOME" to "$it/.local/share",
                "XDG_STATE_HOME" to "$it/.local/state",
            )
        }.orEmpty()
        val provider = input.provider ?: return AgentProviderMapping(environment = setupEnvironment)
        val model = input.model?.trim()?.takeIf { it.isNotEmpty() }
        val headerBindings = buildAcpHeaderBindings(provider.customHeaders)
        return AgentProviderMapping(
            environment = mapOf(
                "OPENAI_BASE_URL" to normalizeOpenCodeBaseUrl(provider.baseUrl),
                "OPENAI_API_KEY" to provider.apiKey
            ) + headerBindings.environment + setupEnvironment,
            openCodeModel = model?.let { "$OPEN_CODE_PROVIDER_ID/$it" },
            openCodeBaseUrl = normalizeOpenCodeBaseUrl(provider.baseUrl),
            launchConfigPath = input.setupPath(OPENCODE_CONFIG_PATH, "/root"),
            launchConfigExecutorKey = "opencode-agent-config-read",
        )
    }

    override fun launchConfigWrites(
        input: AgentProviderMappingInput,
        mapping: AgentProviderMapping,
        providerModels: List<ProviderModelOption>,
        existingConfig: String,
    ): List<AgentConfigWrite> {
        val provider = input.provider ?: return emptyList()
        val model = mapping.openCodeModel ?: return emptyList()
        return listOf(
            AgentConfigWrite(
                path = input.setupPath(OPENCODE_CONFIG_PATH, "/root"),
                content = buildOpenCodeConfigJson(
                    model = model,
                    baseUrl = mapping.openCodeBaseUrl ?: provider.baseUrl,
                    existingConfigJson = existingConfig,
                    customHeaders = provider.customHeaders,
                    providerModels = providerModels,
                    protocolType = provider.protocolType,
                    wireApi = provider.wireApi,
                ).let { config ->
                    if (provider.isHostManaged) configureHostManagedOpenCode(config) else config
                },
                executorKey = "opencode-agent-config-write",
            )
        )
    }

    override fun directConfigWrites(
        input: AgentProviderMappingInput,
        args: Map<String, Any?>,
        providerModels: List<ProviderModelOption>,
    ): List<AgentConfigWrite> {
        val content = args.agentConfigStringValuePreservingWhitespace("content")
            ?.ifBlank { DEFAULT_EMPTY_JSON_FILE }
            ?: throw IllegalArgumentException("opencode.json content is required.")
        requireJsonObjectLike(content, "opencode.json")
        return listOf(
            AgentConfigWrite(
                path = input.setupPath(OPENCODE_CONFIG_PATH, "/root"),
                content = content,
                executorKey = "agent-config-write-${input.agentId}",
            ),
        )
    }
}

private fun Map<String, Any?>.agentConfigStringValue(key: String): String? =
    this[key]?.toString()?.trim()?.takeIf { it.isNotEmpty() }

private fun Map<String, Any?>.agentConfigStringValuePreservingWhitespace(key: String): String? =
    this[key]?.toString()

private fun requireJsonObjectLike(content: String, name: String) {
    val trimmed = content.trim()
    require(trimmed.startsWith("{") && trimmed.endsWith("}")) {
        "$name must contain a JSON object."
    }
}

/** Sets Codex's top-level context window and keeps every other line of the user's file. */
internal fun withCodexContextLimit(toml: String, limit: Int): String {
    val lines = toml.lines()
    val firstTable = lines.indexOfFirst { it.trimStart().startsWith("[") }.takeIf { it >= 0 } ?: lines.size
    val ownKey = Regex("""\s*model_context_window\s*=.*""")
    val kept = lines.filterIndexed { index, line -> index >= firstTable || !ownKey.matches(line) }
    return "model_context_window = $limit\n" + kept.joinToString("\n")
}

internal fun buildCodexConfigToml(
    baseUrl: String,
    model: String,
    wireApi: String = OpenAiWireApi.RESPONSES,
    modelCatalogPath: String? = null,
    envHttpHeaders: Map<String, String> = emptyMap(),
    authentication: AgentProviderAuthentication = AgentProviderAuthentication.API_KEY,
): String {
    val hostManaged = authentication == AgentProviderAuthentication.HOST_MANAGED
    require(!hostManaged || OpenAiWireApi.isResponses(wireApi)) {
        "Host-managed Codex Provider requires Responses."
    }
    val codexWireApi = if (OpenAiWireApi.isResponses(wireApi)) {
        OpenAiWireApi.RESPONSES
    } else {
        "chat"
    }
    val lines = mutableListOf(
        "model_provider = \"omnimind\"",
        "model = ${tomlString(model.trim())}",
        "disable_response_storage = true",
        modelCatalogPath?.trim()?.takeIf { it.isNotEmpty() }
            ?.let { "model_catalog_json = ${tomlString(it)}" }
            .orEmpty(),
        "",
        "[model_providers.omnimind]",
        "name = \"omnimind\"",
        "base_url = ${tomlString(baseUrl.trim())}",
        "wire_api = \"$codexWireApi\"",
        "requires_openai_auth = ${!hostManaged}",
    )
    if (hostManaged) {
        lines += "env_key = \"OPENAI_API_KEY\""
        lines += "supports_websockets = false"
    }
    lines += envHttpHeaders.takeIf { it.isNotEmpty() }?.let { headers ->
            "env_http_headers = { " + headers.entries.joinToString(", ") {
                "${tomlString(it.key)} = ${tomlString(it.value)}"
            } + " }"
        }.orEmpty()
    return lines.joinToString(separator = "\n", postfix = "\n")
}

/** Keep the managed route stateless while retaining unrelated user settings. */
private fun configureHostManagedOpenCode(config: String): String {
    val root = JsonParser.parseString(config).asJsonObject
    val provider = root.getAsJsonObject("providers").getAsJsonObject(OPEN_CODE_PROVIDER_ID)
    fun statelessRequest(parent: com.google.gson.JsonObject) {
        for (key in listOf("settings", "body")) {
            parent.getAsJsonObject(key)?.apply {
                remove("store")
                remove("previousResponseId")
                remove("previous_response_id")
            }
        }
        parent.objectOrCreate("body").addProperty("store", false)
    }
    statelessRequest(provider)
    provider.getAsJsonObject("models").entrySet().forEach { (_, entry) ->
        if (entry.isJsonObject) {
            val model = entry.asJsonObject
            statelessRequest(model)
            model.getAsJsonArray("variants")?.forEach { variant ->
                if (variant.isJsonObject) statelessRequest(variant.asJsonObject)
            }
        }
    }
    return com.google.gson.GsonBuilder().setPrettyPrinting().create().toJson(root) + "\n"
}
