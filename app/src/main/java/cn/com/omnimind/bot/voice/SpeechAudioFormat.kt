package cn.com.omnimind.bot.voice

import android.media.MediaCodec
import android.media.MediaDataSource
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder

internal const val SPEECH_OUTPUT_SAMPLE_RATE = 24_000

internal class SpeechPcm(val samples: ShortArray, val sampleRate: Int)

internal fun looksLikeSpeechWav(bytes: ByteArray): Boolean =
    bytes.size >= 12 && bytes.ascii(0) == "RIFF" && bytes.ascii(8) == "WAVE"

/** Reads PCM16 and float32 WAV, mixes to mono. Tolerates the unknown data sizes of streamed WAV. */
internal fun decodeSpeechWav(bytes: ByteArray): SpeechPcm {
    if (!looksLikeSpeechWav(bytes)) throw unsupportedAudio()
    val data = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
    var offset = 12
    var format = 0
    var channels = 0
    var rate = 0
    var bits = 0
    while (offset + 8 <= bytes.size) {
        val id = bytes.ascii(offset)
        val declared = data.getInt(offset + 4).toLong() and 0xFFFFFFFFL
        val start = offset + 8
        val available = (bytes.size - start).toLong()
        if (id == "fmt " && declared in 16..available) {
            format = data.getShort(start).toInt() and 0xFFFF
            channels = data.getShort(start + 2).toInt()
            rate = data.getInt(start + 4)
            bits = data.getShort(start + 14).toInt()
            // WAVE_FORMAT_EXTENSIBLE keeps the real format at the start of its GUID.
            if (format == 0xFFFE && declared >= 26) format = data.getShort(start + 24).toInt() and 0xFFFF
        } else if (id == "data") {
            val size = minOf(if (declared == 0L) available else declared, available).toInt()
            val supported = (format == 1 && bits == 16) || (format == 3 && bits == 32)
            if (!supported || channels !in 1..8 || rate !in 4_000..192_000) throw unsupportedAudio()
            val frameBytes = channels * bits / 8
            val samples = ShortArray(size / frameBytes) { frame ->
                var sum = 0.0
                for (channel in 0 until channels) {
                    val at = start + frame * frameBytes + channel * bits / 8
                    sum += if (bits == 16) data.getShort(at).toDouble() else data.getFloat(at) * 32_767.0
                }
                (sum / channels).coerceIn(-32_768.0, 32_767.0).toInt().toShort()
            }
            return SpeechPcm(samples, rate)
        }
        offset = (start + declared + (declared and 1L)).coerceAtMost(bytes.size.toLong()).toInt()
    }
    throw unsupportedAudio()
}

/** Linear interpolation, which is enough for speech. */
internal fun SpeechPcm.toPcm16(targetRate: Int): ByteArray {
    val size = (samples.size.toLong() * targetRate / sampleRate).toInt()
    val out = ByteBuffer.allocate(size * 2).order(ByteOrder.LITTLE_ENDIAN)
    for (index in 0 until size) {
        val scaled = index.toLong() * sampleRate
        val left = (scaled / targetRate).toInt()
        val fraction = (scaled % targetRate).toDouble() / targetRate
        val right = samples[minOf(left + 1, samples.lastIndex)]
        out.putShort((samples[left] + (right - samples[left]) * fraction).toInt().toShort())
    }
    return out.array()
}

internal fun pcm16ToSpeechPcm(bytes: ByteArray, sampleRate: Int): SpeechPcm {
    val source = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
    return SpeechPcm(ShortArray(bytes.size / 2) { source.get(it) }, sampleRate)
}

/** Decodes mp3, ogg, flac or aac with the platform codecs. */
internal fun decodeCompressedSpeech(bytes: ByteArray): SpeechPcm {
    val extractor = MediaExtractor()
    var codec: MediaCodec? = null
    try {
        extractor.setDataSource(object : MediaDataSource() {
            override fun getSize() = bytes.size.toLong()
            override fun close() = Unit
            override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
                if (position >= bytes.size) return -1
                val count = minOf(size, bytes.size - position.toInt())
                bytes.copyInto(buffer, offset, position.toInt(), position.toInt() + count)
                return count
            }
        })
        val track = (0 until extractor.trackCount).firstOrNull {
            extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
        } ?: throw unsupportedAudio()
        val input = extractor.getTrackFormat(track)
        extractor.selectTrack(track)
        val decoder = MediaCodec.createDecoderByType(checkNotNull(input.getString(MediaFormat.KEY_MIME)))
        codec = decoder
        decoder.configure(input, null, null, 0)
        decoder.start()
        val pcm = ByteArrayOutputStream()
        val info = MediaCodec.BufferInfo()
        var inputDone = false
        var idle = 0
        while (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM == 0) {
            if (!inputDone) {
                val index = decoder.dequeueInputBuffer(10_000)
                if (index >= 0) {
                    val count = extractor.readSampleData(checkNotNull(decoder.getInputBuffer(index)), 0)
                    inputDone = count < 0
                    val flags = if (inputDone) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0
                    decoder.queueInputBuffer(index, 0, maxOf(count, 0), maxOf(extractor.sampleTime, 0), flags)
                    if (!inputDone) extractor.advance()
                }
            }
            val index = decoder.dequeueOutputBuffer(info, 10_000)
            if (index < 0) {
                if (++idle > 500) throw unsupportedAudio()
                continue
            }
            idle = 0
            if (pcm.size() + info.size > MAX_SPEECH_CONTAINER_BYTES) throw unsupportedAudio()
            val chunk = ByteArray(info.size)
            checkNotNull(decoder.getOutputBuffer(index)).apply { position(info.offset) }.get(chunk)
            pcm.write(chunk)
            decoder.releaseOutputBuffer(index, false)
        }
        val output = decoder.outputFormat
        val channels = output.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        val interleaved = pcm16ToSpeechPcm(pcm.toByteArray(), output.getInteger(MediaFormat.KEY_SAMPLE_RATE))
        val mono = ShortArray(interleaved.samples.size / channels) { frame ->
            ((0 until channels).sumOf { interleaved.samples[frame * channels + it].toInt() } / channels).toShort()
        }
        return SpeechPcm(mono, interleaved.sampleRate)
    } catch (error: SpeechProviderException) {
        throw error
    } catch (_: Exception) {
        throw unsupportedAudio()
    } finally {
        codec?.release()
        extractor.release()
    }
}

internal const val MAX_SPEECH_CONTAINER_BYTES = 32 * 1024 * 1024

internal fun unsupportedAudio() = SpeechProviderException(
    "audio_format",
    localizedSpeechMessage("不支持此音频格式", "This audio format is not supported"),
)

private fun ByteArray.ascii(offset: Int): String = String(this, offset, 4, Charsets.ISO_8859_1)
