package cn.com.omnimind.baselib.vscreen

import android.content.Context
import android.graphics.BitmapFactory
import android.os.Build
import android.os.ParcelFileDescriptor
import android.os.Process
import android.os.RemoteException
import cn.com.omnimind.baselib.i18n.AppLocaleManager
import cn.com.omnimind.baselib.privileged.PrivilegedCapabilityManager
import cn.com.omnimind.baselib.shizuku.IOmnibotPrivilegedUserService
import cn.com.omnimind.baselib.shizuku.ShizukuCapabilityManager
import cn.com.omnimind.baselib.shizuku.ShizukuStatusCode
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

object VirtualScreenEngines {
    @Volatile private var instance: VirtualScreenEngine? = null

    fun get(context: Context): VirtualScreenEngine = instance ?: synchronized(this) {
        instance ?: create(context.applicationContext).also { instance = it }
    }

    private fun create(context: Context): VirtualScreenEngine {
        val shizuku = ShizukuCapabilityManager.get(context)
        return RemoteVirtualScreenEngine(
            userId = Process.myUid() / 100000,
            status = {
                virtualScreenAvailability(
                    Build.VERSION.SDK_INT, shizuku.getStatus().code,
                    PrivilegedCapabilityManager.get(context).rootStatus().granted,
                )
            },
            connect = shizuku::userService,
        )
    }
}

internal fun virtualScreenAvailability(sdk: Int, shizuku: ShizukuStatusCode, root: Boolean): VirtualScreenAvailability {
    fun no(code: String, zh: String, en: String) = VirtualScreenAvailability(false, code, t(zh, en))
    return when {
        // Older versions cannot give a task back to the main screen.
        sdk < Build.VERSION_CODES.S -> no("android_version", "虚拟屏幕需要 Android 12 或更高版本。", "The virtual screen needs Android 12 or newer.")
        shizuku == ShizukuStatusCode.GRANTED_ADB || shizuku == ShizukuStatusCode.GRANTED_ROOT ->
            VirtualScreenAvailability(true, "ready", t("虚拟屏幕可用。", "The virtual screen is ready."))
        root -> no("root_only", "虚拟屏幕目前需要 Shizuku，仅有 Root 权限还不够。", "The virtual screen needs Shizuku. Root alone is not enough yet.")
        shizuku == ShizukuStatusCode.NOT_INSTALLED -> no("shizuku_not_installed", "请先安装 Shizuku。", "Install Shizuku first.")
        shizuku == ShizukuStatusCode.PERMISSION_DENIED -> no("shizuku_permission", "请在 Shizuku 中授权本应用。", "Allow this app in Shizuku.")
        else -> no("shizuku_not_running", "请先启动 Shizuku。", "Start Shizuku first.")
    }
}

/** App side: every call runs in the privileged process that opened the display. */
internal class RemoteVirtualScreenEngine(
    private val userId: Int,
    private val status: () -> VirtualScreenAvailability,
    private val connect: suspend () -> IOmnibotPrivilegedUserService?,
) : VirtualScreenEngine {
    // The display lives in this process; a newly bound one would know nothing about it.
    @Volatile private var host: IOmnibotPrivilegedUserService? = null

    override suspend fun availability(): VirtualScreenAvailability = withContext(Dispatchers.IO) { status() }

    override suspend fun open(spec: VirtualScreenSpec): VirtualScreenInfo = withContext(Dispatchers.IO) {
        val state = status()
        if (!state.available) throw VirtualScreenException(VirtualScreenException.UNAVAILABLE, state.message)
        val service = host?.takeIf { it.asBinder().isBinderAlive } ?: connect()
            ?: throw VirtualScreenException(VirtualScreenException.UNAVAILABLE, t("无法连接 Shizuku 服务。", "Could not connect to the Shizuku service."))
        host = service
        val reply = call(VirtualScreenRequest(
            VirtualScreenRequest.OPEN, width = spec.width, height = spec.height, densityDpi = spec.densityDpi,
        ))
        VirtualScreenInfo(reply.displayId, reply.width, reply.height, reply.densityDpi)
    }

    override suspend fun launch(packageName: String) {
        call(VirtualScreenRequest(VirtualScreenRequest.LAUNCH, packageName = packageName))
    }

    override suspend fun tap(x: Int, y: Int, durationMs: Long) {
        call(VirtualScreenRequest(VirtualScreenRequest.TAP, x = x, y = y, durationMs = durationMs))
    }

    override suspend fun swipe(fromX: Int, fromY: Int, toX: Int, toY: Int, durationMs: Long) {
        call(VirtualScreenRequest(VirtualScreenRequest.SWIPE, x = fromX, y = fromY, toX = toX, toY = toY, durationMs = durationMs))
    }

    override suspend fun text(value: String) {
        call(VirtualScreenRequest(VirtualScreenRequest.TEXT, text = value))
    }

    override suspend fun key(key: VirtualScreenKey) {
        call(VirtualScreenRequest(VirtualScreenRequest.KEY, key = key.name))
    }

    override suspend fun capture(maxSide: Int, quality: Int): VirtualScreenImage = remote { service ->
        val pipe = try {
            service.captureVirtualScreen(maxSide, quality)
        } catch (error: IllegalStateException) {
            // Binder carries only a few exception types, so the code travels in the message.
            throw screenError(error.message.orEmpty().substringBefore('|'), error.message.orEmpty().substringAfter('|'))
        }
        val jpeg = ParcelFileDescriptor.AutoCloseInputStream(pipe).use { it.readBytes() }
        val size = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(jpeg, 0, jpeg.size, size)
        if (size.outWidth <= 0) throw screenError(VirtualScreenException.FAILED, "Incomplete picture")
        VirtualScreenImage(jpeg, size.outWidth, size.outHeight)
    }

    override suspend fun elements(): List<VirtualScreenElement> =
        call(VirtualScreenRequest(VirtualScreenRequest.ELEMENTS)).elements.map { it.toElement() }

    override suspend fun foregroundPackage(): String? =
        call(VirtualScreenRequest(VirtualScreenRequest.FOREGROUND)).packageName

    override suspend fun visiblePackages(): Set<String> =
        call(VirtualScreenRequest(VirtualScreenRequest.VISIBLE)).visiblePackages
            ?: throw screenError(VirtualScreenException.BLOCKED_APP, "")

    override suspend fun close() {
        try {
            call(VirtualScreenRequest(VirtualScreenRequest.CLOSE))
        } catch (error: VirtualScreenException) {
            if (error.code != VirtualScreenException.NOT_OPEN) throw error
        }
        host = null
    }

    private suspend fun call(request: VirtualScreenRequest): VirtualScreenReply = remote { service ->
        val json = virtualScreenJson.encodeToString(VirtualScreenRequest.serializer(), request.copy(userId = userId))
        val reply = virtualScreenJson.decodeFromString(VirtualScreenReply.serializer(), service.virtualScreen(json))
        reply.errorCode?.let { throw screenError(it, reply.message) }
        reply
    }

    private suspend fun <T> remote(block: (IOmnibotPrivilegedUserService) -> T): T = withContext(Dispatchers.IO) {
        val service = host ?: throw screenError(VirtualScreenException.NOT_OPEN, "")
        try {
            block(service)
        } catch (error: RemoteException) {
            // Android removes the display together with the process that owned it.
            if (!service.asBinder().isBinderAlive) {
                host = null
                throw screenError(VirtualScreenException.NOT_OPEN, "")
            }
            throw VirtualScreenException(VirtualScreenException.FAILED, t("虚拟屏幕操作失败。", "The virtual screen action failed."), error)
        }
    }

    private fun screenError(code: String, detail: String): VirtualScreenException = when (code) {
        VirtualScreenException.NOT_OPEN -> VirtualScreenException(code, t("虚拟屏幕未打开。", "The virtual screen is not open."))
        VirtualScreenException.APP_NOT_FOUND -> VirtualScreenException(code, t("找不到可启动的应用。", "No app that can be opened was found."))
        VirtualScreenException.IN_USE -> VirtualScreenException(code, t("该应用已在主屏幕上打开，并会留在那里。如需在此使用，请先在主屏幕上关闭它：", "The app is open on the main screen and stays there. Close it there first to use it here: ") + detail)
        VirtualScreenException.BLOCKED_APP -> VirtualScreenException(code, t("虚拟屏幕上有受保护的页面，无法读取内容。", "A protected page is on the virtual screen, so its content cannot be read."))
        VirtualScreenException.INVALID -> VirtualScreenException(code, t("虚拟屏幕请求无效：", "Invalid virtual screen request: ") + detail)
        else -> VirtualScreenException(VirtualScreenException.FAILED, t("虚拟屏幕操作失败：", "The virtual screen action failed: ") + detail)
    }
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
