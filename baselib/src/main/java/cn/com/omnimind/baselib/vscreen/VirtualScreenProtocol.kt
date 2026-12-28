package cn.com.omnimind.baselib.vscreen

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/** One call from the app to the privileged process. Unused fields keep their defaults. */
@Serializable
internal data class VirtualScreenRequest(
    val op: String,
    val userId: Int = 0,
    val width: Int = 0,
    val height: Int = 0,
    val densityDpi: Int = 0,
    val packageName: String = "",
    val x: Int = 0,
    val y: Int = 0,
    val toX: Int = 0,
    val toY: Int = 0,
    val durationMs: Long = 0,
    val text: String = "",
    val key: String = "",
) {
    // The generated toString would carry typed text into logs.
    override fun toString(): String = "VirtualScreenRequest(op=$op)"

    companion object {
        const val OPEN = "open"
        const val LAUNCH = "launch"
        const val TAP = "tap"
        const val SWIPE = "swipe"
        const val TEXT = "text"
        const val KEY = "key"
        const val ELEMENTS = "elements"
        const val FOREGROUND = "foreground"
        const val VISIBLE = "visible"
        const val CLOSE = "close"
    }
}

@Serializable
internal data class VirtualScreenReply(
    val errorCode: String? = null,
    val message: String = "",
    val displayId: Int = -1,
    val width: Int = 0,
    val height: Int = 0,
    val densityDpi: Int = 0,
    val packageName: String? = null,
    val elements: List<ElementDto> = emptyList(),
    /** Null when the call did not ask for it, so a missing answer never reads as "nothing visible". */
    val visiblePackages: Set<String>? = null,
)

@Serializable
internal data class ElementDto(
    val text: String = "",
    val description: String = "",
    val resourceId: String = "",
    val className: String = "",
    val left: Int,
    val top: Int,
    val right: Int,
    val bottom: Int,
    val clickable: Boolean = false,
    val editable: Boolean = false,
    val scrollable: Boolean = false,
    val checked: Boolean? = null,
    val password: Boolean = false,
) {
    fun toElement() = VirtualScreenElement(
        text, description, resourceId, className, left, top, right, bottom,
        clickable, editable, scrollable, checked, password,
    )
}

internal val virtualScreenJson = Json { ignoreUnknownKeys = true }

/** Decisions without Android state, shared by both processes. */
internal object VirtualScreenRules {
    const val MAX_TEXT = 10_000
    const val MAX_GESTURE_MS = 5_000L
    const val MAX_KEY_TEXT = 200
    private const val MAX_ELEMENTS = 400
    private const val MAX_ELEMENT_TEXT = 500
    // The reply travels in one binder transaction of about 1 MB, two bytes per character.
    private const val MAX_ELEMENTS_CHARS = 150_000
    private const val ROW_PX = 24
    private val packagePattern = Regex("[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z][A-Za-z0-9_]*)+")

    private val windowHeader = Regex("^  \\S.* #\\d+ Window\\{")
    private val windowDisplay = Regex("^\\s+mDisplayId=(\\d+)")
    private val windowFlags = Regex("^\\s+fl=(.*)")
    private val windowPackage = Regex("^\\s+mOwnerUid=.* package=(\\S+)")
    private const val ACTIVITY_RECORD = "mActivityRecord="
    private val activityPackage = Regex("mActivityRecord=ActivityRecord\\{\\S+ u\\d+ ([^\\s/]+)/")
    private const val FLAG_SECURE = 0x2000L

    private const val PUBLIC = 1 shl 0
    private const val OWN_CONTENT_ONLY = 1 shl 3
    private const val SUPPORTS_TOUCH = 1 shl 6
    private const val DESTROY_CONTENT_ON_REMOVAL = 1 shl 8
    private const val TRUSTED = 1 shl 10
    private const val OWN_DISPLAY_GROUP = 1 shl 11
    private const val TOUCH_FEEDBACK_DISABLED = 1 shl 13
    private const val OWN_FOCUS = 1 shl 14
    private const val DEVICE_DISPLAY_GROUP = 1 shl 15
    private const val STEAL_TOP_FOCUS_DISABLED = 1 shl 16

    /**
     * Flag sets from best to plainest; the first one Android accepts wins. FLAG_SECURE (1 shl 2) and
     * ALWAYS_UNLOCKED (1 shl 12) are left out on purpose: protected windows stay black and the
     * lock screen stays in force.
     */
    fun displayFlags(sdk: Int): List<Int> {
        val basic = PUBLIC or OWN_CONTENT_ONLY or SUPPORTS_TOUCH or DESTROY_CONTENT_ON_REMOVAL
        val grouped = basic or TRUSTED or OWN_DISPLAY_GROUP or TOUCH_FEEDBACK_DISABLED
        val focused = grouped or OWN_FOCUS or DEVICE_DISPLAY_GROUP
        return buildList {
            if (sdk >= 35) add(focused or STEAL_TOP_FOCUS_DISABLED)
            if (sdk >= 34) add(focused)
            if (sdk >= 33) {
                add(grouped)
                add(basic or TRUSTED)
            }
            add(basic)
        }
    }

    fun validPackage(name: String): Boolean = packagePattern.matches(name)

    /** First launcher activity of [packageName] in the output of `cmd package query-activities --brief`. */
    fun launcherComponent(output: String, packageName: String): String? =
        output.lineSequence().map { it.trim() }.firstOrNull { it.startsWith("$packageName/") && ' ' !in it }

    /**
     * Whether a visible window on [displayId] has FLAG_SECURE, from `dumpsys window windows`.
     * Null when the text is incomplete or a window lacks its display or flags.
     */
    fun hasProtectedWindow(dump: String, displayId: Int): Boolean? {
        var protected = false
        for (block in displayWindows(dump, displayId) ?: return null) {
            val flags = block.firstNotNullOfOrNull { windowFlags.find(it) }?.groupValues?.get(1)?.split(' ') ?: return null
            if (!isHidden(block) && flags.any(::isSecureFlag)) protected = true
        }
        return protected
    }

    /**
     * Every package with a visible window on [displayId], from the same dump: the owner of the window and
     * the app of its activity. Null when the text is incomplete or a visible window does not name them.
     */
    fun visiblePackages(dump: String, displayId: Int): Set<String>? {
        val packages = LinkedHashSet<String>()
        for (block in displayWindows(dump, displayId) ?: return null) {
            if (isHidden(block)) continue
            packages += block.firstNotNullOfOrNull { windowPackage.find(it) }?.groupValues?.get(1) ?: return null
            val activity = block.firstOrNull { ACTIVITY_RECORD in it } ?: continue
            packages += activityPackage.find(activity)?.groupValues?.get(1) ?: return null
        }
        return packages
    }

    // A window that is leaving or arriving still shows, and missing visibility counts as visible.
    private fun isHidden(window: List<String>): Boolean =
        window.any { it.trim() == "isOnScreen=false" } && window.any { it.trim() == "isVisible=false" }

    /** The lines of each window on [displayId]. Null when the text is cut off or a window lacks its display. */
    private fun displayWindows(dump: String, displayId: Int): List<List<String>>? {
        val blocks = ArrayList<MutableList<String>>()
        var complete = false
        for (line in dump.lineSequence()) {
            // The first line after the window lists. Without it the dump was cut off.
            if (line.startsWith("  mGlobalConfiguration=")) {
                complete = true
                break
            }
            if (windowHeader.containsMatchIn(line)) blocks += ArrayList<String>() else blocks.lastOrNull()?.add(line)
        }
        if (!complete || blocks.isEmpty()) return null
        return blocks.filter { block ->
            val display = block.firstNotNullOfOrNull { windowDisplay.find(it) }?.groupValues?.get(1)?.toIntOrNull() ?: return null
            display == displayId
        }
    }

    // Names on AOSP; a hex number stands for flags a build has no name for.
    private fun isSecureFlag(flag: String): Boolean = flag == "SECURE" || flag == "FLAG_SECURE" ||
        flag.removePrefix("0x").removePrefix("#").toLongOrNull(16)?.let { it and FLAG_SECURE != 0L } == true

    /** Runs [read] only while no protected window shows, and drops its result if one came up meanwhile. */
    fun <T> unprotected(displayId: Int, dump: () -> String, read: () -> T): T {
        fun check() {
            val state = runCatching { hasProtectedWindow(dump(), displayId) }.getOrNull()
            if (state != false) throw VirtualScreenException(
                VirtualScreenException.BLOCKED_APP,
                if (state == null) "The window protection could not be checked" else "A protected window is visible",
            )
        }
        check()
        return read().also { check() }
    }

    /**
     * Refuses an app the user has in front on the main display, also with the screen off or in split screen.
     * A background task is fine only if it can go back there on close ([canReturn]).
     */
    fun requireFree(mainTasks: List<VirtualScreenTask>, packageName: String, canReturn: Boolean) {
        val inUse = mainTasks.any { packageName in it.packages && (inFront(mainTasks, it) || !canReturn) }
        if (inUse) throw VirtualScreenException(VirtualScreenException.IN_USE, packageName)
    }

    /** With the screen off nothing is visible, but the first task is what the user returns to. */
    fun inFront(mainTasks: List<VirtualScreenTask>, task: VirtualScreenTask): Boolean =
        task.visible || task === mainTasks.firstOrNull { it.topPackage != null }

    /** Tasks Android took from the main display, for example of a singleTask app. They are the user's. */
    fun borrowed(tasks: List<VirtualScreenTask>, mainTaskIds: Set<Int>): List<VirtualScreenTask> =
        tasks.filter { task -> task.taskIds.any { it in mainTaskIds } }

    /** Size with the longer side at most [maxSide]; never enlarges. */
    fun scaledSize(width: Int, height: Int, maxSide: Int): Pair<Int, Int> {
        val longer = maxOf(width, height)
        if (longer <= maxSide) return width to height
        return (width.toLong() * maxSide / longer).toInt().coerceAtLeast(1) to
            (height.toLong() * maxSide / longer).toInt().coerceAtLeast(1)
    }

    fun typeableByKeys(value: String): Boolean = value.length <= MAX_KEY_TEXT && value.all { it in ' '..'~' }

    /** Field content after typing [value] over the selection, and the new cursor position. */
    fun insert(current: String, start: Int, end: Int, value: String): Pair<String, Int> {
        val valid = start in 0..current.length && end in 0..current.length
        val from = if (valid) minOf(start, end) else current.length
        val to = if (valid) maxOf(start, end) else current.length
        return current.replaceRange(from, to, value) to from + value.length
    }

    /** Clips to the display, drops empty nodes, hides password text and sorts in reading order. */
    fun elements(nodes: List<ElementDto>, width: Int, height: Int): List<ElementDto> {
        var chars = 0
        return nodes.asSequence().map {
            it.copy(
                text = if (it.password) "" else it.text.take(MAX_ELEMENT_TEXT),
                description = it.description.take(MAX_ELEMENT_TEXT),
                resourceId = it.resourceId.take(MAX_ELEMENT_TEXT),
                className = it.className.take(MAX_ELEMENT_TEXT),
                left = it.left.coerceIn(0, width),
                top = it.top.coerceIn(0, height),
                right = it.right.coerceIn(0, width),
                bottom = it.bottom.coerceIn(0, height),
            )
        }.filter {
            it.right > it.left && it.bottom > it.top && (it.text.isNotBlank() || it.description.isNotBlank() ||
                it.clickable || it.editable || it.scrollable || it.checked != null || it.password)
        }.distinct().sortedWith(compareBy({ it.top / ROW_PX }, { it.left }, { it.top }))
            .take(MAX_ELEMENTS)
            .takeWhile {
                chars += it.text.length + it.description.length + it.resourceId.length + it.className.length + 200
                chars <= MAX_ELEMENTS_CHARS
            }.toList()
    }
}
