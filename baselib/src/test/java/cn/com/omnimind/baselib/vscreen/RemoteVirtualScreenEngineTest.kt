package cn.com.omnimind.baselib.vscreen

import android.os.ParcelFileDescriptor
import cn.com.omnimind.baselib.shizuku.IOmnibotPrivilegedUserService
import cn.com.omnimind.baselib.shizuku.ShizukuStatusCode
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class RemoteVirtualScreenEngineTest {
    private class Host : IOmnibotPrivilegedUserService.Stub() {
        val requests = mutableListOf<VirtualScreenRequest>()
        var reply = VirtualScreenReply(displayId = 7, width = 1080, height = 2400, densityDpi = 420)
        override fun destroy() = Unit
        override fun execute(requestJson: String?): String = ""
        override fun cancel(requestId: String?) = Unit
        override fun virtualScreen(requestJson: String): String {
            requests += virtualScreenJson.decodeFromString(VirtualScreenRequest.serializer(), requestJson)
            return virtualScreenJson.encodeToString(VirtualScreenReply.serializer(), reply)
        }
        override fun captureVirtualScreen(maxSide: Int, quality: Int): ParcelFileDescriptor =
            throw IllegalStateException("not_open|closed")
    }

    private val host = Host()
    private var connections = 0
    private val ready = VirtualScreenAvailability(true, "ready", "")
    private fun engine(status: VirtualScreenAvailability = ready) =
        RemoteVirtualScreenEngine(10, { status }) { connections++; host }

    private fun code(block: suspend () -> Unit): String? =
        runCatching { runBlocking { block() } }.exceptionOrNull().let { (it as? VirtualScreenException)?.code }

    @Test
    fun onlyOpenConnectsAndCloseIsSafeTwice() {
        val engine = engine()
        assertEquals(VirtualScreenException.NOT_OPEN, code { engine.tap(1, 1) })
        assertEquals(null, code { engine.close() })
        assertEquals(0, connections)
        assertEquals(7, runBlocking { engine.open() }.displayId)
        assertEquals(null, code { engine.close(); engine.close() })
        assertEquals(listOf("open", "close"), host.requests.map { it.op })
        assertTrue(host.requests.all { it.userId == 10 })
    }

    @Test
    fun errorsKeepTheirCodes() {
        val engine = engine()
        runBlocking { engine.open() }
        host.reply = VirtualScreenReply(errorCode = VirtualScreenException.APP_NOT_FOUND)
        assertEquals(VirtualScreenException.APP_NOT_FOUND, code { engine.launch("a.b") })
        assertEquals(VirtualScreenException.NOT_OPEN, code { engine.capture() })
        for (code in listOf(VirtualScreenException.IN_USE, VirtualScreenException.BLOCKED_APP)) {
            host.reply = VirtualScreenReply(errorCode = code)
            assertEquals(code, code { engine.launch("a.b") })
        }
    }

    @Test
    fun visiblePackagesComeFromTheHostAndNeverDefaultToNone() {
        val engine = engine()
        runBlocking { engine.open() }
        assertEquals(VirtualScreenException.BLOCKED_APP, code { engine.visiblePackages() })
        host.reply = VirtualScreenReply(visiblePackages = setOf("a.b", "c.d"))
        assertEquals(setOf("a.b", "c.d"), runBlocking { engine.visiblePackages() })
        assertEquals("visible", host.requests.last().op)
    }

    @Test
    fun unavailablePhoneNeverConnects() {
        val engine = engine(VirtualScreenAvailability(false, "root_only", "no"))
        assertEquals(VirtualScreenException.UNAVAILABLE, code { engine.open() })
        assertEquals(0, connections)
    }

    @Test
    fun availabilityNamesTheMissingPart() {
        fun code(sdk: Int, status: ShizukuStatusCode, root: Boolean = false) = virtualScreenAvailability(sdk, status, root).code
        assertEquals("android_version", code(30, ShizukuStatusCode.GRANTED_ADB))
        assertEquals("ready", code(31, ShizukuStatusCode.GRANTED_ADB))
        assertEquals("ready", code(36, ShizukuStatusCode.GRANTED_ROOT, true))
        assertEquals("root_only", code(36, ShizukuStatusCode.NOT_INSTALLED, true))
        assertEquals("shizuku_permission", code(36, ShizukuStatusCode.PERMISSION_DENIED))
        assertEquals("shizuku_not_running", code(36, ShizukuStatusCode.BINDER_DEAD))
    }
}
