package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import java.time.Instant

internal data class NaDeliveredNotification(
    val id: String,
    val title: String,
    val body: String,
    val conversationId: String?,
)

internal data class NaNotificationBatch(
    val notifications: List<NaDeliveredNotification>,
    val readIds: List<String>,
    val nextCursor: Long,
    val hasMore: Boolean,
    val clearAll: Boolean,
)

internal fun naNotificationIdentifier(value: Any?): String {
    require(value is String && value.matches(Regex("[A-Za-z0-9_-]{1,200}"))) {
        t("Na 提醒标识无效。", "Invalid Na reminder ID.")
    }
    return value
}

internal fun naNotificationCursor(value: Any?): Long {
    require(value is Number && value.toDouble().isFinite() &&
        value.toDouble() >= 0 && value.toDouble() <= 9007199254740991.0 &&
        value.toDouble() == value.toLong().toDouble()) { t("Na 提醒游标无效。", "Invalid Na reminder cursor.") }
    return value.toLong()
}

internal fun parseNaNotificationBatch(value: Map<String, Any?>, after: Long): NaNotificationBatch {
    val cursor = naNotificationCursor(value["nextCursor"])
    require(cursor >= after) { t("Na 提醒游标不能回退。", "The Na reminder cursor cannot move backward.") }
    val raw = value["notifications"] as? List<*> ?: error(t("Na 提醒列表无效。", "Invalid Na reminder list."))
    val reads = value["readIds"] as? List<*> ?: emptyList<Any>()
    require(raw.size <= 100 && reads.size <= 100) { t("Na 提醒分页过大。", "The Na reminder page is too large.") }
    val notifications = raw.map { item ->
        val entry = item as? Map<*, *> ?: error(t("Na 提醒内容无效。", "Invalid Na reminder content."))
        val title = entry["title"] as? String ?: error(t("Na 提醒标题无效。", "Invalid Na reminder title."))
        val body = entry["body"] as? String ?: error(t("Na 提醒正文无效。", "Invalid Na reminder body."))
        require(title.isNotBlank() && title.length <= 160 && body.isNotBlank() && body.length <= 8000)
        require(entry["readAt"] == null && entry["deliveredAt"] is String) { t("Na 提醒尚未投递或已读。", "The Na reminder is not delivered or read yet.") }
        Instant.parse(entry["deliveredAt"] as String)
        NaDeliveredNotification(naNotificationIdentifier(entry["id"]), title, body,
            entry["conversationId"]?.let(::naNotificationIdentifier))
    }
    require(notifications.map { it.id }.distinct().size == notifications.size) { t("Na 提醒分页有重复记录。", "The Na reminder page has duplicate records.") }
    require(value["hasMore"] is Boolean && (value["clearAll"] == null || value["clearAll"] is Boolean))
    require(value["hasMore"] != true || cursor > after) { t("Na 提醒分页未推进。", "The Na reminder page did not advance.") }
    return NaNotificationBatch(notifications, reads.map(::naNotificationIdentifier).distinct(), cursor,
        value["hasMore"] == true, value["clearAll"] == true)
}

/** Receipt processing is independent of model/session execution. Stable OS ids
 * make replay after a crash replace the same notification, not a new message. */
internal suspend fun consumeNaNotificationBatch(
    batch: NaNotificationBatch,
    postedIds: Set<String>,
    canPost: () -> Boolean,
    assertCurrent: () -> Unit,
    cancelAll: () -> Unit,
    cancelOne: (String) -> Unit,
    post: suspend (NaDeliveredNotification) -> Unit,
    recordPosted: (String) -> Unit,
    advance: (Long) -> Unit,
): Boolean {
    assertCurrent()
    if (!canPost()) return false // A denied permission must not consume delivery.
    if (batch.clearAll) cancelAll()
    batch.readIds.forEach { assertCurrent(); cancelOne(it) }
    for (notification in batch.notifications) {
        assertCurrent()
        if (notification.id in postedIds) continue
        if (!canPost()) return false
        post(notification)
        assertCurrent()
        recordPosted(notification.id)
    }
    assertCurrent()
    advance(batch.nextCursor)
    return true
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
