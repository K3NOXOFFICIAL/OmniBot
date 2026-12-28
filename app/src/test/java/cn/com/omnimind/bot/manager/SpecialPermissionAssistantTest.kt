package cn.com.omnimind.bot.manager

import android.app.Application
import android.app.role.RoleManager
import android.provider.Settings
import io.flutter.plugin.common.MethodChannel
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.Mockito.mock
import org.mockito.Mockito.verify
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = Application::class, manifest = Config.NONE, sdk = [34])
class SpecialPermissionAssistantTest {
    private val application = RuntimeEnvironment.getApplication()
    private val manager = SpecialPermissionManager(application)

    @Test
    fun `the assistant status follows the assistant role`() {
        val roles = shadowOf(application.getSystemService(RoleManager::class.java))
        for (held in listOf(false, true)) {
            if (held) roles.addHeldRole(RoleManager.ROLE_ASSISTANT)
            val result = mock(MethodChannel.Result::class.java)
            manager.isDefaultAssistant(result)
            verify(result).success(held)
        }
    }

    @Test
    fun `the assistant button opens the voice input settings`() {
        manager.openAssistantSettings(mock(MethodChannel.Result::class.java))
        assertEquals(Settings.ACTION_VOICE_INPUT_SETTINGS, shadowOf(application).nextStartedActivity.action)
    }
}
