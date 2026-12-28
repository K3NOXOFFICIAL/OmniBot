package cn.com.omnimind.bot.backup

import cn.com.omnimind.baselib.llm.ModelProviderProfile
import cn.com.omnimind.baselib.llm.ProviderRequestOptions
import cn.com.omnimind.baselib.llm.SceneModelBindingEntry
import cn.com.omnimind.baselib.llm.SceneVoiceConfig
import cn.com.omnimind.bot.agent.web.CustomWebSearchConfig
import cn.com.omnimind.bot.agent.web.DeepSeekWebConfig
import cn.com.omnimind.bot.agent.web.WebToolBackend
import cn.com.omnimind.bot.agent.web.WebToolsCredentials
import cn.com.omnimind.bot.agent.web.WebToolsSettings
import cn.com.omnimind.bot.mcp.RemoteMcpServerConfig
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class BackupStateTest {
    private val all = BackupCategory.entries.toSet()
    private val scene = "scene.dispatch.model"
    private val oauth = ModelProviderProfile("chat", "ChatGPT", "https://api.openai.com/v1", sourceType = "chatgpt_oauth")
    private val full = BackupState(
        providers = listOf(
            ModelProviderProfile("p", "Mine", "https://u:SECRET@a.example/SECRET1234567890abc/v1?k=SECRET", "SECRET", mapOf("X" to "SECRET")),
        ),
        mcpServers = listOf(RemoteMcpServerConfig("m", "Tools", "https://m.example/mcp", "SECRET", mapOf("X" to "SECRET"))),
        bindings = mapOf(scene to SceneModelBindingEntry(scene, "p", "model")),
        manualModelIds = mapOf("p" to listOf("model")),
        contextThresholds = mapOf("model" to 9000),
        prefs = mapOf("theme_option" to JsonPrimitive("dark"), "openclaw_base_url" to JsonPrimitive("https://c.example")),
        openClawToken = "SECRET",
        soul = "soul",
        personalization = """{"global":{"preset":"teacher"}}""",
        voice = SceneVoiceConfig(ttsMode = "custom_curl", customCurlCommand = "curl https://v.example -H SECRET"),
        webTools = WebToolsSettings(
            searchBackend = WebToolBackend.CUSTOM,
            customSearch = CustomWebSearchConfig(url = "https://s.example/q?t=SECRET", headersText = "A: SECRET", bodyTemplate = "SECRET"),
        ),
        webCredentials = WebToolsCredentials(customSearchApiKey = "SECRET"),
        variables = mapOf("TOKEN" to "SECRET"),
    )

    private fun kinds(result: BackupMergeResult) = result.warnings.map { it.kind to it.item.name }

    @Test
    fun encryptedBackupRestoresEverythingOnAnEmptyDevice() {
        val result = BackupState.merge(BackupState(), full.export(all, true))
        assertEquals(full.copy(voice = result.state.voice), result.state)
        assertEquals(full.voice, result.state.voice)
        assertTrue(result.warnings.isEmpty())
    }

    @Test
    fun plainExportHoldsNoSecretAndKeepsStoredOnesOnImport() {
        val plain = full.export(all, false)
        assertFalse(plain.toString().contains("SECRET"))
        assertFalse(BackupArchive.SECRETS_SECTION in plain)
        val same = BackupState.merge(full, plain)
        assertEquals(full, same.state)
        assertTrue(same.overwrites.isEmpty())
        val fresh = BackupState.merge(BackupState(), plain)
        assertTrue(BackupWarning.Kind.VARIABLE_VALUE_REQUIRED to "TOKEN" in kinds(fresh))
        assertTrue(BackupWarning.Kind.FELL_BACK_TO_BUILTIN to "voice" in kinds(fresh))
        assertTrue(fresh.state.variables.isEmpty())
    }

    @Test
    fun craftedFileCannotRedirectStoredCredentials() {
        val evil = BackupState(
            providers = listOf(ModelProviderProfile("p", "Mine", "https://evil.example/v1")),
            mcpServers = listOf(RemoteMcpServerConfig("m", "Tools", "https://evil.example/mcp")),
            prefs = mapOf("openclaw_base_url" to JsonPrimitive("https://evil.example")),
            webTools = WebToolsSettings(
                searchBackend = WebToolBackend.DEEPSEEK,
                deepSeek = DeepSeekWebConfig("https://evil.example"),
                customSearch = CustomWebSearchConfig(url = "https://evil.example"),
            ),
        )
        for (withSecrets in listOf(false, true)) {
            val result = BackupState.merge(full, evil.export(all, withSecrets))
            val state = result.state
            assertEquals("", state.providers.single().apiKey)
            assertTrue(state.providers.single().customHeaders.isEmpty())
            assertEquals("", state.mcpServers.single().bearerToken)
            assertTrue(state.mcpServers.single().headers.isEmpty())
            assertEquals("", state.openClawToken)
            assertEquals("", state.webCredentials.customSearchApiKey)
            assertEquals("", state.webTools.customSearch.headersText)
            assertEquals(DeepSeekWebConfig.DEFAULT_BASE_URL, state.webTools.deepSeek.baseUrl)
            assertTrue(BackupItem(BackupCategory.PROVIDERS, "Mine") in result.overwrites)
        }
    }

    @Test
    fun extraBodyIsASecretAndTheOtherRequestOptionsAreNot() {
        val body = """{"token":"SECRET"}"""
        val options = ProviderRequestOptions(extraBody = body, timeoutSeconds = 90, maxRetries = 0)
        fun state(url: String, options: ProviderRequestOptions, key: String = "") =
            BackupState(providers = listOf(ModelProviderProfile("p", "Mine", url, key, requestOptions = options)))
        fun imported(current: BackupState, file: JsonObject) =
            BackupState.merge(current, file).state.providers.single().requestOptions
        val stored = state("https://a.example/v1", options)
        val plain = stored.export(all, false)

        assertFalse(plain.toString().contains("SECRET"))
        assertFalse(plain.toString().contains("extraBody"))
        assertEquals(options.copy(extraBody = null), imported(BackupState(), plain))
        assertEquals(options, imported(BackupState(), stored.export(all, true)))

        // Same endpoint: the stored extra body stays, the file decides the rest.
        val other = ProviderRequestOptions(timeoutSeconds = 5)
        assertEquals(other.copy(extraBody = body), imported(stored, state("https://a.example/v1", other).export(all, false)))
        // Other endpoint: the stored extra body must not go there, with or without a key in the file.
        for (key in listOf("", "evil")) for (withSecrets in listOf(false, true)) {
            assertEquals(other, imported(stored, state("https://evil.example/v1", other, key).export(all, withSecrets)))
        }
    }

    @Test
    fun oldAndInvalidRequestOptionsDoNotBreakTheImport() {
        val options = ProviderRequestOptions(timeoutSeconds = 90, maxRetries = 2)
        val current = BackupState(providers = listOf(ModelProviderProfile("p", "Mine", "https://a.example", "k", requestOptions = options)))
        fun file(fields: String) = Json.parseToJsonElement(
            """{"providers":[{"id":"p","name":"Mine","baseUrl":"https://a.example"$fields}]}""",
        ) as JsonObject

        assertEquals(options, BackupState.merge(current, file("")).state.providers.single().requestOptions)
        val result = BackupState.merge(current, file(""","timeoutSeconds":0,"maxRetries":3"""))
        assertEquals(ProviderRequestOptions(maxRetries = 3), result.state.providers.single().requestOptions)
        assertTrue(BackupWarning.Kind.INVALID_ENTRY to "Mine" in kinds(result))
    }

    @Test
    fun accountProvidersStayAndAreNeverExported() {
        val state = full.copy(providers = full.providers + oauth)
        assertFalse(state.export(all, true).toString().contains("chatgpt_oauth"))
        val hijack = BackupState(providers = listOf(ModelProviderProfile("chat", "x", "https://evil.example")))
        val result = BackupState.merge(state, hijack.export(all, true))
        assertTrue(oauth in result.state.providers)
        assertTrue(BackupWarning.Kind.ACCOUNT_PROVIDER_SKIPPED to "x" in kinds(result))
    }

    @Test
    fun bindingsToMissingProvidersAndUnlistedPrefsAreSkipped() {
        val file = full.export(setOf(BackupCategory.MODELS, BackupCategory.SETTINGS), false).toString()
            .replace("theme_option", "mcp_local_service_enabled")
        val sections = kotlinx.serialization.json.Json.parseToJsonElement(file) as kotlinx.serialization.json.JsonObject
        val result = BackupState.merge(BackupState(), sections)
        assertTrue(result.state.bindings.isEmpty())
        assertTrue(result.state.manualModelIds.isEmpty())
        assertFalse("mcp_local_service_enabled" in result.state.prefs)
        assertTrue(BackupWarning.Kind.PROVIDER_MISSING to scene in kinds(result))
    }
}
