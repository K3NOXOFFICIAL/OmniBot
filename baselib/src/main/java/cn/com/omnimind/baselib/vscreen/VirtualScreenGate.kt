package cn.com.omnimind.baselib.vscreen

import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock

/** Runs one operation at a time. A close ends the running one and keeps new ones out until it is done. */
internal class VirtualScreenGate(private val closeWaitMs: Long, private val cancelRunning: () -> Unit) {
    private val lock = ReentrantLock(true)
    private val pendingCloses = AtomicInteger()
    /** Stays set for the running operation when a close gave up waiting for it. */
    @Volatile private var interrupted = false

    /** Whether the running operation must end. */
    val stopped: Boolean get() = interrupted || pendingCloses.get() > 0

    /** Refuses a new operation while a close is pending. */
    fun admit() {
        if (pendingCloses.get() > 0) throw notOpen()
    }

    /** For the waiting loops of the running operation. */
    fun check() {
        if (stopped) throw notOpen()
    }

    fun <T> run(operation: () -> T): T {
        admit()
        return lock.withLock {
            interrupted = false
            admit()
            try {
                operation().also { check() }
            } catch (error: VirtualScreenException) {
                throw error
            } catch (error: Exception) {
                // A cancelled command may fail in any way.
                throw if (stopped) notOpen(error) else error
            }
        }
    }

    /** Throws FAILED without running [release] when the running operation does not end in time. */
    fun close(release: () -> Unit) {
        pendingCloses.incrementAndGet()
        try {
            interrupted = true
            cancelRunning()
            if (!lock.tryLock(closeWaitMs, TimeUnit.MILLISECONDS)) {
                throw VirtualScreenException(VirtualScreenException.FAILED, "The virtual screen is still busy. Try again.")
            }
            try {
                release()
            } finally {
                lock.unlock()
            }
        } finally {
            pendingCloses.decrementAndGet()
        }
    }

    private fun notOpen(cause: Throwable? = null) =
        VirtualScreenException(VirtualScreenException.NOT_OPEN, "The virtual screen was stopped", cause)
}
