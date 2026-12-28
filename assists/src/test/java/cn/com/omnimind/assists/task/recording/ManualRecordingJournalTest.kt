package cn.com.omnimind.assists.task.recording

import java.util.Locale
import org.junit.After
import org.junit.Before
import cn.com.omnimind.baselib.runlog.actionOf
import org.junit.Assert.assertEquals
import org.junit.Test

class ManualRecordingJournalTest {
    private val originalLocale = Locale.getDefault()

    @Before
    fun useChinese() = Locale.setDefault(Locale.SIMPLIFIED_CHINESE)

    @After
    fun restoreLocale() = Locale.setDefault(originalLocale)

    @Test
    fun appendKeepsStableOneBasedOrder() {
        val journal = ManualRecordingJournal()

        assertEquals(1, journal.append(action("click", "点击搜索")))
        assertEquals(2, journal.append(action("swipe", "向上滑动")))
        assertEquals(listOf("click", "swipe"), journal.snapshot().map { it.action.tool })
    }

    @Test
    fun summaryUsesSingleJournalSnapshot() {
        val journal = ManualRecordingJournal()
        journal.append(action("click", "点击搜索"))
        journal.append(action("input_text", "输入关键词"))

        assertEquals(
            "用户在接管期间手动完成了 2 步操作：点击搜索；输入关键词。请基于当前屏幕继续执行原任务。",
            journal.summary(),
        )
    }

    private fun action(name: String, summary: String) = ManualRecordedAction(
        action = actionOf(name),
        title = summary,
        beforeState = null,
        afterState = null,
        startedAtMs = 1L,
        finishedAtMs = 2L,
        summary = summary,
    )

    @Test
    fun `summary is English in English mode`() {
        Locale.setDefault(Locale.US)
        val journal = ManualRecordingJournal()
        journal.append(action("click", "Tap search"))
        journal.append(action("swipe", "Swipe up"))
        assertEquals(
            "The user completed 2 manual steps while in control: Tap search; Swipe up. Continue the original task from the current screen.",
            journal.summary(),
        )
    }
}
