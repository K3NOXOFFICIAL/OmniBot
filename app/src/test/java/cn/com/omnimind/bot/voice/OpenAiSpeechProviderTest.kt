package cn.com.omnimind.bot.voice

import cn.com.omnimind.baselib.llm.ModelProviderProfile
import cn.com.omnimind.baselib.llm.SceneVoiceConfig
import cn.com.omnimind.baselib.llm.SceneVoiceConfigStore
import com.google.gson.Gson
import com.google.gson.JsonParser
import java.nio.ByteBuffer
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.async
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import kotlinx.coroutines.Dispatchers
import okhttp3.OkHttpClient
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.mockwebserver.SocketPolicy
import okio.Buffer
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class OpenAiSpeechProviderTest {
    private val http = OkHttpClient.Builder().readTimeout(500, TimeUnit.MILLISECONDS).build()
    private val options = OpenAiSpeechOptions("local-stt", "de", "local-tts", 1.25, "calm")

    private fun provider(
        server: MockWebServer,
        options: OpenAiSpeechOptions = this.options,
        client: OkHttpClient = http,
        decode: (ByteArray) -> SpeechPcm = { error("not compressed") },
    ) = OpenAiSpeechProvider(
        ModelProviderProfile("p1", "Router", server.url("/v1").toString(), "test-key", mapOf("X-Team" to "red")),
        options, { client.newCall(it) }, decode,
    )

    private fun audio(bytes: ByteArray, type: String) =
        MockResponse().setHeader("Content-Type", type).setBody(Buffer().write(bytes))

    private fun List<ByteArray>.joined() = fold(byteArrayOf(), ByteArray::plus)

    private fun errorCode(block: suspend () -> Unit): String? = runBlocking {
        try {
            block()
            null
        } catch (error: SpeechProviderException) {
            assertFalse(error.message.orEmpty().contains("test-key"))
            error.code
        }
    }

    @Test
    fun `recognition sends model language headers and WAV`() = runBlocking {
        MockWebServer().use { server ->
            server.enqueue(MockResponse().setBody("""{"text":" hallo "}"""))
            assertEquals("hallo", provider(server).transcribe(flowOf(byteArrayOf(1, 2), byteArrayOf(3, 4))))
            val request = server.takeRequest()
            assertEquals("/v1/audio/transcriptions", request.path)
            assertEquals("Bearer test-key", request.getHeader("Authorization"))
            assertEquals("red", request.getHeader("X-Team"))
            assertTrue(request.getHeader("Content-Type")!!.startsWith("multipart/form-data"))
            val body = request.body.readByteArray().toString(Charsets.ISO_8859_1)
            assertTrue(Regex("name=\"model\"[\\s\\S]*?\r\n\r\nlocal-stt\r\n").containsMatchIn(body))
            assertTrue(Regex("name=\"language\"[\\s\\S]*?\r\n\r\nde\r\n").containsMatchIn(body))
            assertTrue(body.contains("filename=\"speech.wav\""))
            assertTrue(body.contains("RIFF") && body.contains("\u0001\u0002\u0003\u0004"))
        }
    }

    @Test
    fun `recognition accepts plain text and omits automatic language`() = runBlocking {
        MockWebServer().use { server ->
            server.enqueue(MockResponse().setHeader("Content-Type", "text/plain").setBody("hello\n"))
            assertEquals("hello", provider(server, options.copy(language = null)).transcribe(flowOf(ByteArray(2))))
            assertFalse(server.takeRequest().body.readUtf8().contains("name=\"language\""))
        }
    }

    @Test
    fun `recognition reports failures`() {
        MockWebServer().use { server ->
            val expected = mapOf(
                MockResponse().setResponseCode(401) to "authentication",
                MockResponse().setResponseCode(404) to "unsupported_model",
                MockResponse().setResponseCode(422) to "invalid_input",
                MockResponse().setResponseCode(429) to "rate_limit",
                MockResponse().setResponseCode(500) to "service",
                MockResponse().setBody("""{"text":"  "}""") to "no_speech",
                MockResponse().setBody("""{"error":"x"}""") to "invalid_response",
                MockResponse().setBody("<html></html>") to "invalid_response",
                MockResponse().setSocketPolicy(SocketPolicy.NO_RESPONSE) to "timeout",
            )
            expected.forEach { (response, code) ->
                server.enqueue(response)
                assertEquals(code, errorCode { provider(server).transcribe(flowOf(ByteArray(2))) })
            }
            val sent = server.requestCount
            assertEquals("no_speech", errorCode { provider(server).transcribe(flowOf()) })
            assertEquals("audio_format", errorCode { provider(server).transcribe(flowOf(ByteArray(3))) })
            assertEquals("audio_format", errorCode { provider(server).transcribe(flowOf(ByteArray(SPEECH_INPUT_MAX_BYTES + 2))) })
            assertEquals("configuration", errorCode { provider(server, OpenAiSpeechOptions()).transcribe(flowOf(ByteArray(2))) })
            assertEquals(sent, server.requestCount)
        }
    }

    @Test
    fun `cancelling stops the request`() = runBlocking {
        MockWebServer().use { server ->
            server.enqueue(MockResponse().setSocketPolicy(SocketPolicy.NO_RESPONSE))
            val slow = OkHttpClient.Builder().readTimeout(60, TimeUnit.SECONDS).build()
            val job = async(Dispatchers.IO) { provider(server, client = slow).transcribe(flowOf(ByteArray(2))) }
            withContext(Dispatchers.IO) { checkNotNull(server.takeRequest(5, TimeUnit.SECONDS)) }
            withTimeout(5_000) { job.cancelAndJoin() }
            assertEquals(0, slow.dispatcher.runningCallsCount())
        }
    }

    @Test
    fun `synthesis sends the options and streams aligned PCM`() = runBlocking {
        MockWebServer().use { server ->
            val pcm = ByteArray(50) { it.toByte() }
            server.enqueue(MockResponse().setHeader("Content-Type", "audio/pcm").setChunkedBody(Buffer().write(pcm), 3))
            val chunks = provider(server).synthesize("Hi there", "af_heart").toList()
            assertTrue(chunks.all { it.size % 2 == 0 })
            assertArrayEquals(pcm, chunks.joined())
            val request = server.takeRequest()
            assertEquals("/v1/audio/speech", request.path)
            assertEquals(
                JsonParser.parseString(
                    """{"model":"local-tts","input":"Hi there","voice":"af_heart","response_format":"pcm","speed":1.25,"instructions":"calm"}""",
                ),
                JsonParser.parseString(request.body.readUtf8()),
            )
        }
    }

    @Test
    fun `synthesis converts WAV and other PCM rates`() = runBlocking {
        MockWebServer().use { server ->
            val source = ByteArray(200) { if (it % 2 == 0) 100 else 0 }
            server.enqueue(audio(encodeSpeechWav(source, 48_000), "audio/mpeg"))
            assertEquals(100, provider(server).synthesize("Hi", "").toList().joined().size)
            server.enqueue(audio(source, "audio/pcm;rate=12000"))
            val upsampled = provider(server).synthesize("Hi", "").toList().joined()
            assertEquals(400, upsampled.size)
            assertEquals(100, upsampled[200].toInt())
        }
    }

    @Test
    fun `synthesis decodes mp3 only when it is mp3`() = runBlocking {
        MockWebServer().use { server ->
            val sync = byteArrayOf(-1, -5, 1, 2)
            val decode: (ByteArray) -> SpeechPcm = { SpeechPcm(shortArrayOf(7, 7), 24_000) }
            server.enqueue(audio(sync, "audio/mpeg"))
            assertArrayEquals(byteArrayOf(7, 0, 7, 0), provider(server, decode = decode).synthesize("Hi", "").toList().joined())
            server.enqueue(audio(sync, "audio/pcm"))
            assertArrayEquals(sync, provider(server, decode = decode).synthesize("Hi", "").toList().joined())
        }
    }

    @Test
    fun `synthesis rejects empty and textual answers`() {
        MockWebServer().use { server ->
            server.enqueue(audio(ByteArray(0), "audio/pcm"))
            assertEquals("invalid_response", errorCode { provider(server).synthesize("Hi", "").toList() })
            server.enqueue(MockResponse().setHeader("Content-Type", "application/json").setBody("{}"))
            assertEquals("invalid_response", errorCode { provider(server).synthesize("Hi", "").toList() })
            assertEquals("invalid_input", errorCode { provider(server).synthesize("  ", "").toList() })
        }
    }

    @Test
    fun `WAV decoding mixes channels and tolerates streamed sizes`() {
        val wav = encodeSpeechWav(byteArrayOf(10, 0, 30, 0, 50, 0, 70, 0), 24_000)
        ByteBuffer.wrap(wav).order(java.nio.ByteOrder.LITTLE_ENDIAN).putShort(22, 2).putInt(40, -1)
        assertArrayEquals(shortArrayOf(20, 60), decodeSpeechWav(wav).samples)
        wav[34] = 24
        assertEquals("audio_format", errorCode { decodeSpeechWav(wav) })
    }

    @Test
    fun `text splits at sentence ends without losing characters`() {
        assertEquals(listOf("One two.", "Three 3.5 four", "five"), splitSpeechText("One two. Three 3.5 four five", 16))
        assertEquals(listOf("你好。", "世界很大"), splitSpeechText("你好。世界很大", 5))
        assertEquals("🌊".repeat(5), splitSpeechText("🌊".repeat(5), 3).also { parts ->
            assertTrue(parts.none { it.last().isHighSurrogate() })
        }.joinToString(""))
    }

    @Test
    fun `endpoint follows the provider base URL`() {
        listOf("https://a.b", "https://a.b/v1/", "https://a.b/v1/chat/completions").forEach {
            assertEquals("https://a.b/v1/audio/speech", speechEndpoint(it, "speech"))
        }
        assertEquals("https://a.b/api/v4/audio/speech", speechEndpoint("https://a.b/api/v4", "speech"))
    }

    @Test
    fun `service uses the saved settings and converts its input`() = runBlocking {
        MockWebServer().use { server ->
            val saved = SceneVoiceConfig(
                ttsMode = "provider", speechRecognitionProviderId = "p1",
                speechSynthesisProviderId = "p1", speechSynthesisVoiceId = "nova",
            )
            val registration = provider(server).let { SpeechProviderRegistration("p1", "Router", { true }, it, it) }
            val service = SpeechService({ saved }, { id, _ -> registration.takeIf { id == "p1" } })
            server.enqueue(MockResponse().setBody("""{"text":"ok"}"""))
            assertEquals("ok", service.transcribe(encodeSpeechWav(ByteArray(960), 48_000)))
            val sent = server.takeRequest().body.readByteArray().toString(Charsets.ISO_8859_1)
            assertEquals(320, sent.substringAfter("RIFF").substringBefore("\r\n--").length + 4 - 44)
            server.enqueue(audio(ByteArray(4), "audio/pcm"))
            assertEquals(4, service.synthesize("Hi").toList().joined().size)
            assertEquals("nova", JsonParser.parseString(server.takeRequest().body.readUtf8()).asJsonObject["voice"].asString)
            val builtin = SpeechService({ SceneVoiceConfig() }, { _, _ -> null })
            assertEquals("configuration", errorCode { builtin.transcribe(ByteArray(2)) })
            assertEquals("configuration", errorCode { builtin.synthesize("Hi").toList() })
        }
    }

    @Test
    fun `old saved settings keep their behaviour`() {
        fun load(raw: String) = SceneVoiceConfigStore.normalize(Gson().fromJson(raw, SceneVoiceConfig::class.java))
        val chat = load("""{"autoPlay":true,"voiceId":"default_en","stylePreset":"默认","customStyle":"x","ttsMode":"builtin"}""")
        assertEquals(SceneVoiceConfig(autoPlay = true, voiceId = "default_en", customStyle = "x"), chat)
        val deepSeek = load(
            """{"ttsMode":"provider","speechRecognitionProviderId":"deepseek","speechSynthesisProviderId":"deepseek","speechSynthesisVoiceId":"tide"}""",
        )
        assertNull(deepSeek.speechSynthesisModelId)
        val registration = checkNotNull(SpeechProviders.find("deepseek", deepSeek))
        assertSame(SpeechProviders.find("deepseek"), registration)
        assertEquals("tide", registration.voiceFor(deepSeek))
        assertEquals("stella", registration.voiceFor(chat))
        val new = SceneVoiceConfig(speechSynthesisModelId = " tts ", speechSynthesisSpeed = 9.0, speechRecognitionLanguage = "")
        val normalized = SceneVoiceConfigStore.normalize(new)
        assertEquals("tts", normalized.speechSynthesisModelId)
        assertNull(normalized.speechSynthesisSpeed)
        assertNull(normalized.speechRecognitionLanguage)
    }

    @Test
    fun `only OpenAI compatible profiles become speech providers`() {
        val profile = ModelProviderProfile("p1", "Router", "https://a.b")
        assertTrue(checkNotNull(SpeechProviders.forProfile(profile, SceneVoiceConfig())).isReady())
        assertNull(SpeechProviders.forProfile(profile.copy(protocolType = "anthropic"), SceneVoiceConfig()))
    }
}
