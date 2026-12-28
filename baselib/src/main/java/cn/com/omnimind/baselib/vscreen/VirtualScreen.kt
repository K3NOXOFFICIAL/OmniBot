package cn.com.omnimind.baselib.vscreen

/**
 * One private display on which an agent can use other apps while the user keeps
 * the main screen. The engine runs with Shizuku or root rights and only moves
 * pixels and input. Permission, ownership and blocked apps belong to the
 * controller in the app, which is the only caller.
 *
 * Coordinates are pixels of the virtual display. Calls throw
 * [VirtualScreenException] with a stable [VirtualScreenException.code].
 */
interface VirtualScreenEngine {
    /** Whether Shizuku or root and the Android version allow a virtual display. */
    suspend fun availability(): VirtualScreenAvailability

    /** Creates the display, or returns the open one. */
    suspend fun open(spec: VirtualScreenSpec = VirtualScreenSpec()): VirtualScreenInfo

    /** Starts the launcher activity of [packageName] on the display, never on the main screen. */
    suspend fun launch(packageName: String)

    suspend fun tap(x: Int, y: Int, durationMs: Long = 0)
    suspend fun swipe(fromX: Int, fromY: Int, toX: Int, toY: Int, durationMs: Long = 300)

    /** Types any Unicode text into the focused field of the virtual display. */
    suspend fun text(value: String)
    suspend fun key(key: VirtualScreenKey)

    /** The current picture as JPEG, its longer side at most [maxSide] pixels. */
    suspend fun capture(maxSide: Int = 1280, quality: Int = 80): VirtualScreenImage

    /** Visible elements with text or an action, in reading order. Password text is never included. */
    suspend fun elements(): List<VirtualScreenElement>

    /** The package in front on the virtual display, or null. */
    suspend fun foregroundPackage(): String?

    /**
     * Every package with a visible activity or window on the display, also
     * behind a dialog or in a second pane. Pictures and elements show them all.
     */
    suspend fun visiblePackages(): Set<String> = setOfNotNull(foregroundPackage())

    /**
     * Closes the display and the tasks on it. Safe to call twice. Ends a running call, which then fails
     * with NOT_OPEN. Throws FAILED while the display stays open, so that the caller can try again.
     */
    suspend fun close()
}

data class VirtualScreenAvailability(val available: Boolean, val code: String, val message: String)

data class VirtualScreenSpec(val width: Int = 1080, val height: Int = 2400, val densityDpi: Int = 420)

data class VirtualScreenInfo(val displayId: Int, val width: Int, val height: Int, val densityDpi: Int)

class VirtualScreenImage(val jpeg: ByteArray, val width: Int, val height: Int)

data class VirtualScreenElement(
    val text: String,
    val description: String,
    val resourceId: String,
    val className: String,
    val left: Int,
    val top: Int,
    val right: Int,
    val bottom: Int,
    val clickable: Boolean,
    val editable: Boolean,
    val scrollable: Boolean,
    val checked: Boolean?,
    val password: Boolean,
)

enum class VirtualScreenKey { BACK, HOME, ENTER, DELETE, RECENTS }

class VirtualScreenException(val code: String, message: String, cause: Throwable? = null) :
    Exception(message, cause) {
    companion object {
        const val UNAVAILABLE = "unavailable"
        const val DISABLED = "disabled"
        const val NOT_OPEN = "not_open"
        const val USER_CONTROL = "user_control"
        const val IN_USE = "in_use"
        const val BLOCKED_APP = "blocked_app"
        const val APP_NOT_FOUND = "app_not_found"
        const val INVALID = "invalid"
        const val FAILED = "failed"
    }
}
