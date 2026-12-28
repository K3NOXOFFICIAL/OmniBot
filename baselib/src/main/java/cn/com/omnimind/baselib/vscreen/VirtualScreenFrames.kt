package cn.com.omnimind.baselib.vscreen

import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.media.Image
import android.media.ImageReader
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.Surface
import java.io.ByteArrayOutputStream

/** Keeps only the newest frame. Android sends a frame when the picture changes, not on request. */
internal class VirtualScreenFrames(private val width: Int, private val height: Int, looper: Looper) {
    private val lock = Object()
    private val reader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 3)
    private var latest: Image? = null
    private var closed = false
    val surface: Surface get() = reader.surface

    init {
        reader.setOnImageAvailableListener({ source ->
            synchronized(lock) {
                if (closed) return@synchronized
                source.acquireLatestImage()?.let { next ->
                    latest?.close()
                    latest = next
                    lock.notifyAll()
                }
            }
        }, Handler(looper))
    }

    fun jpeg(maxSide: Int, quality: Int): ByteArray {
        val full = copy()
        val (outWidth, outHeight) = VirtualScreenRules.scaledSize(width, height, maxSide)
        val scaled = Bitmap.createScaledBitmap(full, outWidth, outHeight, true)
        return try {
            ByteArrayOutputStream().also { scaled.compress(Bitmap.CompressFormat.JPEG, quality, it) }.toByteArray()
        } finally {
            scaled.recycle()
            full.recycle()
        }
    }

    private fun copy(): Bitmap = synchronized(lock) {
        val deadline = SystemClock.uptimeMillis() + FIRST_FRAME_MS
        while (latest == null && !closed) {
            val left = deadline - SystemClock.uptimeMillis()
            if (left <= 0) break
            lock.wait(left)
        }
        val plane = latest?.takeIf { !closed }?.planes?.get(0)
            ?: throw VirtualScreenException(VirtualScreenException.FAILED, "The virtual screen has no picture yet")
        val padded = Bitmap.createBitmap(plane.rowStride / plane.pixelStride, height, Bitmap.Config.ARGB_8888)
        padded.copyPixelsFromBuffer(plane.buffer.duplicate().apply { rewind() })
        if (padded.width == width) return padded
        Bitmap.createBitmap(padded, 0, 0, width, height).also { padded.recycle() }
    }

    fun close() = synchronized(lock) {
        closed = true
        latest?.close()
        latest = null
        reader.close()
        lock.notifyAll()
    }

    private companion object {
        const val FIRST_FRAME_MS = 2_000L
    }
}
