package cn.com.omnimind.bot.backup

import cn.com.omnimind.baselib.llm.ModelProviderProfile
import cn.com.omnimind.baselib.llm.OfficialProviderRegistry
import cn.com.omnimind.baselib.llm.ProviderRequestOptions
import cn.com.omnimind.baselib.llm.SceneVoiceConfig
import cn.com.omnimind.bot.agent.web.WebToolBackend
import cn.com.omnimind.bot.agent.web.WebToolsSettings
import cn.com.omnimind.bot.agent.web.WebToolsValidationException
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.JsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class BackupStoreTest {
    private val log = mutableListOf<String>()

    /** Stores one text; a failing write first damages the store, as a partial write does. */
    private inner class FakePart(
        val name: String,
        val get: (BackupState) -> String,
        val set: (BackupState, String) -> BackupState,
        var stored: String = "old",
        val fails: (String) -> Throwable? = { null },
        val warnings: List<BackupWarning> = emptyList(),
        val readable: Boolean = true,
    ) : BackupPart {
        override fun read(state: BackupState): BackupState {
            check(readable) { "unreadable" }
            return set(state, stored)
        }

        override fun value(state: BackupState): Any = get(state)

        override suspend fun write(from: BackupState, to: BackupState): List<BackupWarning> {
            log += "$name=${get(to)}"
            stored = "damaged"
            fails(get(to))?.let { throw it }
            stored = get(to)
            return warnings
        }
    }

    private fun soul(fails: (String) -> Throwable? = { null }, warnings: List<BackupWarning> = emptyList()) =
        FakePart("soul", { it.soul }, { state, value -> state.copy(soul = value) }, fails = fails, warnings = warnings)

    private fun chat(fails: (String) -> Throwable? = { null }, readable: Boolean = true) =
        FakePart("chat", { it.chatPrompt }, { state, value -> state.copy(chatPrompt = value) }, fails = fails, readable = readable)

    private fun token() = FakePart("token", { it.openClawToken }, { state, value -> state.copy(openClawToken = value) })

    private val next = BackupState(soul = "new", chatPrompt = "new", openClawToken = "new")

    private fun failure(parts: List<BackupPart>): Throwable =
        assertThrows(Throwable::class.java) { runBlocking { BackupTransaction(parts).write(next) } }

    @Test
    fun `a failed write restores the attempted parts and rethrows`() {
        val cause = IllegalStateException("disk")
        val parts = listOf(soul(), chat(fails = { if (it == "new") cause else null }), token())

        assertSame(cause, failure(parts))

        assertEquals(listOf("old", "old", "old"), parts.map { it.stored })
        assertEquals(listOf("soul=new", "chat=new", "soul=old", "chat=old"), log)
        assertEquals(0, cause.suppressed.size)
    }

    @Test
    fun `a failed rollback step does not stop the others and is reported`() {
        val cause = IllegalStateException("disk")
        val rollback = IllegalStateException("rollback")
        val parts = listOf(soul(fails = { if (it == "old") rollback else null }), chat(fails = { if (it == "new") cause else null }))

        assertSame(cause, failure(parts))

        assertEquals("old", parts[1].stored)
        assertEquals(listOf(rollback), cause.suppressed.toList())
    }

    @Test
    fun `nothing is written when the old state cannot be read`() {
        assertEquals("unreadable", failure(listOf(soul(), chat(readable = false))).message)
        assertTrue(log.isEmpty())
    }

    @Test
    fun `equal parts are not written and warnings are returned`() {
        val warning = BackupWarning(BackupWarning.Kind.FELL_BACK_TO_BUILTIN, BackupItem(BackupCategory.SETTINGS, "x"))
        val parts = listOf(soul(warnings = listOf(warning)), chat())

        val warnings = runBlocking { BackupTransaction(parts).write(next.copy(chatPrompt = "old")) }

        assertEquals(listOf(warning), warnings)
        assertEquals(listOf("soul=new"), log)
    }

    @Test
    fun `account providers stay and only absent official providers are marked as deleted`() {
        val oauth = ModelProviderProfile("chat", "ChatGPT", sourceType = "chatgpt_oauth")
        val official = OfficialProviderRegistry.officialProfiles()
        val own = ModelProviderProfile("p", "Mine")

        val wanted = providersToStore(listOf(oauth, own), official.drop(1))

        assertEquals(official.drop(1) + oauth, wanted)
        assertEquals(setOf(official.first().id), deletedOfficialIds(wanted))
    }

    @Test
    fun `a provider that the store changed is a failure`() {
        val wanted = ModelProviderProfile("p", "Mine", "https://a.example/v1", "key", mapOf("X-A" to "b"))
        fun rejected(vararg stored: ModelProviderProfile) =
            assertThrows(IllegalStateException::class.java) { checkStoredProviders(listOf(wanted), stored.toList()) }

        checkStoredProviders(listOf(wanted), listOf(wanted.copy(revision = 4)))
        rejected()
        rejected(wanted.copy(name = "Provider 1"))
        rejected(wanted.copy(baseUrl = "", apiKey = "", customHeaders = emptyMap()))
        rejected(wanted.copy(apiKey = ""))
        rejected(wanted.copy(requestOptions = ProviderRequestOptions(timeoutSeconds = 5)))
        rejected(wanted, ModelProviderProfile("profile-2", "Mine"))
    }

    @Test
    fun `flutter values survive a round trip and only changes are written`() {
        val state = BackupState(
            manualModelIds = mapOf("p" to listOf("m\"1")), hiddenModelIds = mapOf("p" to listOf("h")),
            contextThresholds = mapOf("m" to 9000), openClawToken = "t",
            prefs = mapOf("theme_option" to JsonPrimitive("dark"), "openclaw_enabled" to JsonPrimitive(true)),
        )
        val stored = FlutterPrefs.encode(state)

        assertEquals(true, stored["openclaw_enabled"])
        assertEquals(state, FlutterPrefs.decode(BackupState()) { stored[it] })
        assertEquals(
            mapOf("theme_option" to "light", "openclaw_token" to null),
            FlutterPrefs.changes(
                stored,
                FlutterPrefs.encode(state.copy(openClawToken = "", prefs = state.prefs + ("theme_option" to JsonPrimitive("light")))),
            ),
        )
    }

    @Test
    fun `only the refused web backend falls back to the built-in one`() {
        val settings = WebToolsSettings(searchBackend = WebToolBackend.CUSTOM, fetchBackend = WebToolBackend.DEEPSEEK)
        var saved: WebToolsSettings? = null

        val warnings = saveWebTools(settings) {
            if (it.fetchBackend == WebToolBackend.DEEPSEEK) throw WebToolsValidationException("key")
            saved = it
        }

        assertEquals(settings.copy(fetchBackend = WebToolBackend.BUILTIN), saved)
        assertEquals(listOf("webFetch"), warnings.map { it.item.name })
        assertThrows(IllegalStateException::class.java) { saveWebTools(settings) { error("disk") } }
    }

    @Test
    fun `an insecure voice command keeps the old one unused`() {
        val old = SceneVoiceConfig(customCurlCommand = "old")
        var saved: SceneVoiceConfig? = null

        val warnings = saveVoice(old, SceneVoiceConfig(voiceId = "v", ttsMode = "custom_curl", customCurlCommand = "bad")) {
            require(it.customCurlCommand != "bad")
            saved = it
        }

        assertEquals(SceneVoiceConfig(voiceId = "v", ttsMode = "builtin", customCurlCommand = "old"), saved)
        assertEquals(BackupWarning.Kind.FELL_BACK_TO_BUILTIN, warnings.single().kind)
    }
}
