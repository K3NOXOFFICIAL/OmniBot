package cn.com.omnimind.bot.terminal

import android.app.Application
import android.app.Service
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.content.ServiceConnection
import androidx.core.content.ContextCompat
import com.rk.settings.WorkingMode
import com.rk.terminal.runtime.TerminalCommand
import com.rk.terminal.runtime.TerminalDistribution
import com.rk.terminal.runtime.TerminalProcessEnvironment
import com.rk.terminal.service.SessionService
import com.rk.terminal.service.HeadlessTerminalSessionClient
import com.termux.terminal.TerminalSession
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.Mockito
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [29], application = Application::class, manifest = Config.NONE)
class TerminalSessionServiceTest {
    private val application get() = RuntimeEnvironment.getApplication()
    private var previousApplication: Application? = null

    @Before
    fun initialize() {
        previousApplication = com.rk.libcommons.application
        com.rk.libcommons.application = application
    }

    @After
    fun restore() {
        com.rk.libcommons.application = previousApplication
    }

    @Test
    fun passiveLookupsNeverLaunchTerminalService() = runBlocking {
        assertNull(ReTerminalSessionBridge.getSession(application, "missing"))
        assertFalse(ReTerminalSessionBridge.stopSession(application, "missing"))
        assertNull(shadowOf(application).nextStartedService)
    }

    @Test
    fun cancellingColdStartUnbindsWithoutStartingForeground() = runBlocking {
        var binding: ServiceConnection? = null
        val waiting = object : ContextWrapper(application) {
            override fun getApplicationContext(): Context = this
            override fun bindService(service: Intent, conn: ServiceConnection, flags: Int): Boolean {
                binding = conn
                return true
            }

            override fun unbindService(conn: ServiceConnection) {
                assertSame(binding, conn)
                binding = null
            }
        }
        val startup = launch(start = CoroutineStart.UNDISPATCHED) {
            ReTerminalSessionBridge.ensureHeadlessSession(waiting, workingMode = WorkingMode.ANDROID)
        }
        assertNotNull(binding)
        startup.cancelAndJoin()
        assertNull(binding)
        assertNull(shadowOf(application).nextStartedService)
    }

    @Test
    fun firstSessionStartsForegroundAndFinalCloseReleasesIt() {
        val controller = Robolectric.buildService(SessionService::class.java).create()
        val service = controller.get()
        try {
            val binder = service.onBind(null) as SessionService.SessionBinder
            assertFalse(shadowOf(service).isLastForegroundNotificationAttached)
            assertNull(SessionService.runningBinder())

            // An interactive shell has no PTY until its view has been measured.
            val first = binder.createSession("first", application, WorkingMode.ANDROID)
            assertEquals(0, first.pid)
            assertSame(binder, SessionService.runningBinder())
            assertTrue(shadowOf(service).isLastForegroundNotificationAttached)
            val notification = requireNotNull(shadowOf(service).lastForegroundNotification)
            val openFlags = shadowOf(notification.contentIntent).savedIntent.flags
            assertTrue(openFlags and Intent.FLAG_ACTIVITY_SINGLE_TOP != 0)
            assertTrue(openFlags and Intent.FLAG_ACTIVITY_REORDER_TO_FRONT != 0)
            assertNotNull(shadowOf(application).nextStartedService)
            binder.createSession("second", application, WorkingMode.ANDROID)

            val access = binder.createHeadlessSession("first", application, WorkingMode.ANDROID)
            assertFalse(access.created)
            assertSame(first, access.session)
            assertEquals("second", binder.sessionState.value.selectedId)
            assertNull(shadowOf(application).nextStartedService)
            HeadlessTerminalSessionClient.onTextChanged(first)
            assertEquals(1L, access.outputRevision.value)
            HeadlessTerminalSessionClient.onSessionFinished(first)
            assertSame(first, binder.getSession("first"))
            binder.terminateSession("first")
            assertEquals(2L, access.outputRevision.value)
            HeadlessTerminalSessionClient.onTextChanged(first)
            assertEquals(2L, access.outputRevision.value)
            assertFalse(shadowOf(service).isForegroundStopped)
            binder.terminateSession("second")
            assertTrue(binder.sessionState.value.sessions.isEmpty())
            assertNull(SessionService.runningBinder())
            assertTrue(shadowOf(service).isForegroundStopped)
            assertTrue(shadowOf(service).isStoppedBySelf)
        } finally {
            controller.destroy()
        }
    }

    @Test
    fun detachedServiceExitReleasesItsRegistrationAndKeepsTheResultReadable() {
        val controller = Robolectric.buildService(SessionService::class.java).create()
        val service = controller.get()
        try {
            val binder = service.onBind(null) as SessionService.SessionBinder
            Mockito.mockConstruction(TerminalSession::class.java) { session, _ ->
                Mockito.`when`(session.getTranscriptText()).thenReturn("last output")
                Mockito.`when`(session.exitStatus).thenReturn(7)
                Mockito.`when`(session.pid).thenReturn(-1)
            }.use {
                val access = binder.createHeadlessSession(
                    "autostart_task", application, WorkingMode.ALPINE, closeOnDetachedExit = true
                )
                assertTrue(access.created)
                assertSame(access.session, binder.getSession(access.sessionId))
                HeadlessTerminalSessionClient.onTextChanged(access.session)
                HeadlessTerminalSessionClient.onSessionFinished(access.session)
                assertNull(binder.getSession(access.sessionId))
                assertNull(SessionService.runningBinder())
                assertTrue(shadowOf(service).isForegroundStopped)
                assertEquals("last output", access.session.getTranscriptText())
                assertEquals(7, access.session.exitStatus)
                Mockito.verify(access.session, Mockito.never()).finishIfRunning()
            }
        } finally {
            controller.destroy()
        }
    }

    @Test
    fun listenerTellsAnExitFromARequestedClose() {
        val controller = Robolectric.buildService(SessionService::class.java).create()
        val events = mutableListOf<String>()
        SessionService.headlessSessionListener = object : SessionService.HeadlessSessionListener {
            override fun onExited(id: String, session: TerminalSession) { events += "exit $id" }
            override fun onClosed(id: String) { events += "close $id" }
        }
        try {
            val binder = controller.get().onBind(null) as SessionService.SessionBinder
            Mockito.mockConstruction(TerminalSession::class.java).use {
                fun open(id: String) = binder.createHeadlessSession(
                    id, application, WorkingMode.ALPINE, closeOnDetachedExit = true
                ).session
                HeadlessTerminalSessionClient.onSessionFinished(open("crashed"))
                val stopped = open("stopped")
                binder.terminateSession("stopped")
                HeadlessTerminalSessionClient.onSessionFinished(stopped)
                open("all")
                binder.terminateAllSessions()
            }
            assertEquals(listOf("exit crashed", "close stopped", "close all"), events)
        } finally {
            SessionService.headlessSessionListener = null
            controller.destroy()
        }
    }

    private fun recordEvents(events: MutableList<String>) {
        SessionService.headlessSessionListener = object : SessionService.HeadlessSessionListener {
            override fun onExited(id: String, session: TerminalSession) { events += "exit $id" }
            override fun onClosed(id: String) { events += "close $id" }
            override fun onAllClosed() { events += "all closed" }
        }
    }

    @Test
    fun closeAllIsReportedEvenWithoutASession() {
        val controller = Robolectric.buildService(SessionService::class.java).create()
        val events = mutableListOf<String>()
        recordEvents(events)
        try {
            (controller.get().onBind(null) as SessionService.SessionBinder).terminateAllSessions()
            assertEquals(listOf("all closed"), events)
        } finally {
            SessionService.headlessSessionListener = null
            controller.destroy()
        }
    }

    @Test
    fun aSessionWhoseFirstCommandFailsIsDiscardedSilently() = runBlocking {
        val controller = Robolectric.buildService(SessionService::class.java).create()
        val events = mutableListOf<String>()
        recordEvents(events)
        try {
            val binder = controller.get().onBind(null) as SessionService.SessionBinder
            Mockito.mockConstruction(TerminalSession::class.java).use {
                val access = binder.createHeadlessSession(
                    "autostart_task", application, WorkingMode.ALPINE, closeOnDetachedExit = true
                )
                val failure = runCatching {
                    ReTerminalSessionBridge.sendFirstCommand(access) { error("disk full") }
                }.exceptionOrNull()
                assertEquals("disk full", failure?.message)
                assertNull(binder.getSession("autostart_task"))
                assertTrue(events.isEmpty())
            }
        } finally {
            SessionService.headlessSessionListener = null
            controller.destroy()
        }
    }

    /** Runs [block] with a session that was opened while Android refused the foreground start. */
    private fun withRefusedForeground(
        block: (SessionService, SessionService.SessionBinder, MutableList<String>, allow: () -> Unit) -> Unit
    ) {
        val controller = Robolectric.buildService(SessionService::class.java).create()
        val events = mutableListOf<String>()
        recordEvents(events)
        SessionService.hostKeepsForeground = true
        var refuse = true
        try {
            Mockito.mockStatic(ContextCompat::class.java) { call ->
                if (refuse && call.method.name == "startForegroundService") error("refused")
                call.callRealMethod()
            }.use {
                val binder = controller.get().onBind(null) as SessionService.SessionBinder
                binder.createSession("one", application, WorkingMode.ANDROID)
                assertFalse(shadowOf(controller.get()).isLastForegroundNotificationAttached)
                block(controller.get(), binder, events) { refuse = false }
            }
        } finally {
            SessionService.hostKeepsForeground = false
            controller.destroy()
            SessionService.headlessSessionListener = null
        }
    }

    @Test
    fun refusedForegroundIsRetriedWithTheNextSession() = withRefusedForeground { service, binder, _, allow ->
        allow()
        binder.createSession("two", application, WorkingMode.ANDROID)
        assertTrue(shadowOf(service).isLastForegroundNotificationAttached)
    }

    @Test
    fun refusedForegroundIsRetriedBeforeTheHostLeaves() = withRefusedForeground { service, _, _, allow ->
        allow()
        SessionService.releaseHost()
        assertTrue(shadowOf(service).isLastForegroundNotificationAttached)
        assertFalse(SessionService.hostKeepsForeground)
    }

    @Test
    fun sessionsThatDieWithTheServiceAreReportedAsClosed() = withRefusedForeground { service, _, events, _ ->
        SessionService.releaseHost()
        service.onDestroy()
        assertEquals(listOf("close one"), events)
    }

    @Test
    fun setupReplacementKeepsTheServiceAndIgnoresExitOfTheOldProcess() {
        val controller = Robolectric.buildService(SessionService::class.java).create()
        val service = controller.get()
        try {
            val binder = service.onBind(null) as SessionService.SessionBinder
            val setup = TerminalCommand(WorkingMode.ALPINE, setup = true)
            val first = binder.createSession(setup.id, application, setup.workingMode, setup)
            val second = binder.createSession(setup.id, application, setup.workingMode, setup)
            assertNotEquals(first.mHandle, second.mHandle)
            HeadlessTerminalSessionClient.onSessionFinished(first)
            assertSame(second, binder.getSession(setup.id))
            assertFalse(shadowOf(service).isForegroundStopped)
            HeadlessTerminalSessionClient.onSessionFinished(second)
            assertTrue(shadowOf(service).isForegroundStopped)
        } finally {
            controller.destroy()
        }
    }

    @Test
    fun shellEnvironmentKeepsSessionOverridesAndSkipsLinuxSetupForAndroid() {
        val env = TerminalProcessEnvironment.build(
            application, "test", TerminalDistribution.ubuntu,
            defaults = mapOf("HOME" to "/sdcard"),
            overrides = mapOf(" HOME " to "/root", "PROOT_NO_SECCOMP" to "1")
        )
        assertEquals("/root", env["HOME"])
        assertEquals("ubuntu", env["OMNIBOT_TERMINAL_DISTRIBUTION"])
        assertEquals("1", env["PROOT_NO_SECCOMP"])
        assertTrue(env.getValue("PROOT_TMP_DIR").endsWith("/test"))
        assertNotEquals("null", env["NATIVE_LIB_DIR"])
        val android = TerminalProcessEnvironment.build(application, "android", null)
        assertFalse("PROOT_TMP_DIR" in android)
        assertFalse("OMNIBOT_TERMINAL_DISTRIBUTION" in android)
        assertEquals(env["OMNIBOT_HOST_WORKSPACE"], android["OMNIBOT_HOST_WORKSPACE"])
    }

    @Test
    fun notificationExitReleasesEverySessionEvenWhileBound() {
        val controller = Robolectric.buildService(SessionService::class.java).create()
        val service = controller.get()
        try {
            val binder = service.onBind(null) as SessionService.SessionBinder
            binder.createSession("one", application, WorkingMode.ANDROID)
            binder.createSession("two", application, WorkingMode.ANDROID)
            binder.createSession("three", application, WorkingMode.ANDROID)
            assertEquals(listOf("one", "two", "three"), binder.sessionState.value.sessions.keys.toList())
            binder.createSession("two", application, WorkingMode.ANDROID)
            binder.terminateSession("two")
            assertEquals("three", binder.sessionState.value.selectedId)
            val exit = Intent(service, SessionService::class.java).setAction("ACTION_EXIT")
            assertEquals(Service.START_NOT_STICKY, service.onStartCommand(exit, 0, 2))
            assertTrue(binder.sessionState.value.sessions.isEmpty())
            assertNull(binder.getSession("one"))
            assertNull(binder.getSession("three"))
            assertNull(SessionService.runningBinder())
            assertTrue(shadowOf(service).isForegroundStopped)
        } finally {
            controller.destroy()
        }
    }
}
