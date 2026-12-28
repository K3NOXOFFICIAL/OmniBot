package cn.com.omnimind.bot.agent

import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class ScheduleRecurrenceTest {
    private val berlin = ZoneId.of("Europe/Berlin")

    private fun next(recurrence: String, after: String, count: Int = 3): List<String> =
        ScheduleRecurrence.parse(recurrence)
            .preview(LocalDateTime.parse(after).atZone(berlin).toInstant().toEpochMilli(), berlin, count)
            .map { Instant.ofEpochMilli(it).atZone(berlin).toOffsetDateTime().toString() }

    @Test
    fun `weekdays skip the weekend and keep the local time across DST`() {
        // Clocks go forward on Sunday 2026-03-29.
        assertEquals(
            listOf("2026-03-27T08:00+01:00", "2026-03-30T08:00+02:00", "2026-03-31T08:00+02:00"),
            next("0 8 * * 1-5", "2026-03-27T07:00")
        )
    }

    @Test
    fun `a time skipped by DST runs shifted and a repeated time runs once`() {
        assertEquals(
            listOf("2026-03-28T02:30+01:00", "2026-03-29T03:30+02:00", "2026-03-30T02:30+02:00"),
            next("30 2 * * *", "2026-03-28T00:00")
        )
        assertEquals(
            listOf("2026-10-25T02:30+02:00", "2026-10-26T02:30+01:00"),
            next("30 2 * * *", "2026-10-24T03:00", count = 2)
        )
    }

    @Test
    fun `an interval is elapsed time and stays on its anchor`() {
        assertEquals(
            listOf("2026-03-29T01:30+01:00", "2026-03-29T03:30+02:00"),
            next("every 60m", "2026-03-29T00:30", count = 2)
        )
        val minute = 60_000L
        val every = ScheduleRecurrence.parse("every 15m")
        assertEquals(45 * minute, every.nextAfter(31 * minute, berlin, anchorMillis = 0))
        assertEquals(40 * minute, every.nextAfter(31 * minute, berlin, anchorMillis = 40 * minute))
    }

    @Test
    fun `an interval does not wait for an anchor that a clock change moved far ahead`() {
        val minute = 60_000L
        val every = ScheduleRecurrence.parse("every 15m")
        assertEquals(25 * minute, every.nextAfter(10 * minute, berlin, anchorMillis = 100 * minute))
        assertEquals(25 * minute, every.nextAfter(10 * minute, berlin, anchorMillis = 25 * minute))
    }

    @Test
    fun `cron fields support lists steps and either day field`() {
        assertEquals(
            listOf("2026-06-01T09:00+02:00", "2026-06-01T09:20+02:00", "2026-06-01T09:40+02:00"),
            next("*/20 9-10 * * 1", "2026-05-31T12:00")
        )
        // The 13th or a Sunday.
        assertEquals(
            listOf("2026-06-07T00:00+02:00", "2026-06-13T00:00+02:00", "2026-06-14T00:00+02:00"),
            next("0 0 13 * 7", "2026-06-01T12:00")
        )
        assertEquals(listOf("2028-02-29T00:00+01:00"), next("0 0 29 2 *", "2026-06-01T12:00", count = 1))
    }

    @Test
    fun `too frequent or invalid recurrences are rejected`() {
        listOf(
            "every 14m", "every 0m", "* * * * *", "*/10 * * * *", "0,10 8 * * *", "0,50 * * * *",
            "0 24 * * *", "60 8 * * *", "0 8 * *", "0 8 0 * *", "5-1 8 * * *", "a 8 * * *",
            "*/0 8 * * *", "0 0 31 2 *", ""
        ).forEach { raw ->
            assertThrows(raw, IllegalArgumentException::class.java) { ScheduleRecurrence.parse(raw) }
        }
        listOf("every 15m", "*/15 * * * *", "0,50 8 * * *").forEach(ScheduleRecurrence::parse)
    }
}
