package cn.com.omnimind.bot.agent

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.SharedPreferences
import cn.com.omnimind.bot.agent.runtime.AcpAgentProfileStore
import cn.com.omnimind.bot.agent.runtime.AgentRuntimeManager
import cn.com.omnimind.bot.agent.runtime.NaConversationAccess
import cn.com.omnimind.bot.webchat.ConversationDomainService
import cn.com.omnimind.bot.webchat.WebAgentRunApproval
import cn.com.omnimind.bot.webchat.WebAgentRunBridge
import cn.com.omnimind.bot.webchat.WebAgentRunOutcome
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import java.util.concurrent.ConcurrentHashMap
import kotlin.concurrent.thread
import org.junit.Assert.*
import org.junit.Test
import org.mockito.Mockito.*

class WorkspaceScheduledTaskReliabilityTest {
    private val context = mock(Context::class.java)
    private val alarms = mock(AlarmManager::class.java)
    private val storage = ConcurrentHashMap<String, String>()
    private var runResponse: Map<String, Any?> = emptyMap()
    private val bridge = mock(WebAgentRunBridge::class.java) {
        if (it.method.name == "startRun") {
            // onOutcome is the last argument: Mockito leaves out the continuation.
            @Suppress("UNCHECKED_CAST")
            val listener = it.arguments.last() as (WebAgentRunOutcome, String?) -> Unit
            report(listener)
            runResponse
        } else null
    }
    /** What the bridge tells the scheduler about the run. */
    private var report: (((WebAgentRunOutcome, String?) -> Unit)) -> Unit = {}
    @Volatile private var readDelayMs = 0L

    init {
        val prefs = mock(SharedPreferences::class.java)
        val editor = mock(SharedPreferences.Editor::class.java)
        `when`(context.applicationContext).thenReturn(context)
        `when`(context.getSharedPreferences(anyString(), anyInt())).thenReturn(prefs)
        `when`(context.getSystemService(Context.ALARM_SERVICE))
            .thenReturn(alarms)
        `when`(prefs.getString(anyString(), nullable(String::class.java))).thenAnswer {
            val value = storage[it.getArgument<String>(0)]
            Thread.sleep(readDelayMs)
            value ?: it.getArgument<String?>(1)
        }
        `when`(prefs.edit()).thenReturn(editor)
        `when`(editor.putString(anyString(), nullable(String::class.java))).thenAnswer {
            it.getArgument<String?>(1)?.let { value -> storage[it.getArgument(0)] = value }
            editor
        }
    }

    private fun withPendingIntents(block: () -> Unit) {
        mockStatic(PendingIntent::class.java).use { pending ->
            pending.`when`<PendingIntent> {
                PendingIntent.getBroadcast(any(), anyInt(), any(), anyInt())
            }.thenReturn(mock(PendingIntent::class.java))
            block()
        }
    }

    /** Fires the alarm; [duringRun] runs while the task executes, and may throw to fail the launch. */
    private fun fire(taskId: String, duringRun: () -> Unit) = fire(taskId, false, duringRun)

    private fun fire(taskId: String, runNow: Boolean, duringRun: () -> Unit) {
        val settings = withSettings().defaultAnswer {
            if (it.method.name == "createConversation") {
                duringRun()
                mapOf("id" to 7L)
            } else {
                null
            }
        }
        val scheduler = WorkspaceScheduledTaskScheduler(context)
        WorkspaceScheduledTaskScheduler::class.java.getDeclaredField("agentRunBridge\$delegate")
            .apply { isAccessible = true }
            .set(scheduler, lazyOf(bridge))
        mockConstruction(ConversationDomainService::class.java, settings).use {
            scheduler.onAlarmTriggered(taskId, runNow)
        }
    }

    private fun input(id: String, vararg extra: Pair<String, Any?>) = mapOf<String, Any?>(
        "taskId" to id, "title" to id, "subagentPrompt" to "Return cerulean.",
        "scheduleType" to "countdown", "countdownMinutes" to 60,
    ) + extra

    private fun scheduler() = WorkspaceScheduledTaskScheduler(context)
    private fun task(id: String) = scheduler().listTasks().singleOrNull { it["taskId"] == id }
    private fun millis(time: LocalDateTime) =
        time.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()

    @Test
    fun `edits made while a task runs survive the run`() = withPendingIntents {
        listOf("ran", "deleted", "edited").forEach {
            scheduler().upsertTask(input(it, "repeatDaily" to true))
        }
        fire("ran") {
            scheduler().upsertTask(input("added"))
            scheduler().deleteTask("deleted")
        }
        assertNotNull(task("added"))
        assertNull(task("deleted"))
        fire("edited") { scheduler().upsertTask(input("edited", "title" to "new title")) }
        assertEquals("new title", task("edited")?.get("title"))
        fire("ran") { scheduler().deleteTask("ran") }
        assertNull(task("ran"))
    }

    @Test
    fun `an agent cannot switch approval off`() = withPendingIntents {
        val key = "askBeforePrivilegedActions"
        val id = scheduler().createTask(input("new", key to false))["taskId"].toString()
        assertEquals(true, task(id)?.get(key))
        scheduler().updateTask(mapOf("taskId" to id, key to false))
        assertEquals(true, task(id)?.get(key))
        // The app may: its payload comes from the user's switch.
        scheduler().upsertTask(input(id, key to false))
        assertEquals(false, task(id)?.get(key))
        scheduler().updateTask(mapOf("taskId" to id, "title" to "renamed"))
        assertEquals(false, task(id)?.get(key))
        // New work for an unattended task needs approval again.
        scheduler().updateTask(mapOf("taskId" to id, "subagentPrompt" to "Something else."))
        assertEquals(true, task(id)?.get(key))
    }

    @Test
    fun `the switch decides who answers permission requests`() = withPendingIntents {
        fun approvalOf(id: String): Any? {
            clearInvocations(bridge)
            fire(id) {}
            return mockingDetails(bridge).invocations.single { it.method.name == "startRun" }
                .arguments.single { it is WebAgentRunApproval }
        }
        scheduler().upsertTask(input("existing"))
        assertEquals(WebAgentRunApproval.ALLOW_WITHOUT_PROMPT, approvalOf("existing"))
        val created = scheduler().createTask(input("new"))["taskId"].toString()
        assertEquals(WebAgentRunApproval.ASK, approvalOf(created))
    }

    @Test
    fun `an approval notification carries the task title`() = withPendingIntents {
        scheduler().upsertTask(input("titled", "title" to "Morning report", "notificationEnabled" to false))
        fire("titled") {}
        val run = mockingDetails(bridge).invocations.single { it.method.name == "startRun" }
        assertTrue("Morning report" in run.arguments)
    }

    @Test
    fun `all schedulers share one bridge that leaves the WebChat events alone`() {
        val listenerKeys = mutableListOf<String>()
        val manager = mock(AgentRuntimeManager::class.java) { call ->
            if (call.method.name.startsWith("setSupplementalEventListener")) listenerKeys += call.getArgument<String>(0)
            null
        }
        val instance = AgentRuntimeManager::class.java.getDeclaredField("INSTANCE").apply { isAccessible = true }
        val previous = instance.get(null)
        instance.set(null, manager)
        try {
            mockConstruction(ConversationDomainService::class.java).use {
                mockConstruction(NaConversationAccess::class.java).use {
                    val bridges = List(2) {
                        val delegate = WorkspaceScheduledTaskScheduler::class.java
                            .getDeclaredField("agentRunBridge\$delegate").apply { isAccessible = true }
                        (delegate.get(scheduler()) as Lazy<*>).value
                    }
                    assertSame(bridges[0], bridges[1])
                }
            }
            assertEquals(1, listenerKeys.size)
            assertNotEquals("webchat", listenerKeys.single())
        } finally {
            instance.set(null, previous)
            WorkspaceScheduledTaskScheduler::class.java.declaredFields.find { it.name == "sharedRunBridge" }
                ?.apply { isAccessible = true }?.set(null, null)
        }
    }

    @Test
    fun `a task does not start twice while it is running`() = withPendingIntents {
        scheduler().upsertTask(input("once"))
        var nestedRuns = 0
        fire("once") {
            // The nested mock construction would clash, so count executions on another thread.
            thread { withPendingIntents { fire("once") { nestedRuns++ } } }.join()
        }
        assertEquals(0, nestedRuns)
        assertNull(task("once"))
    }

    @Test
    fun `concurrent creates do not overwrite each other`() {
        readDelayMs = 20
        (1..4).map { n ->
            thread { withPendingIntents { scheduler().upsertTask(input("task-$n")) } }
        }.forEach { it.join() }
        readDelayMs = 0
        assertEquals(4, scheduler().listTasks().size)
    }

    @Test
    fun `a one-shot task is kept disabled when its launch fails`() = withPendingIntents {
        scheduler().upsertTask(input("failing"))
        fire("failing") { error("no model configured") }
        assertEquals(false, task("failing")?.get("enabled"))
        assertNull(task("failing")?.get("nextExecutionTime"))

        scheduler().upsertTask(input("failing", "enabled" to true))
        fire("failing") {}
        assertNull(task("failing"))
    }

    @Test
    fun `a one-shot task is kept disabled when its run ends with an error`() = withPendingIntents {
        scheduler().upsertTask(input("failing"))
        runResponse = mapOf("completed" to true, "error" to "model unavailable")
        fire("failing") {}
        assertEquals(false, task("failing")?.get("enabled"))

        scheduler().upsertTask(input("failing", "enabled" to true))
        runResponse = mapOf("completed" to true)
        fire("failing") {}
        assertNull(task("failing"))
    }

    @Test
    fun `ISO fixedTime fires at that date and time`() = withPendingIntents {
        val at = LocalDateTime.now().plusDays(3).truncatedTo(ChronoUnit.MINUTES)
        fun next(value: String, repeat: Boolean = false) = scheduler().upsertTask(
            input("iso", "scheduleType" to "fixed_time", "fixedTime" to value, "repeatDaily" to repeat)
        )["nextExecutionTime"]
        assertEquals(millis(at), next(at.toString()))
        assertEquals(millis(at), next("$at:00"))
        assertEquals(millis(at), next(at.atZone(ZoneId.systemDefault()).toInstant().toString()))
        // A past date still gives a daily task its time of day.
        val nextDaily = next(at.minusDays(10).toString(), repeat = true) as Long
        assertTrue(nextDaily - System.currentTimeMillis() in 0..25 * 3_600_000L)
        assertEquals(at.toLocalTime(), java.time.Instant.ofEpochMilli(nextDaily)
            .atZone(ZoneId.systemDefault()).toLocalTime())
        assertEquals(nextDaily, next(at.toLocalTime().toString()))
    }

    @Test
    fun `unusable fixedTime is rejected instead of firing in a minute`() = withPendingIntents {
        listOf("tomorrow", LocalDateTime.now().minusDays(1).toString()).forEach { value ->
            val result = runCatching {
                scheduler().upsertTask(
                    input("bad", "scheduleType" to "fixed_time", "fixedTime" to value)
                )
            }
            assertTrue(value, result.exceptionOrNull() is IllegalArgumentException)
        }
        assertNull(task("bad"))
    }

    @Test
    fun `a task stored before recurrence existed keeps its schedule and Agent`() = withPendingIntents {
        val next = millis(LocalDateTime.now().plusHours(1).truncatedTo(ChronoUnit.MINUTES))
        val time = LocalDateTime.now().plusHours(1).let { "%02d:%02d".format(it.hour, it.minute) }
        storage["workspace_scheduled_tasks_json_v1"] = """[{"taskId":"old","title":"Old",
            "targetKind":"subagent","scheduleType":"fixed_time","fixedTime":"$time",
            "repeatDaily":true,"enabled":true,"nextExecutionTime":$next,"subagentPrompt":"Go",
            "notificationEnabled":true,"createdAt":5,"askBeforePrivilegedActions":true}]"""
        val before = task("old")!!
        scheduler().rescheduleAllEnabled()
        assertEquals(before, task("old"))
        assertEquals(next, before["nextExecutionTime"])
        assertNull(before["recurrence"])
        assertNull(before["agentId"])
        fire("old") {}
        assertEquals(AcpAgentProfileStore.XIAOWAN_AGENT_ID to null, startedWith())
        assertEquals(true, task("old")!!["enabled"])
    }

    /** Agent and model of the last run. */
    private fun startedWith(): Pair<Any?, Any?> = mockingDetails(bridge).invocations
        .last { it.method.name == "startRun" }.arguments.let { it[6] to it[7] }

    @Test
    fun `a recurring task runs again and uses its own Agent and model`() = withPendingIntents {
        scheduler().upsertTask(
            input("r", "recurrence" to "every 30m", "agentId" to "custom", "model" to "m1")
        )
        val first = task("r")!!["nextExecutionTime"] as Long
        fire("r") {}
        assertEquals("custom" to "m1", startedWith())
        assertTrue((task("r")!!["nextExecutionTime"] as Long) >= first)
        assertThrows(IllegalArgumentException::class.java) {
            scheduler().upsertTask(input("r", "recurrence" to "every 1m"))
        }
        scheduler().upsertTask(input("r", "recurrence" to null, "agentId" to null, "model" to null))
        assertNull(task("r")!!["recurrence"])
        assertNull(task("r")!!["agentId"])
    }

    @Test
    fun `run now also runs a paused task and leaves the schedule alone`() = withPendingIntents {
        scheduler().upsertTask(input("oneshot"))
        val before = task("oneshot")
        fire("oneshot", runNow = true) {}
        assertEquals(before, task("oneshot"))
        fire("oneshot", runNow = true) { throw IllegalStateException("launch failed") }
        assertEquals(before, task("oneshot"))

        scheduler().upsertTask(input("oneshot", "enabled" to false))
        clearInvocations(bridge)
        fire("oneshot") {}
        assertEquals(0, mockingDetails(bridge).invocations.count { it.method.name == "startRun" })
        fire("oneshot", runNow = true) {}
        assertEquals(1, mockingDetails(bridge).invocations.count { it.method.name == "startRun" })
        assertEquals(false, task("oneshot")!!["enabled"])
    }

    @Test
    fun `a duplicate is paused and asks before privileged actions`() = withPendingIntents {
        scheduler().upsertTask(input("a", "recurrence" to "0 8 * * 1-5", "model" to "m1"))
        assertEquals(false, task("a")!!["askBeforePrivilegedActions"])
        val copy = task(scheduler().duplicateTask("a", "Copy")["taskId"].toString())!!
        assertEquals("Copy", copy["title"])
        assertEquals("0 8 * * 1-5", copy["recurrence"])
        assertEquals("m1", copy["model"])
        assertEquals(false, copy["enabled"])
        assertEquals(true, copy["askBeforePrivilegedActions"])
        assertEquals(false, task("a")!!["askBeforePrivilegedActions"])
    }

    @Test
    fun `an agent that moves a task to another Agent turns approval on`() = withPendingIntents {
        scheduler().upsertTask(input("a", "recurrence" to "every 30m"))
        scheduler().updateTask(mapOf("taskId" to "a", "title" to "Renamed"))
        assertEquals(false, task("a")!!["askBeforePrivilegedActions"])
        assertEquals("every 30m", task("a")!!["recurrence"])
        scheduler().updateTask(mapOf("taskId" to "a", "countdownMinutes" to 5))
        assertNull(task("a")!!["recurrence"])
        scheduler().updateTask(mapOf("taskId" to "a", "agentId" to "other"))
        assertEquals(true, task("a")!!["askBeforePrivilegedActions"])
    }

    private fun runs(taskId: String?) = scheduler().listRuns(taskId)
    private fun outcomes(taskId: String?) = runs(taskId).map { it["outcome"] }

    @Test
    fun `each run is recorded with its outcome and conversation`() = withPendingIntents {
        scheduler().upsertTask(input("r", "title" to "Report", "recurrence" to "every 30m"))
        report = { it(WebAgentRunOutcome.COMPLETED, null) }
        fire("r") {}
        val run = runs("r").single()
        assertEquals("Report", run["title"])
        assertEquals(7L, run["conversationId"])
        assertEquals("completed", run["outcome"])
        assertTrue(run["endedAt"] as Long >= run["startedAt"] as Long)

        report = { it(WebAgentRunOutcome.FAILED, "x".repeat(5_000)) }
        fire("r") {}
        assertEquals("failed", outcomes("r").first())
        assertEquals(200, runs("r").first()["error"].toString().length)

        report = { it(WebAgentRunOutcome.NEEDS_APPROVAL, null) }
        fire("r") {}
        assertEquals("needs_approval", outcomes("r").first())
        assertNull(runs("r").first()["endedAt"])

        // The first end counts, also against a late approval request.
        report = {
            it(WebAgentRunOutcome.NEEDS_APPROVAL, null)
            it(WebAgentRunOutcome.CANCELLED, null)
            it(WebAgentRunOutcome.NEEDS_APPROVAL, null)
            it(WebAgentRunOutcome.FAILED, "late")
        }
        fire("r") {}
        assertEquals("cancelled", outcomes("r").first())
        assertNull(runs("r").first()["error"])
        assertEquals(4, runs("r").size)
    }

    @Test
    fun `a failure before the bridge is recorded without a conversation`() = withPendingIntents {
        scheduler().upsertTask(input("failing"))
        fire("failing") { error("database is locked") }
        val run = runs("failing").single()
        assertEquals("failed", run["outcome"])
        assertEquals("database is locked", run["error"])
        assertNull(run["conversationId"])
        assertEquals(emptyList<Any>(), runs(null))
    }

    @Test
    fun `a cancelled one-shot is kept and a completed one moves to the finished tasks`() = withPendingIntents {
        scheduler().upsertTask(input("once"))
        report = { it(WebAgentRunOutcome.CANCELLED, null) }
        runResponse = mapOf("completed" to true, "status" to "cancelled")
        fire("once") {}
        assertEquals(false, task("once")?.get("enabled"))
        assertEquals(listOf("cancelled"), outcomes("once"))
        assertEquals(emptyList<Any>(), runs(null))

        scheduler().upsertTask(input("once", "enabled" to true))
        report = { it(WebAgentRunOutcome.COMPLETED, null) }
        runResponse = mapOf("completed" to true, "status" to "end_turn")
        fire("once") {}
        assertNull(task("once"))
        assertEquals(emptyList<Any>(), runs("once"))
        assertEquals(listOf("completed", "cancelled"), outcomes(null))
    }

    @Test
    fun `the history is bounded per task and for finished one-shots`() = withPendingIntents {
        report = { it(WebAgentRunOutcome.COMPLETED, null) }
        listOf("a", "b").forEach { scheduler().upsertTask(input(it, "recurrence" to "every 30m")) }
        fire("b") {}
        repeat(52) { fire("a") {} }
        assertEquals(50, runs("a").size)
        assertEquals(1, runs("b").size)
        repeat(22) { n ->
            scheduler().upsertTask(input("once-$n"))
            fire("once-$n") {}
        }
        assertEquals((21 downTo 2).map { "once-$it" }, runs(null).map { it["title"] })
        assertEquals(50, runs("a").size)
    }

    @Test
    fun `runs of an earlier process are interrupted and live ones are not`() = withPendingIntents {
        storage["workspace_scheduled_task_runs_json_v1"] = """[
            {"runId":"1","taskId":"r","title":"r","startedAt":3},
            {"runId":"2","taskId":"r","title":"r","startedAt":2,"outcome":"needs_approval"},
            {"runId":"3","taskId":"r","title":"r","startedAt":1,"endedAt":2,"outcome":"completed"}]"""
        // Without any task left the runs still have to be closed.
        scheduler().rescheduleAllEnabled()
        assertEquals(listOf("interrupted", "interrupted", "completed"), outcomes("r"))

        scheduler().upsertTask(input("r", "recurrence" to "every 30m"))
        report = {
            scheduler().rescheduleAllEnabled()
            assertNull(outcomes("r").first())
            it(WebAgentRunOutcome.COMPLETED, null)
        }
        fire("r") {}
        assertEquals("completed", outcomes("r").first())
    }

    @Test
    fun `deleting a task removes its history for good`() = withPendingIntents {
        report = { it(WebAgentRunOutcome.COMPLETED, null) }
        listOf("deleted", "dropped", "kept").forEach {
            scheduler().upsertTask(input(it, "recurrence" to "every 30m"))
            fire(it) {}
        }
        // The run ends after its task was deleted.
        report = {
            scheduler().deleteTask("deleted")
            it(WebAgentRunOutcome.COMPLETED, null)
        }
        fire("deleted") {}
        assertEquals(emptyList<Any>(), runs("deleted"))
        scheduler().syncTasks(listOf(input("kept", "recurrence" to "every 30m")))
        assertEquals(emptyList<Any>(), runs("dropped"))
        assertEquals(1, runs("kept").size)
        assertEquals(emptyList<Any>(), runs(null))
    }

    private val tasksKey = "workspace_scheduled_tasks_json_v1"

    /** Makes the stored time of [taskId] the past, as it is when its alarm fires. */
    private fun makeDue(taskId: String) {
        val due = System.currentTimeMillis() - 1_000
        val time = Regex("(\"taskId\":\"$taskId\"[^}]*\"nextExecutionTime\":)\\d+")
        val stored = storage.getValue(tasksKey)
        assertTrue(time.containsMatchIn(stored))
        storage[tasksKey] = time.replace(stored) { it.groupValues[1] + due }
    }

    private fun armedTimes() = mockingDetails(alarms).invocations
        .filter { it.method.name.startsWith("set") }.map { it.arguments[1] as Long }

    private fun fireOnOtherThread(taskId: String, runNow: Boolean = false, duringRun: () -> Unit) =
        thread { withPendingIntents { fire(taskId, runNow, duringRun) } }.join()

    @Test
    fun `the next alarm of a recurring task is armed while it still runs`() = withPendingIntents {
        scheduler().upsertTask(input("interval", "recurrence" to "every 30m"))
        scheduler().upsertTask(input("daily", "scheduleType" to "fixed_time",
            "fixedTime" to "08:00", "repeatDaily" to true))
        listOf("interval", "daily").forEach { id ->
            makeDue(id)
            clearInvocations(alarms)
            val firedAt = System.currentTimeMillis()
            var duringRun: Pair<Any?, List<Long>>? = null
            fire(id) { duringRun = task(id)!!["nextExecutionTime"] to armedTimes() }
            val (next, armed) = duringRun!!
            assertTrue(id, next as Long > firedAt)
            assertEquals(listOf(next), armed)
            // The end of the run neither arms again nor moves the time.
            assertEquals(listOf(next), armedTimes())
            assertEquals(next, task(id)!!["nextExecutionTime"])
        }
    }

    @Test
    fun `an occurrence during a run now is skipped and does not fire afterwards`() = withPendingIntents {
        report = { it(WebAgentRunOutcome.COMPLETED, null) }
        scheduler().upsertTask(input("r", "recurrence" to "every 30m"))
        var nestedRuns = 0
        listOf("r").forEach { id ->
            makeDue(id)
            clearInvocations(alarms)
            fire(id, runNow = true) { fireOnOtherThread(id) { nestedRuns++ } }
            assertEquals(listOf("skipped", "completed"), outcomes(id))
            assertEquals(listOfNotNull(task(id)!!["nextExecutionTime"]), armedTimes())
            assertTrue(armedTimes().all { it > System.currentTimeMillis() })
        }
        assertEquals(0, nestedRuns)
        assertEquals(true, task("r")!!["enabled"])
    }

    @Test
    fun `a one-shot due during a run now runs when the run now ends`() = withPendingIntents {
        report = { it(WebAgentRunOutcome.COMPLETED, null) }
        scheduler().upsertTask(input("once"))
        makeDue("once")
        val due = task("once")!!["nextExecutionTime"]
        clearInvocations(alarms)
        var nestedRuns = 0
        fire("once", runNow = true) { fireOnOtherThread("once") { nestedRuns++ } }
        assertEquals(0, nestedRuns)
        assertEquals(listOf("completed"), outcomes("once"))
        assertEquals(true, task("once")!!["enabled"])
        // Armed again at its due time, so it fires at once.
        assertEquals(listOf(due), armedTimes())
        fire("once") {}
        assertNull(task("once"))
        assertEquals(listOf("completed", "completed"), runs(null).map { it["outcome"] })
    }

    @Test
    fun `a one-shot rescheduled during a run that died is kept`() = withPendingIntents {
        report = { it(WebAgentRunOutcome.COMPLETED, null) }
        listOf("rescheduled", "unchanged").forEach { id ->
            scheduler().upsertTask(input(id))
            makeDue(id)
            var died = emptyMap<String, String>()
            fire(id) {
                if (id == "rescheduled") scheduler().upsertTask(input(id, "countdownMinutes" to 90))
                died = HashMap(storage)
            }
            // The process died during the run: storage is as it was then.
            storage.clear()
            storage.putAll(died)
        }
        clearInvocations(alarms)
        scheduler().rescheduleAllEnabled()
        listOf("rescheduled", "unchanged").forEach { assertEquals(listOf("interrupted"), outcomes(it)) }
        assertEquals(false, task("unchanged")!!["enabled"])
        assertEquals(true, task("rescheduled")!!["enabled"])
        val next = task("rescheduled")!!["nextExecutionTime"] as Long
        assertTrue(next > System.currentTimeMillis())
        assertEquals(listOf(next), armedTimes())
    }

    @Test
    fun `a reschedule during the run of a one-shot that died does not run it again`() = withPendingIntents {
        report = { it(WebAgentRunOutcome.COMPLETED, null) }
        scheduler().upsertTask(input("once"))
        makeDue("once")
        var died = emptyMap<String, String>()
        fire("once") {
            // For example after a time change; the run goes on.
            scheduler().rescheduleAllEnabled()
            died = HashMap(storage)
        }
        // The process died during the run: storage is as it was then.
        storage.clear()
        storage.putAll(died)
        clearInvocations(alarms)
        scheduler().rescheduleAllEnabled()
        assertEquals(listOf("interrupted"), outcomes("once"))
        assertEquals(false, task("once")!!["enabled"])
        assertEquals(emptyList<Long>(), armedTimes())
    }

    @Test
    fun `a sync from the app during the run of a one-shot that died does not run it again`() = withPendingIntents {
        report = { it(WebAgentRunOutcome.COMPLETED, null) }
        listOf("edited", "once").forEach { id ->
            scheduler().upsertTask(input(id))
            makeDue(id)
            var died = emptyMap<String, String>()
            fire(id) {
                // The app starts and syncs its tasks; the user changed one of them.
                scheduler().syncTasks(scheduler().listTasks().map {
                    if (id == "edited" && it["taskId"] == id) it + ("countdownMinutes" to 90) else it
                })
                died = HashMap(storage)
            }
            // The process died during the run: storage is as it was then.
            storage.clear()
            storage.putAll(died)
        }
        clearInvocations(alarms)
        scheduler().rescheduleAllEnabled()
        listOf("edited", "once").forEach { assertEquals(listOf("interrupted"), outcomes(it)) }
        assertEquals(false, task("once")!!["enabled"])
        assertEquals(true, task("edited")!!["enabled"])
        assertEquals(90, task("edited")!!["countdownMinutes"])
        assertEquals(listOf(task("edited")!!["nextExecutionTime"] as Long), armedTimes())
    }

    @Test
    fun `many skipped occurrences do not push the running one out of the history`() = withPendingIntents {
        report = { it(WebAgentRunOutcome.COMPLETED, null) }
        scheduler().upsertTask(input("r", "recurrence" to "every 30m"))
        fire("r") { fireOnOtherThread("r") {}; repeat(59) { scheduler().onAlarmTriggered("r") } }
        assertEquals(List(50) { "skipped" } + "completed", outcomes("r"))
    }

    @Test
    fun `run now reserves the task until its broadcast arrives`() = withPendingIntents {
        scheduler().upsertTask(input("reserved", "recurrence" to "every 30m"))
        assertTrue(scheduler().requestRunNow("reserved"))
        assertFalse(scheduler().requestRunNow("reserved"))
        var executions = 0
        fire("reserved") { executions++ }
        assertEquals(listOf("skipped"), outcomes("reserved"))
        fire("reserved", runNow = true) { executions++ }
        assertEquals(1, executions)

        assertTrue(scheduler().requestRunNow("reserved"))
        scheduler().deleteTask("reserved")
        fire("reserved", runNow = true) { executions++ }
        scheduler().upsertTask(input("reserved"))
        fire("reserved") { executions++ }
        assertEquals(2, executions)
    }

    @Test
    fun `a one-shot that died during its scheduled run is not armed again`() = withPendingIntents {
        scheduler().upsertTask(input("died"))
        scheduler().upsertTask(input("manual"))
        scheduler().upsertTask(input("recurring", "recurrence" to "every 30m"))
        storage["workspace_scheduled_task_runs_json_v1"] = """[
            {"runId":"1","taskId":"died","title":"died","startedAt":3},
            {"runId":"2","taskId":"manual","title":"manual","startedAt":2,"runNow":true},
            {"runId":"3","taskId":"recurring","title":"recurring","startedAt":1}]"""
        makeDue("died")
        clearInvocations(alarms)
        // A second app start must not bring it back either.
        repeat(2) { scheduler().rescheduleAllEnabled() }
        assertEquals(false, task("died")!!["enabled"])
        assertNull(task("died")!!["nextExecutionTime"])
        assertEquals(listOf("interrupted"), outcomes("died"))
        assertEquals(true, task("manual")!!["enabled"])
        assertEquals(true, task("recurring")!!["enabled"])
        assertEquals(4, armedTimes().size)
    }

    @Test
    fun `a task with an unreadable recurrence is kept disabled with its history`() = withPendingIntents {
        report = { it(WebAgentRunOutcome.COMPLETED, null) }
        scheduler().upsertTask(input("odd", "recurrence" to "every 30m"))
        fire("odd") {}
        storage[tasksKey] = storage.getValue(tasksKey).replace("every 30m", "every blue moon")
        scheduler().rescheduleAllEnabled()
        assertEquals(false, task("odd")!!["enabled"])
        assertEquals("every blue moon", task("odd")!!["recurrence"])
        assertEquals(listOf("completed"), outcomes("odd"))
    }
}
