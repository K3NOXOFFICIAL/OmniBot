package cn.com.omnimind.baselib.vscreen

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Test

class VirtualScreenGuardTest {
    private fun window(display: Int, flags: String, onScreen: Boolean = true, visible: Boolean = onScreen) = """
        |  Window #0 Window{c6386eb u0 a.b/a.b.Main}:
        |    mDisplayId=$display rootTaskId=1 mSession=Session{9f9e0a5 810:u0a10181}
        |    mAttrs={(0,0)(fillxfill) sim={adjust=pan} ty=BASE_APPLICATION fmt=TRANSLUCENT
        |      fl=$flags
        |      pfl=NO_MOVE_ANIMATION FIT_INSETS_CONTROLLED
        |      bhv=DEFAULT}
        |    isOnScreen=$onScreen
        |    isVisible=$visible
        |""".trimMargin()

    private fun dump(vararg windows: String) =
        "WINDOW MANAGER WINDOWS (dumpsys window windows)\n" + windows.joinToString("") + "\n  mGlobalConfiguration={1.0}\n"

    private val open = dump(window(0, "SECURE"), window(7, "LAYOUT_IN_SCREEN SPLIT_TOUCH"))
    private val secure = dump(window(7, "LAYOUT_IN_SCREEN SECURE SPLIT_TOUCH"), window(7, "LAYOUT_IN_SCREEN"))

    @Test
    fun onlyVisibleProtectedWindowsOfTheDisplayCount() {
        assertEquals(true, VirtualScreenRules.hasProtectedWindow(secure, 7))
        assertEquals(false, VirtualScreenRules.hasProtectedWindow(open, 7))
        assertEquals(true, VirtualScreenRules.hasProtectedWindow(open, 0))
        assertEquals(false, VirtualScreenRules.hasProtectedWindow(dump(window(7, "SECURE", onScreen = false)), 7))
        // A window that is leaving or arriving still shows.
        assertEquals(true, VirtualScreenRules.hasProtectedWindow(dump(window(7, "SECURE", onScreen = true, visible = false)), 7))
        assertEquals(true, VirtualScreenRules.hasProtectedWindow(dump(window(7, "81812100")), 7))
        assertEquals(false, VirtualScreenRules.hasProtectedWindow(dump(window(7, "81810100")), 7))
    }

    @Test
    fun unclearWindowListsStayUndetermined() {
        val plain = window(7, "SPLIT_TOUCH")
        assertNull(VirtualScreenRules.hasProtectedWindow("", 7))
        assertNull(VirtualScreenRules.hasProtectedWindow(dump(), 7))
        assertNull(VirtualScreenRules.hasProtectedWindow(dump(plain).substringBefore("  mGlobalConfiguration"), 7))
        assertNull(VirtualScreenRules.hasProtectedWindow(dump(plain.replace("mDisplayId=7", "")), 7))
        assertNull(VirtualScreenRules.hasProtectedWindow(dump(plain.replace(" fl=", " flags=")), 7))
        // Missing visibility counts as visible.
        assertEquals(true, VirtualScreenRules.hasProtectedWindow(dump(window(7, "SECURE", false).replace("isVisible", "shown")), 7))
    }

    private fun app(owner: String, activity: String? = owner, display: Int = 7, shown: Boolean = true) =
        window(display, "SPLIT_TOUCH", shown).replaceFirst("\n    mAttrs",
            "\n    mOwnerUid=10181 showForAllUsers=false package=$owner appop=NONE\n    mAttrs") +
            activity?.let { "    mActivityRecord=ActivityRecord{205c285 u0 $it/.Main t12}\n" }.orEmpty()

    private fun visible(vararg windows: String) = VirtualScreenRules.visiblePackages(dump(*windows), 7)

    @Test
    fun everyVisibleAppIsListed() {
        // A translucent chooser over an app, with a covered app below and one on the main display.
        assertEquals(setOf("com.android.intentresolver", "com.bank"), visible(
            app("com.android.intentresolver"), app("com.bank"), app("covered.app", shown = false), app("main.app", display = 0)))
        // Two panes of one task that belong to different apps.
        assertEquals(setOf("left.app", "right.app"), visible(app("left.app"), app("right.app")))
        // A splash screen or an overlay belongs to another package than the activity.
        assertEquals(setOf("system.ui", "a.b", "overlay.app"), visible(app("system.ui", "a.b"), app("overlay.app", activity = null)))
        assertEquals(emptySet<String>(), visible(app("main.app", display = 0)))
    }

    @Test
    fun unclearVisibleAppsStayUndetermined() {
        val plain = app("a.b")
        assertNull(VirtualScreenRules.visiblePackages("", 7))
        assertNull(VirtualScreenRules.visiblePackages(dump(plain).substringBefore("  mGlobalConfiguration"), 7))
        assertNull(visible(plain, plain.replace("package=", "owner=")))
        assertNull(visible(plain, plain.replace("mDisplayId=7", "")))
        assertNull(visible(plain.replace("ActivityRecord{", "Record{")))
        assertEquals(setOf("a.b"), visible(app("a.b", shown = false).replace("isVisible", "shown")))
    }

    private fun blocked(block: () -> Unit) =
        assertEquals(VirtualScreenException.BLOCKED_APP, assertThrows(VirtualScreenException::class.java) { block() }.code)

    @Test
    fun protectedContentIsNeitherReadNorReturned() {
        var reads = 0
        blocked { VirtualScreenRules.unprotected(7, { secure }) { reads++ } }
        blocked { VirtualScreenRules.unprotected(7, { "" }) { reads++ } }
        blocked { VirtualScreenRules.unprotected(7, { error("no answer") }) { reads++ } }
        assertEquals(0, reads)
        val states = ArrayDeque(listOf(open, secure))
        blocked { VirtualScreenRules.unprotected(7, { states.removeFirst() }) { reads++ } }
        assertEquals(1, reads)
        assertEquals("text", VirtualScreenRules.unprotected(7, { open }) { "text" })
    }

    private fun task(name: String?, visible: Boolean = false, vararg ids: Int = intArrayOf(1)) =
        VirtualScreenTask(0, ids.toList(), setOfNotNull(name), name, visible)

    private fun inUse(vararg tasks: VirtualScreenTask, canReturn: Boolean = true): Boolean = try {
        VirtualScreenRules.requireFree(tasks.toList(), "a.b", canReturn)
        false
    } catch (error: VirtualScreenException) {
        assertEquals(VirtualScreenException.IN_USE, error.code)
        true
    }

    @Test
    fun appInFrontOnTheMainDisplayIsInUse() {
        assertEquals(true, inUse(task("a.b", visible = true), task("home")))
        assertEquals(true, inUse(task("other", visible = true), task("a.b", visible = true)))
        // Screen off: nothing is visible, but the first task is what the user returns to.
        assertEquals(true, inUse(task(null), task("a.b"), task("home")))
        assertEquals(false, inUse(task("home", visible = true), task("a.b")))
        assertEquals(false, inUse(task("home", visible = true)))
    }

    @Test
    fun backgroundAppNeedsAWayBack() {
        assertEquals(true, inUse(task("home", visible = true), task("a.b"), canReturn = false))
        assertEquals(false, inUse(task("home", visible = true), canReturn = false))
    }

    @Test
    fun tasksFromTheMainDisplayAreReturnedNotRemoved() {
        val taken = task("a.b", true, 12, 11)
        val own = task("a.b", true, 13)
        assertEquals(listOf(taken), VirtualScreenRules.borrowed(listOf(own, taken), setOf(11, 5)))
    }
}
