package cn.com.omnimind.bot.voice

import cn.com.omnimind.baselib.llm.SceneVoiceConfig
import cn.com.omnimind.baselib.llm.SceneVoiceConfigStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOf

/**
 * Speech with the saved settings, for callers without a microphone or player of their own.
 * Failures are [SpeechProviderException] with a message for the user.
 */
internal class SpeechService(
    private val config: () -> SceneVoiceConfig = SceneVoiceConfigStore::getConfig,
    private val resolve: (String, SceneVoiceConfig) -> SpeechProviderRegistration? = SpeechProviders::find,
) {
    /** Accepts WAV, or raw mono PCM16-LE at [sampleRate]. At most 60 seconds. */
    suspend fun transcribe(audio: ByteArray, sampleRate: Int = SPEECH_INPUT_SAMPLE_RATE): String {
        val saved = config()
        val provider = resolve(saved.speechRecognitionProviderId.orEmpty(), saved)?.recognition
            ?: throw SpeechProviderException("configuration", localizedSpeechMessage("请先配置语音输入", "Set up dictation first"))
        if (!looksLikeSpeechWav(audio) && audio.size % 2 != 0) throw unsupportedAudio()
        val pcm = if (looksLikeSpeechWav(audio)) decodeSpeechWav(audio) else pcm16ToSpeechPcm(audio, sampleRate)
        return provider.transcribe(flowOf(pcm.toPcm16(SPEECH_INPUT_SAMPLE_RATE)))
    }

    /** Emits 24 kHz mono PCM16-LE. Needs a speech provider as the read-aloud choice. */
    fun synthesize(text: String): Flow<ByteArray> = flow {
        val saved = config()
        val registration = saved.takeIf { it.ttsMode == SceneVoiceConfigStore.TTS_MODE_PROVIDER }
            ?.let { resolve(it.speechSynthesisProviderId.orEmpty(), it) }
        val provider = registration?.synthesis
            ?: throw SpeechProviderException("configuration", localizedSpeechMessage("请先配置语音合成", "Set up speech synthesis first"))
        provider.synthesize(text, registration.voiceFor(saved)).collect { emit(it) }
    }

    companion object {
        val default = SpeechService()
    }
}
