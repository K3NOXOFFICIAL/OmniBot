package cn.com.omnimind.bot.voice

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import cn.com.omnimind.baselib.i18n.LocalizedText
import cn.com.omnimind.baselib.llm.DeepSeekProvider
import cn.com.omnimind.baselib.llm.ModelProviderConfigStore
import cn.com.omnimind.baselib.llm.ModelProviderProfile
import cn.com.omnimind.baselib.llm.OmniOfficialProvider
import cn.com.omnimind.baselib.llm.SceneVoiceConfig
import cn.com.omnimind.baselib.llm.SceneVoiceConfigStore
import kotlinx.coroutines.flow.Flow

internal interface SpeechRecognitionProvider {
    /** Collects 16 kHz mono PCM16-LE. Normal completion of [frames] authorizes transcription. */
    suspend fun transcribe(frames: Flow<ByteArray>): String
}

internal interface SpeechSynthesisProvider {
    /** Emits sample-aligned 24 kHz mono PCM16-LE until synthesis completes or throws. */
    fun synthesize(text: String, voiceId: String): Flow<ByteArray>
}

internal class SpeechProviderException(val code: String, message: String) : Exception(message)

/** Picks the message language from the app setting; no Context needed. */
internal fun localizedSpeechMessage(zhCN: String, enUS: String): String =
    LocalizedText(zhCN, enUS).resolve(AppLocaleManager.currentPromptLocale())

internal data class SpeechVoice(val id: String, val label: String, val englishLabel: String)

internal data class SpeechProviderRegistration(
    val id: String,
    val label: String,
    val isReady: () -> Boolean,
    val recognition: SpeechRecognitionProvider? = null,
    val synthesis: SpeechSynthesisProvider? = null,
    val voices: List<SpeechVoice> = emptyList(),
) {
    /** A provider without a fixed voice list takes any saved voice. */
    fun voiceFor(config: SceneVoiceConfig): String = voices.firstOrNull { it.id == config.speechSynthesisVoiceId }?.id
        ?: voices.firstOrNull()?.id
        ?: config.speechSynthesisVoiceId.orEmpty()
}

internal object SpeechProviders {
    private fun deepSeekKey(): String? {
        val profile = ModelProviderConfigStore.getProfile(DeepSeekProvider.OFFICIAL_PROFILE_ID)
        return profile?.takeIf { DeepSeekProvider.isOfficialBaseUrl(it.baseUrl) }
            ?.apiKey?.trim()?.takeIf(String::isNotEmpty)
    }

    private val deepSeek = DeepSeekSpeechProvider(::deepSeekKey)
    private val providers = listOf(
        SpeechProviderRegistration(
            id = DeepSeekProvider.PROTOCOL_TYPE,
            label = DeepSeekProvider.OFFICIAL_PROFILE_NAME,
            isReady = { deepSeekKey() != null },
            recognition = deepSeek,
            synthesis = deepSeek,
            voices = listOf(
                SpeechVoice("stella", "海星", "Stella"),
                SpeechVoice("tide", "暗潮", "Tide"),
            ),
        ),
    )

    /** [id] is a built-in speech provider or the id of an OpenAI-compatible provider profile. */
    fun find(id: String, config: SceneVoiceConfig? = null): SpeechProviderRegistration? {
        if (id.isBlank()) return null
        return providers.firstOrNull { it.id == id }
            ?: ModelProviderConfigStore.getProfile(id)?.takeIf { it.id == id }
                ?.let { forProfile(it, config ?: SceneVoiceConfigStore.getConfig()) }
    }

    internal fun forProfile(profile: ModelProviderProfile, config: SceneVoiceConfig): SpeechProviderRegistration? {
        val compatible = profile.protocolType.trim().ifEmpty { "openai_compatible" } == "openai_compatible"
        if (!compatible || OmniOfficialProvider.isOfficialProfile(profile.id)) return null
        val provider = OpenAiSpeechProvider(
            profile,
            OpenAiSpeechOptions(
                recognitionModel = config.speechRecognitionModelId,
                language = config.speechRecognitionLanguage,
                synthesisModel = config.speechSynthesisModelId,
                speed = config.speechSynthesisSpeed,
                instructions = config.speechSynthesisInstructions,
            ),
        )
        return SpeechProviderRegistration(profile.id, profile.name, profile::isConfigured, provider, provider)
    }

    fun describe(): List<Map<String, Any>> = providers.map { provider ->
        mapOf(
            "id" to provider.id,
            "label" to provider.label,
            "ready" to provider.isReady(),
            "recognition" to (provider.recognition != null),
            "synthesis" to (provider.synthesis != null),
            "voices" to provider.voices.map {
                mapOf("id" to it.id, "label" to it.label, "englishLabel" to it.englishLabel)
            },
        )
    }
}
