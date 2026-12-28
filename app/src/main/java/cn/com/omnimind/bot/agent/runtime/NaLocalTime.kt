package cn.com.omnimind.bot.agent.runtime

import cn.com.omnimind.baselib.i18n.AppLocaleManager
import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter

/** Pure calendar conversion. No connection, Agent session, or state changes. */
internal object NaLocalTime {
    fun convert(args: Map<String, Any?>): Map<String, String> {
        val zone = ZoneId.of(args["timezone"]?.toString()?.trim().orEmpty())
        val local = args["localTime"]?.toString()?.trim()
        val at = args["at"]?.toString()?.trim()
        require((local.isNullOrEmpty()) != (at.isNullOrEmpty())) { t("请选择一种时间转换方式。", "Select one time conversion method.") }
        val formatter = DateTimeFormatter.ofPattern("uuuu-MM-dd'T'HH:mm")
        if (!at.isNullOrEmpty()) {
            return mapOf("localTime" to formatter.format(Instant.parse(at).atZone(zone)), "timezone" to zone.id)
        }
        require(Regex("\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}").matches(local!!)) { t("请选择完整的日期和时间。", "Select a complete date and time.") }
        val wall = LocalDateTime.parse(local, formatter.withResolverStyle(java.time.format.ResolverStyle.STRICT))
        val offsets = zone.rules.getValidOffsets(wall)
        require(offsets.isNotEmpty()) { t("该时区因夏令时没有这个时间，请选择其他时间。", "This time does not exist in this time zone because of daylight saving time. Select another time.") }
        require(offsets.size == 1) { t("该时间因夏令时出现两次，请在高级设置填写带明确偏移的 ISO 时间。", "This time occurs twice because of daylight saving time. Enter an ISO time with an explicit offset in the advanced settings.") }
        return mapOf("at" to wall.toInstant(offsets.single()).toString(), "timezone" to zone.id)
    }
}

private fun t(zh: String, en: String): String = if (AppLocaleManager.isEnglish()) en else zh
