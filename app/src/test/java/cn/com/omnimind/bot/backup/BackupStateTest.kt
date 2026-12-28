package cn.com.omnimind.bot.backup

import cn.com.omnimind.baselib.llm.ModelProviderProfile
import cn.com.omnimind.baselib.llm.SceneModelBindingEntry
import cn.com.omnimind.baselib.llm.SceneVoiceConfig
import cn.com.omnimind.bot.agent.web.CustomWebSearchConfig
import cn.com.omnimind.bot.agent.web.DeepSeekWebConfig
import cn.com.omnimind.bot.agent.web.WebToolBackend
import cn.com.omnimind.bot.agent.web.WebToolsCredentials
import cn.com.omnimind.bot.agent.web.WebToolsSettings
import cn.com.omnimind.bot.mcp.RemoteMcpServerConfig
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
