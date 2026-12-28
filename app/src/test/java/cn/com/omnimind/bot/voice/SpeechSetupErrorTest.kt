package cn.com.omnimind.bot.voice

import org.junit.Assert.assertEquals
import org.junit.Test

class SpeechSetupErrorTest {
    @Test
    fun `provider errors reach the user unchanged`() {
        val error = SpeechProviderException("configuration", "Choose a speech model first")
        assertEquals("Choose a speech model first", speechSetupError(error))
    }

    @Test
    fun `other errors do not leak their message`() {
        assertEquals(
            "voice scene is not configured (IllegalStateException)",
            speechSetupError(IllegalStateException("internal detail")),
        )
    }
}
