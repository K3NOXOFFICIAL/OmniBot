package cn.com.omnimind.bot.agent

import cn.com.omnimind.baselib.llm.SceneVoiceConfig
import cn.com.omnimind.baselib.i18n.AppLocaleManager
import cn.com.omnimind.baselib.llm.SceneVoiceConfigStore
import cn.com.omnimind.bot.plugin.official.OmniLinkAgentTools
import cn.com.omnimind.bot.voice.PlatformSpeechProtocol
import cn.com.omnimind.bot.voice.SceneVoiceTtsProtocol
import cn.com.omnimind.bot.workspace.PublicStorageAccess
import cn.com.omnimind.bot.workspace.WorkspaceStorageAccess
import java.io.File
import cn.com.omnimind.baselib.privileged.PrivilegedProvider
import cn.com.omnimind.baselib.shizuku.ShizukuBackend
import cn.com.omnimind.bot.agent.runtime.NaLocalTime
import cn.com.omnimind.bot.agent.runtime.naCloudPublicError
import cn.com.omnimind.bot.agent.runtime.naRuntimeFailureKinds
import cn.com.omnimind.bot.agent.runtime.naRuntimeFailureMessage
import cn.com.omnimind.bot.agent.runtime.acpEventBridgeTestContext
import cn.com.omnimind.bot.agent.runtime.xiaowanEmptyReplyFallbackText
import cn.com.omnimind.bot.agent.runtime.xiaowanImplementation
import cn.com.omnimind.bot.agent.runtime.xiaowanPermissionOptions
import cn.com.omnimind.bot.agent.web.WebPageContent
import cn.com.omnimind.bot.agent.web.WebPageDocument
import cn.com.omnimind.bot.agent.web.WebHttpTransport
import cn.com.omnimind.bot.mcp.WebChatPhase
import cn.com.omnimind.bot.mcp.WebChatProgress
import cn.com.omnimind.bot.mcp.webChatStatusPage
import cn.com.omnimind.bot.media.PlatformMediaProtocol
import cn.com.omnimind.bot.terminal.EmbeddedTerminalInitCoordinator
import com.ai.assistance.operit.terminal.setup.EnvironmentSetupLogic
import java.net.SocketTimeoutException
import java.util.Locale
import javax.net.ssl.SSLHandshakeException
import kotlinx.serialization.json.JsonObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class EnglishLocaleTextTest {
    private val originalLocale = Locale.getDefault()
    private val han = Regex("\\p{IsHan}")

    @After
    fun restoreLocale() = Locale.setDefault(originalLocale)

    private fun texts(): List<String> = naRuntimeFailureKinds.map(::naRuntimeFailureMessage) + listOf(
        AgentAlarmReceiver.PRE_ALERT_CHANNEL_NAME,
        AgentAlarmRingingService.CHANNEL_NAME,
        AgentRuntimeErrorSupport.userFacingMessage(SocketTimeoutException("timeout")).orEmpty(),
        AgentRuntimeErrorSupport.userFacingMessage(SSLHandshakeException("bad cert")).orEmpty(),
    ) + listOf("error", "stage").flatMap {
        EmbeddedTerminalInitCoordinator.formatEmbeddedTerminalInitLogLines(it, listOf("x"))
    }

    private fun setupCloudAndMediaTexts() = listOf(
        EnvironmentSetupLogic.buildSetupScript(listOf("true"), listOf("nodejs")),
        webChatStatusPage(WebChatProgress(phase = WebChatPhase.FAILED)),
        naCloudPublicError(401, null),
        naCloudPublicError(500, null),
        runCatching { NaLocalTime.convert(mapOf("timezone" to "UTC")) }.exceptionOrNull()?.message.orEmpty(),
    ) + listOf(401, 403, 413, 429, 400, 500).map {
        runCatching { PlatformMediaProtocol.requireSuccessfulResponse(it, ByteArray(0)) }
            .exceptionOrNull()?.message.orEmpty()
    }

    @Test
    fun `English mode has no Chinese in setup cloud and media texts`() {
        Locale.setDefault(Locale.US)
        setupCloudAndMediaTexts().forEach {
            assertTrue(it.isNotBlank())
            assertFalse(it, han.containsMatchIn(it))
        }
        Locale.setDefault(Locale.SIMPLIFIED_CHINESE)
        setupCloudAndMediaTexts().forEach { assertTrue(it, han.containsMatchIn(it)) }
    }

    @Test
    fun `English mode has no Chinese in notification terminal and error texts`() {
        Locale.setDefault(Locale.US)
        texts().forEach { assertFalse(it, han.containsMatchIn(it)) }
    }

    @Test
    fun `Chinese mode keeps the Chinese texts`() {
        Locale.setDefault(Locale.SIMPLIFIED_CHINESE)
        assertTrue(naRuntimeFailureKinds.all { han.containsMatchIn(naRuntimeFailureMessage(it)) })
        assertEquals("闹钟提醒", AgentAlarmReceiver.PRE_ALERT_CHANNEL_NAME)
    }

    /** Every definition family that AgentToolRegistry sends, in the current app language. */
    private fun toolDefinitions(): List<JsonObject> =
        AgentToolDefinitions.staticTools() +
            AgentToolDefinitions.memoryTools() +
            AgentToolDefinitions.subagentTools() +
            ShizukuBackend.entries.flatMap { backend ->
                PrivilegedProvider.entries.flatMap { provider ->
                    listOf(
                        AgentToolDefinitions.androidPrivilegedActionTool(
                            visibleActions = listOf("diagnostics.getprop", "shell.exec"),
                            backend = backend,
                            provider = provider,
                        ),
                        AgentToolDefinitions.androidPrivilegedSessionStartTool(backend, provider = provider),
                        AgentToolDefinitions.androidPrivilegedSessionExecTool(backend, provider = provider),
                        AgentToolDefinitions.androidPrivilegedSessionReadTool(backend, provider = provider),
                        AgentToolDefinitions.androidPrivilegedSessionStopTool(backend, provider = provider),
                    )
                }
            }

    @Test
    fun `English mode tool definitions sent to the model have no Chinese`() {
        Locale.setDefault(Locale.US)
        val definitions = toolDefinitions().map { it.toString() }
        assertTrue(definitions.size > 30)
        val leaks = definitions.flatMap { definition ->
            Regex("[^\"]*\\p{IsHan}[^\"]*").findAll(definition).map { it.value }
        }.distinct()
        assertTrue(leaks.joinToString("\n"), leaks.isEmpty())
    }

    private fun toolErrors(): List<String> = listOf(
        runCatching { WebHttpTransport.validateUrl("") },
        runCatching { WebHttpTransport.validateUrl("ftp://example.com") },
        runCatching { BrowserUseRequest.fromJson(JsonObject(emptyMap())) },
    ).map { it.exceptionOrNull()?.message.orEmpty() } + AgentMusicPlaybackService.CHANNEL_NAME

    @Test
    fun `tool errors follow the app language`() {
        Locale.setDefault(Locale.US)
        toolErrors().forEach { assertTrue(it, it.isNotBlank() && !han.containsMatchIn(it)) }
        Locale.setDefault(Locale.SIMPLIFIED_CHINESE)
        toolErrors().forEach { assertTrue(it, han.containsMatchIn(it)) }
    }

    private fun promptTexts(): List<String> =
        OmniLinkAgentTools.definitions().map { it.displayName + it.description + it.parameters } +
            SubagentProfileRegistry.all().flatMap { listOf(it.displayName, it.systemPrompt) } +
            listOf(
                AgentAttachmentPromptSupport.buildUserMessageText("", listOf(mapOf("name" to "a.txt", "promptPath" to "/workspace/a.txt"))),
                AgentAttachmentPromptSupport.buildUserMessageText("", listOf(mapOf("name" to "a.txt"), mapOf("name" to "b.txt"))),
                ConversationTranscript.clipboard(listOf(mapOf("type" to 1, "user" to 1, "content" to mapOf("text" to "hi")))),
                WorkspaceStorageAccess.REQUIRED_PERMISSION_NAME,
                PlatformSpeechProtocol.buildInstructions(SceneVoiceConfig(stylePreset = SceneVoiceConfigStore.STYLE_LIVELY)),
                SceneVoiceTtsProtocol.composeStylePayload(SceneVoiceConfig(stylePreset = SceneVoiceConfigStore.STYLE_BEDTIME, customStyle = "slow")),
                runCatching { readAgentAttachmentBytes(File("/missing/a.txt")) }.exceptionOrNull()?.message.orEmpty(),
            )

    @Test
    fun `prompt attachment subagent and voice texts follow the app language`() {
        Locale.setDefault(Locale.US)
        promptTexts().forEach { assertTrue(it, it.isNotBlank() && !Regex("[\\p{IsHan}，。：；、（）]").containsMatchIn(it)) }
        assertEquals(listOf("workspace_storage"), workspacePermissionIds())
        Locale.setDefault(Locale.SIMPLIFIED_CHINESE)
        promptTexts().forEach { assertTrue(it, han.containsMatchIn(it)) }
        assertEquals(listOf("workspace_storage"), workspacePermissionIds())
    }

    private fun workspacePermissionIds() = resolveAgentPermissionIds(WorkspaceStorageAccess.requiredPermissionNames())

    private fun webPageErrors(): List<String> {
        val emoji = WebPageDocument(
            url = "https://example.com/",
            title = null,
            content = "A😀B",
            contentType = "text/plain",
            format = "text",
            links = emptyList(),
            truncated = false,
            truncationReasons = emptyList(),
        )
        return listOf(
            runCatching { WebPageContent.extract("x", "application/octet-stream", "https://example.com/") },
            runCatching { WebPageContent.page(emoji, offsetChars = -1) },
            runCatching { WebPageContent.page(emoji, offsetChars = 2) },
            runCatching { WebPageContent.page(emoji, offsetChars = 1, maxChars = 1) },
        ).map { it.exceptionOrNull()?.message.orEmpty() }
    }

    private fun replyPermissionAndNotificationTexts(): List<String> =
        xiaowanPermissionOptions().map { it.getValue("name") } +
            listOf(
                xiaowanImplementation().title.orEmpty(),
                xiaowanEmptyReplyFallbackText(acpEventBridgeTestContext(AppLocaleManager.currentPromptLocale())),
                AgentAlarmReceiver.CLOSE_ACTION_TITLE,
                AgentAlarmReceiver.displayTitle(null),
                AgentAlarmReceiver.displayTitle(" "),
                AgentAlarmReceiver.displayTitle("提醒"),
                AgentMusicPlaybackService.PAUSE_ACTION_TITLE,
                AgentMusicPlaybackService.RESUME_ACTION_TITLE,
                browserPageLoadFailedMessage,
                PublicStorageAccess.REQUIRED_PERMISSION_NAME,
            ) + webPageErrors()

    @Test
    fun `reply permission notification and web reader texts follow the app language`() {
        Locale.setDefault(Locale.US)
        replyPermissionAndNotificationTexts().forEach { assertTrue(it, it.isNotBlank() && !han.containsMatchIn(it)) }
        assertEquals("Reminder", AgentAlarmReceiver.displayTitle("提醒"))
        Locale.setDefault(Locale.SIMPLIFIED_CHINESE)
        replyPermissionAndNotificationTexts().forEach { assertTrue(it, han.containsMatchIn(it)) }
        assertEquals("提醒", AgentAlarmReceiver.displayTitle(null))
    }

    @Test
    fun `stored alarm titles and the public storage permission id survive the language switch`() {
        for (locale in listOf(Locale.US, Locale.SIMPLIFIED_CHINESE)) {
            Locale.setDefault(locale)
            assertEquals("Wake up", AgentAlarmReceiver.displayTitle(" Wake up "))
            assertEquals(listOf("public_storage"), resolveAgentPermissionIds(PublicStorageAccess.requiredPermissionNames()))
        }
    }
}
