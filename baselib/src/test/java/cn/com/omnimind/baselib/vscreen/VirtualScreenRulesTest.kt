package cn.com.omnimind.baselib.vscreen

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class VirtualScreenRulesTest {
    @Test
    fun displayIsNeverSecureOrUnlockedAndGetsPlainerStepByStep() {
        for (sdk in 30..37) {
            val ladder = VirtualScreenRules.displayFlags(sdk)
            assertTrue(ladder.all { it and (1 shl 2) == 0 && it and (1 shl 12) == 0 && it and (1 shl 3) != 0 })
            assertEquals(ladder.sortedByDescending { Integer.bitCount(it) }, ladder)
        }
        assertEquals(1, VirtualScreenRules.displayFlags(30).size)
        assertTrue(VirtualScreenRules.displayFlags(33).first() and (1 shl 10) != 0)
        assertTrue(VirtualScreenRules.displayFlags(33).none { it and (1 shl 14) != 0 })
        assertTrue(VirtualScreenRules.displayFlags(34).first() and (1 shl 14) != 0)
    }

    @Test
    fun packageNamesCannotCarryShellSyntaxOrOptions() {
        assertTrue(VirtualScreenRules.validPackage("com.android.settings"))
        listOf("", "settings", "--user", "a.b;reboot", "a.b c", "a.b/.C", "a..b").forEach {
            assertFalse(it, VirtualScreenRules.validPackage(it))
        }
    }

    @Test
    fun launcherComponentBelongsToTheExactPackage() {
        val output = "1 activities found:\n  Activity #0:\n    priority=0 preferredOrder=0\n    com.a.bc/.Other\n    com.a.b/.Main\n"
        assertEquals("com.a.b/.Main", VirtualScreenRules.launcherComponent(output, "com.a.b"))
        assertNull(VirtualScreenRules.launcherComponent("No activities found", "com.a.b"))
    }

    @Test
    fun picturesShrinkButNeverGrow() {
        assertEquals(576 to 1280, VirtualScreenRules.scaledSize(1080, 2400, 1280))
        assertEquals(1080 to 2400, VirtualScreenRules.scaledSize(1080, 2400, 4096))
        assertEquals(1280 to 576, VirtualScreenRules.scaledSize(2400, 1080, 1280))
    }

    @Test
    fun onlyShortPlainTextUsesKeys() {
        assertTrue(VirtualScreenRules.typeableByKeys("Hello ~ 1"))
        listOf("Grüße", "你好", "a\nb", "a".repeat(201)).forEach { assertFalse(VirtualScreenRules.typeableByKeys(it)) }
    }

    @Test
    fun insertReplacesTheSelectionOrAppends() {
        assertEquals("aXd" to 2, VirtualScreenRules.insert("abcd", 3, 1, "X"))
        assertEquals("abX" to 3, VirtualScreenRules.insert("ab", -1, -1, "X"))
        assertEquals("你好" to 2, VirtualScreenRules.insert("", 0, 0, "你好"))
    }

    @Test
    fun elementsHidePasswordsDropNoiseAndReadLikeText() {
        val nodes = listOf(
            node("below", 0, 300), node("right", 500, 104), node("left", 0, 110), node("", 0, 0),
            node("secret", 0, 500).copy(password = true, editable = true), node("outside", 2000, 0),
        )
        val result = VirtualScreenRules.elements(nodes, 1080, 2400)
        assertEquals(listOf("left", "right", "below", ""), result.map { it.text })
        assertTrue(result.last().password)
    }

    @Test
    fun elementsStayBelowTheBinderLimit() {
        val long = "你".repeat(5_000)
        val nodes = List(3_000) { node(long, 0, it).copy(description = long) }
        val json = virtualScreenJson.encodeToString(
            VirtualScreenReply.serializer(), VirtualScreenReply(elements = VirtualScreenRules.elements(nodes, 1080, 4000)),
        )
        assertTrue(json.length * 2 < 900_000)
    }

    @Test
    fun typedTextNeverReachesALogLine() {
        assertFalse("secret" in VirtualScreenRequest(VirtualScreenRequest.TEXT, text = "secret").toString())
    }

    private fun node(text: String, left: Int, top: Int) = ElementDto(text = text, left = left, top = top, right = left + 100, bottom = top + 50)
}
