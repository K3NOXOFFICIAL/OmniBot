package cn.com.omnimind.bot.assistant

import android.app.Application
import android.content.ComponentName
import android.content.Intent
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class AssistantLaunchTest {
    @Test
    fun `only the session launch is authorized and only once`() {
        val launch = AssistantLaunch.authorize(Intent())
        assertFalse(AssistantLaunch.consume(null))
        assertFalse(AssistantLaunch.consume(Intent(Intent.ACTION_ASSIST)))
        assertFalse(AssistantLaunch.consume(Intent(launch).apply { extras!!.keySet().forEach { putExtra(it, "guess") } }))
        assertTrue(AssistantLaunch.consume(launch))
        assertFalse(AssistantLaunch.consume(launch))
    }

    @Test
    fun `other apps cannot start the assistant activity`() {
        val context = RuntimeEnvironment.getApplication()
        val activity = ComponentName(context, AssistantActivity::class.java)
        assertFalse(context.packageManager.getActivityInfo(activity, 0).exported)
    }
}
