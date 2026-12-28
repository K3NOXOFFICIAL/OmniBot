package cn.com.omnimind.assists.task.recording

import cn.com.omnimind.baselib.i18n.AppLocaleManager

internal class ManualRecordingJournal {
    private val lock = Any()
    private val actions = mutableListOf<ManualRecordedAction>()

    fun append(action: ManualRecordedAction): Int = synchronized(lock) {
        actions += action
        actions.size
    }

    fun size(): Int = synchronized(lock) { actions.size }

    fun lastOrNull(): ManualRecordedAction? = synchronized(lock) {
        actions.lastOrNull()
    }

    fun snapshot(): List<ManualRecordedAction> = synchronized(lock) {
        actions.toList()
    }

    fun summary(maxActions: Int = 8): String {
        val snapshot = snapshot()
        if (snapshot.isEmpty()) return ""
        val actionSummary = snapshot.take(maxActions).joinToString(t("；", "; ")) { action ->
            action.summary.ifBlank { action.title }
        }
        val suffix = if (snapshot.size > maxActions) t("；...", "; ...") else ""
        return t("用户在接管期间手动完成了 ${snapshot.size} 步操作：$actionSummary$suffix。请基于当前屏幕继续执行原任务。", "The user completed ${snapshot.size} manual steps while in control: $actionSummary$suffix. Continue the original task from the current screen.")
    }
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
