package cn.com.omnimind.bot.voice

import cn.com.omnimind.baselib.http.OkHttpManager
import cn.com.omnimind.baselib.llm.ModelProviderConfigStore
import cn.com.omnimind.baselib.llm.ModelProviderProfile
import cn.com.omnimind.baselib.llm.ProviderCustomHeaderUtils
import com.google.gson.JsonObject
import com.google.gson.JsonParser
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.net.SocketTimeoutException
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.FlowCollector
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.Call
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.MultipartBody
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import okio.BufferedSource

internal data class OpenAiSpeechOptions(
    val recognitionModel: String? = null,
    val language: String? = null,
    val synthesisModel: String? = null,
    val speed: Double? = null,
    val instructions: String? = null,
)

/** Speech through `/v1/audio/transcriptions` and `/v1/audio/speech` of a provider profile. */
internal class OpenAiSpeechProvider(
    private val profile: ModelProviderProfile,
    private val options: OpenAiSpeechOptions,
    private val createCall: (Request) -> Call = { http.newCall(it) },
    private val decodeCompressed: (ByteArray) -> SpeechPcm = ::decodeCompressedSpeech,
) : SpeechRecognitionProvider, SpeechSynthesisProvider {
    override suspend fun transcribe(frames: Flow<ByteArray>): String {
        val model = requireModel(options.recognitionModel)
        val pcm = ByteArrayOutputStream()
        frames.collect { frame ->
            if (frame.size % 2 != 0 || frame.size > SPEECH_INPUT_MAX_BYTES - pcm.size()) {
                throw failure("audio_format", "录音格式或长度无效", "Recording format or length is invalid")
            }
            pcm.write(frame)
        }
        if (pcm.size() == 0) throw failure("no_speech", "没有录到语音", "No speech was recorded")
        val body = MultipartBody.Builder().setType(MultipartBody.FORM)
            .addFormDataPart("model", model)
            .addFormDataPart("response_format", "json")
            .apply { options.language?.let { addFormDataPart("language", it) } }
            .addFormDataPart("file", "speech.wav", encodeSpeechWav(pcm.toByteArray()).toRequestBody(wavType))
            .build()
        return withContext(Dispatchers.IO) {
            readResponse(request("transcriptions", "application/json", body), model) { response ->
                val source = response.body.source()
                if (source.request(MAX_TRANSCRIPT_BYTES + 1)) throw invalidResponse()
                parseTranscript(source.readUtf8())
                    .ifEmpty { throw failure("no_speech", "没有识别到语音", "No speech was recognized") }
            }
        }
    }

    override fun synthesize(text: String, voiceId: String): Flow<ByteArray> = flow {
        val model = requireModel(options.synthesisModel)
        val chunks = splitSpeechText(text)
        if (chunks.isEmpty()) throw failure("invalid_input", "没有可以朗读的文本", "There is no text to read aloud")
        for (chunk in chunks) {
            val body = JsonObject().apply {
                addProperty("model", model)
                addProperty("input", chunk)
                addProperty("voice", voiceId.trim().ifEmpty { DEFAULT_VOICE })
                addProperty("response_format", "pcm")
                options.speed?.let { addProperty("speed", it) }
                options.instructions?.let { addProperty("instructions", it) }
            }.toString().toRequestBody(jsonType)
            readResponse(request("speech", "audio/*", body), model) { emitAudio(it) }
        }
    }.flowOn(Dispatchers.IO)

    private suspend fun FlowCollector<ByteArray>.emitAudio(response: Response) {
        val type = response.body.contentType()
        if (type?.type == "text" || type?.subtype?.contains("json") == true) throw invalidResponse()
        val source = response.body.source()
        source.request(12)
        val head = source.peek().readByteArray(minOf(12L, source.buffer.size))
        val wav = looksLikeSpeechWav(head)
        val rate = type?.parameter("rate")?.toIntOrNull()?.takeIf { it in 4_000..192_000 } ?: SPEECH_OUTPUT_SAMPLE_RATE
        if (!wav && !isCompressed(head, type?.subtype.orEmpty()) && rate == SPEECH_OUTPUT_SAMPLE_RATE) {
            emitRawPcm(source)
            return
        }
        // A server that ignores the requested format sends a container; it is converted as a whole.
        if (source.request(MAX_SPEECH_CONTAINER_BYTES + 1L)) throw invalidResponse()
        val bytes = source.readByteArray()
        val pcm = when {
            wav -> decodeSpeechWav(bytes)
            isCompressed(head, type?.subtype.orEmpty()) -> decodeCompressed(bytes)
            else -> pcm16ToSpeechPcm(bytes, rate)
        }.toPcm16(SPEECH_OUTPUT_SAMPLE_RATE)
        if (pcm.isEmpty()) throw invalidResponse()
        for (start in pcm.indices step EMIT_BYTES) emit(pcm.copyOfRange(start, minOf(start + EMIT_BYTES, pcm.size)))
    }

    private suspend fun FlowCollector<ByteArray>.emitRawPcm(source: BufferedSource) {
        val buffer = ByteArray(EMIT_BYTES)
        var pending = 0
        var total = 0L
        while (true) {
            currentCoroutineContext().ensureActive()
            val count = source.read(buffer, pending, buffer.size - pending)
            if (count == -1) break
            val size = pending + count
            val evenSize = size and -2
            if (evenSize > 0) {
                total += evenSize
                if (total > MAX_SPEECH_CONTAINER_BYTES) throw invalidResponse()
                emit(buffer.copyOf(evenSize))
            }
            pending = size - evenSize
            if (pending != 0) buffer[0] = buffer[evenSize]
        }
        if (total == 0L || pending != 0) throw invalidResponse()
    }

    private fun parseTranscript(raw: String): String {
        val body = raw.trim()
        if (body.startsWith("<")) throw invalidResponse()
        if (!body.startsWith("{")) return body
        return try {
            JsonParser.parseString(body).asJsonObject.get("text")
                ?.takeIf { it.isJsonPrimitive && it.asJsonPrimitive.isString }?.asString?.trim()
        } catch (_: RuntimeException) {
            null
        } ?: throw invalidResponse()
    }

    private fun requireModel(model: String?): String {
        if (!profile.isConfigured()) {
            throw failure("configuration", "请先配置语音服务商", "Set up the speech provider first")
        }
        return model ?: throw failure("configuration", "请先选择语音模型", "Choose a speech model first")
    }

    private fun request(tool: String, accept: String, body: RequestBody): Request {
        val builtIn = linkedMapOf("Accept" to accept)
        profile.apiKey.trim().takeIf(String::isNotEmpty)?.let { builtIn["Authorization"] = "Bearer $it" }
        val headers = ProviderCustomHeaderUtils.mergeHeaders(builtIn = builtIn, custom = profile.customHeaders)
        return try {
            Request.Builder().url(speechEndpoint(profile.baseUrl, tool))
                .apply { headers.forEach { (name, value) -> header(name, value) } }
                .post(body).build()
        } catch (_: IllegalArgumentException) {
            throw failure("configuration", "语音服务商地址无效", "The speech provider address is invalid")
        }
    }

    private suspend fun <T> readResponse(request: Request, model: String, read: suspend (Response) -> T): T =
        coroutineScope {
            val call = createCall(request)
            val cancelCall = launch(start = CoroutineStart.UNDISPATCHED) {
                try {
                    awaitCancellation()
                } finally {
                    call.cancel()
                }
            }
            try {
                call.execute().use { response ->
                    if (!response.isSuccessful) throw httpError(response.code, model)
                    read(response)
                }
            } catch (error: IOException) {
                currentCoroutineContext().ensureActive()
                if (error is SocketTimeoutException) throw timeout()
                throw failure("network", "无法连接 ${profile.name}，请重试", "Could not reach ${profile.name}. Try again.")
            } finally {
                cancelCall.cancel()
            }
        }

    private fun httpError(status: Int, model: String): SpeechProviderException = when (status) {
        401, 403 -> failure("authentication", "请检查 ${profile.name} 的 API Key 和权限", "Check the API key and access for ${profile.name}")
        404, 405 -> failure("unsupported_model", "${profile.name} 的模型 $model 不支持语音", "$model on ${profile.name} does not support speech")
        400, 415, 422 -> failure("invalid_input", "${profile.name} 拒绝了请求，请检查模型、声音和语言", "${profile.name} rejected the request. Check the model, voice and language.")
        408, 504 -> timeout()
        413 -> failure("audio_format", "录音超过 ${profile.name} 的大小限制", "The recording is too large for ${profile.name}")
        429 -> failure("rate_limit", "请求过多，请稍后重试", "Too many requests. Try again later.")
        else -> failure("service", "${profile.name} 语音请求失败（HTTP $status）", "Speech request to ${profile.name} failed (HTTP $status)")
    }

    private fun timeout() =
        failure("timeout", "${profile.name} 语音服务超时，请重试", "${profile.name} speech service timed out. Try again.")

    private fun invalidResponse() =
        failure("invalid_response", "${profile.name} 返回的语音结果无效", "${profile.name} returned an invalid speech result")

    private fun failure(code: String, zh: String, en: String) =
        SpeechProviderException(code, localizedSpeechMessage(zh, en))

    companion object {
        const val DEFAULT_VOICE = "alloy"
        private const val MAX_TRANSCRIPT_BYTES = 256 * 1024L
        private const val EMIT_BYTES = 8192
        private val wavType = "audio/wav".toMediaType()
        private val jsonType = "application/json; charset=utf-8".toMediaType()

        // Provider profiles may point to an explicitly configured http:// server on the local network.
        private val http = OkHttpManager.sensitiveContentClient(
            OkHttpClient.Builder()
                .retryOnConnectionFailure(false)
                .connectTimeout(15, TimeUnit.SECONDS)
                .writeTimeout(60, TimeUnit.SECONDS)
                .readTimeout(120, TimeUnit.SECONDS)
                .build(),
            allowInsecureTransport = true,
        )

        private fun isCompressed(head: ByteArray, subtype: String): Boolean {
            val magic = String(head.copyOf(minOf(4, head.size)), Charsets.ISO_8859_1)
            if (magic.startsWith("ID3") || magic == "OggS" || magic == "fLaC") return true
            // Quiet raw PCM can look like an mp3 or aac sync word, so the server must also say so.
            val sync = head.size >= 2 && head[0] == 0xFF.toByte() && head[1].toInt() and 0xE0 == 0xE0
            return sync && listOf("mpeg", "mp3", "aac").any { subtype.contains(it, true) }
        }
    }
}

internal fun speechEndpoint(baseUrl: String, tool: String): String {
    val base = ModelProviderConfigStore.stripDirectRequestUrlMarker(baseUrl.trim()).trimEnd('/')
        .removeSuffix("/chat/completions").removeSuffix("/responses")
    // Compatible bases can carry another version, for example /api/paas/v4.
    val versioned = Regex("/v\\d+[a-z0-9]*$", RegexOption.IGNORE_CASE).containsMatchIn(base)
    return if (versioned) "$base/audio/$tool" else "$base/v1/audio/$tool"
}

/** Splits at the last sentence end, else the last space, so that each request stays short. */
internal fun splitSpeechText(text: String, maxChars: Int = 1_000): List<String> = buildList {
    val input = text.trim()
    var start = 0
    while (start < input.length) {
        var end = minOf(start + maxChars, input.length)
        if (end < input.length) {
            val window = start until end
            val sentence = window.lastOrNull {
                input[it] in "。！？；\n" || (input[it] in ".!?;" && input[it + 1].isWhitespace())
            } ?: window.lastOrNull { input[it].isWhitespace() }
            end = when {
                sentence != null -> sentence + 1
                input[end - 1].isHighSurrogate() && end - 1 > start -> end - 1
                else -> end
            }
        }
        input.substring(start, end).trim().takeIf(String::isNotEmpty)?.let(::add)
        start = end
    }
}
