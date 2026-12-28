package cn.com.omnimind.bot.task.runtime

import android.app.Application
import android.app.Service
import android.content.pm.ServiceInfo
import java.io.File
import javax.xml.parsers.DocumentBuilderFactory
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.w3c.dom.Element

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, manifest = Config.NONE)
class TaskRuntimeServiceTest {
    private val application = RuntimeEnvironment.getApplication()

    @Test
    fun `Android sets no time limit for the service of a task`() {
        val manifest = listOf("src/main/AndroidManifest.xml", "app/src/main/AndroidManifest.xml").map(::File).first(File::exists)
        val services = DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(manifest).getElementsByTagName("service")
        val service = (0 until services.length).map { services.item(it) as Element }
            .single { it.getAttribute("android:name") == TaskRuntimeService::class.java.name }
        // dataSync and mediaProcessing end after 6 hours, shortService after 3 minutes.
        assertEquals("specialUse", service.getAttribute("android:foregroundServiceType"))

        TaskRuntime.start(application, "typed")
        val running = Robolectric.buildService(TaskRuntimeService::class.java).create()
        assertEquals(ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE, running.get().foregroundServiceType)
        TaskRuntime.finish(application, "typed")
        running.destroy()
    }

    @Test
    fun `Android restarts the service of a killed process and it stays while a task is active`() {
        TaskRuntime.start(application, "restored")
        val service = Robolectric.buildService(TaskRuntimeService::class.java).create()
        assertEquals(Service.START_STICKY, service.get().onStartCommand(null, 0, 1))
        assertFalse(shadowOf(service.get()).isStoppedBySelf)
        TaskRuntime.finish(application, "restored")
        assertTrue(shadowOf(service.get()).isStoppedBySelf)
        service.destroy()
    }

    @Test
    fun `a service that ended during a task is asked for again`() {
        TaskRuntime.start(application, "long")
        while (shadowOf(application).nextStartedService != null) Unit
        TaskRuntime.ensureService(application)
        assertEquals(TaskRuntimeService::class.java.name, shadowOf(application).nextStartedService.component?.className)
        TaskRuntime.finish(application, "long")
        TaskRuntime.ensureService(application)
        assertEquals(null, shadowOf(application).nextStartedService)
    }
}
