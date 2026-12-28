package cn.com.omnimind.bot.agent

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/**
 * Recurrence of a scheduled task beyond "daily": `every <N>m` or a 5-field cron expression.
 *
 * Cron times are wall-clock times: one that a DST change skips runs at the shifted time, one that
 * occurs twice runs once. Intervals are elapsed time.
 */
internal sealed class ScheduleRecurrence {
    /** First run after [afterMillis]; null if there is none. [anchorMillis] is a known run time. */
    abstract fun nextAfter(afterMillis: Long, zone: ZoneId, anchorMillis: Long? = null): Long?

    fun preview(nowMillis: Long, zone: ZoneId, count: Int): List<Long> =
        generateSequence(nextAfter(nowMillis, zone)) { nextAfter(it, zone, it) }.take(count).toList()

    private data class Every(val minutes: Int) : ScheduleRecurrence() {
        override fun nextAfter(afterMillis: Long, zone: ZoneId, anchorMillis: Long?): Long {
            val step = minutes * 60_000L
            val anchor = anchorMillis ?: afterMillis
            // The clock was set back; the old anchor would keep the task silent until then.
            if (anchor - afterMillis > step) return afterMillis + step
            if (anchor > afterMillis) return anchor
            return anchor + ((afterMillis - anchor) / step + 1) * step
        }
    }

    private data class Cron(
        val minutes: List<Int>,
        val hours: List<Int>,
        val days: List<Int>,
        val months: List<Int>,
        val weekdays: Set<Int>,
        /** Cron runs on either day field when both are restricted, otherwise on both. */
        val anyDayField: Boolean
    ) : ScheduleRecurrence() {
        override fun nextAfter(afterMillis: Long, zone: ZoneId, anchorMillis: Long?): Long? {
            val start = Instant.ofEpochMilli(afterMillis).atZone(zone).toLocalDate()
            return (0L..MAX_DAYS_AHEAD).asSequence()
                .map(start::plusDays)
                .filter(::runsOn)
                .mapNotNull { day ->
                    hours.asSequence().flatMap { hour ->
                        minutes.asSequence().map { minute ->
                            day.atTime(hour, minute).atZone(zone).toInstant().toEpochMilli()
                        }
                    }.filter { it > afterMillis }.minOrNull()
                }
                .firstOrNull()
        }

        private fun runsOn(date: LocalDate): Boolean {
            if (date.monthValue !in months) return false
            val dayMatches = date.dayOfMonth in days
            val weekdayMatches = date.dayOfWeek.value % 7 in weekdays
            return if (anyDayField) dayMatches || weekdayMatches else dayMatches && weekdayMatches
        }
    }

    companion object {
        const val MIN_INTERVAL_MINUTES = 15
        private const val MAX_INTERVAL_MINUTES = 7 * 24 * 60
        private const val MAX_DAYS_AHEAD = 5L * 366
        private val INTERVAL = Regex("every (\\d{1,6})m")

        /** Throws [IllegalArgumentException] with a reason that can be shown to the user. */
        fun parse(raw: String): ScheduleRecurrence {
            val value = raw.trim()
            INTERVAL.matchEntire(value)?.let { match ->
                val minutes = match.groupValues[1].toInt()
                require(minutes in MIN_INTERVAL_MINUTES..MAX_INTERVAL_MINUTES) {
                    "The interval must be between $MIN_INTERVAL_MINUTES minutes and 7 days"
                }
                return Every(minutes)
            }
            val fields = value.split(Regex("\\s+"))
            require(fields.size == 5) {
                "A cron expression has 5 fields: minute hour day month weekday"
            }
            val cron = Cron(
                minutes = field(fields[0], 0..59, "minute"),
                hours = field(fields[1], 0..23, "hour"),
                days = field(fields[2], 1..31, "day"),
                months = field(fields[3], 1..12, "month"),
                weekdays = field(fields[4], 0..7, "weekday").map { it % 7 }.toSet(),
                anyDayField = !fields[2].startsWith("*") && !fields[4].startsWith("*")
            )
            requireMinimumGap(cron)
            requireNotNull(cron.nextAfter(System.currentTimeMillis(), ZoneId.of("UTC"))) {
                "This cron expression never runs"
            }
            return cron
        }

        private fun requireMinimumGap(cron: Cron) {
            val adjacentHours = cron.hours.any { (it + 1) % 24 in cron.hours }
            val gaps = cron.minutes.zipWithNext { a, b -> b - a } +
                if (adjacentHours) listOf(cron.minutes.first() + 60 - cron.minutes.last()) else emptyList()
            require(gaps.all { it >= MIN_INTERVAL_MINUTES }) {
                "Runs must be at least $MIN_INTERVAL_MINUTES minutes apart"
            }
        }

        private fun field(raw: String, range: IntRange, name: String): List<Int> =
            raw.split(",").flatMap { part ->
                val invalid = "Invalid cron $name: $part"
                val pieces = part.split("/")
                require(pieces.size <= 2) { invalid }
                val step = if (pieces.size == 2) pieces[1].toIntOrNull() else 1
                require(step != null && step > 0) { invalid }
                val bounds = pieces[0].split("-")
                val span = when {
                    pieces[0] == "*" -> range
                    bounds.size == 1 -> bounds[0].toIntOrNull()?.let {
                        it..(if (pieces.size == 2) range.last else it)
                    }
                    bounds.size == 2 -> bounds[0].toIntOrNull()?.let { from ->
                        bounds[1].toIntOrNull()?.let { to -> from..to }
                    }
                    else -> null
                }
                require(span != null && !span.isEmpty() && span.first in range && span.last in range) {
                    invalid
                }
                span.step(step).toList()
            }.distinct().sorted()
    }
}
