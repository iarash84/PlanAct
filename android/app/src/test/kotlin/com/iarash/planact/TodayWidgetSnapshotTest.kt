package com.iarash.planact

import org.junit.Assert.*
import org.junit.Test
import java.time.Instant
import java.time.ZoneId

class TodayWidgetSnapshotTest {
    private val now = Instant.parse("2026-12-06T12:00:00Z").toEpochMilli()
    private val utc = ZoneId.of("UTC")
    private fun input(vararg changes: Pair<String, Any?>): Map<String, Any?> = mapOf(
        "dateKey" to "2026-12-06", "dateLabel" to "۱۵ آذر ۱۴۰۵",
        "generatedAt" to now, "attentionCount" to 7, "private" to false,
        "rows" to listOf(mapOf("commitmentId" to "c1", "title" to "کلاس", "subtitle" to "عصر"))
    ) + changes
    private fun parse(vararg changes: Pair<String, Any?>) = TodayWidgetSnapshot.parse(input(*changes))!!

    @Test fun validSnapshotPreservesOnlyExplicitFields() {
        val snapshot = parse()
        assertEquals(7, snapshot.attentionCount)
        assertEquals("c1", snapshot.rows.single().commitmentId)
        assertTrue(snapshot.isFresh(now, utc))
    }

    @Test fun privateSnapshotsDiscardAllTitlesBeforePersistence() {
        val snapshot = parse("private" to true)
        assertTrue(snapshot.rows.isEmpty())
        assertEquals(7, snapshot.attentionCount)
    }

    @Test fun missingPrivacyNeverDefaultsPublic() {
        assertNull(TodayWidgetSnapshot.parse(input().minus("private")))
        assertNull(TodayWidgetSnapshot.parse(input("private" to "false")))
    }

    @Test fun invalidCacheDoesNotBecomeAZeroSnapshot() {
        assertNull(TodayWidgetSnapshot.parse(null))
        assertNull(TodayWidgetSnapshot.parse(mapOf("attentionCount" to 0)))
        assertNull(TodayWidgetSnapshot.parse(input("dateKey" to "2026-02-30")))
        assertNull(TodayWidgetSnapshot.parse(input("dateKey" to "2026-1-06")))
    }

    @Test fun exactThirtyMinuteBoundaryAndPastDayAreDistinct() {
        assertTrue(parse("generatedAt" to now - TodayWidgetSnapshot.MAX_AGE).isFresh(now, utc))
        assertFalse(parse("generatedAt" to now - TodayWidgetSnapshot.MAX_AGE - 1).isFresh(now, utc))
        val midnight = Instant.parse("2026-12-07T00:00:00Z").toEpochMilli()
        val previous = parse("generatedAt" to midnight - 1)
        assertFalse(previous.isFresh(midnight, utc))
    }

    @Test fun clockRollbackAndIncoherentGenerationDateFailClosed() {
        assertFalse(parse("generatedAt" to now + 1).isFresh(now, utc))
        assertFalse(parse("dateKey" to "2026-12-05").isFresh(now, utc))
        assertFalse(parse("generatedAt" to Long.MAX_VALUE).isFresh(now, utc))
    }

    @Test fun timezoneChangeCannotLeavePreviousDateLabelFresh() {
        val late = Instant.parse("2026-12-06T23:45:00Z").toEpochMilli()
        val snapshot = parse("generatedAt" to late)
        assertTrue(snapshot.isFresh(late, utc))
        assertFalse(snapshot.isFresh(late, ZoneId.of("Asia/Tehran")))
    }

    @Test fun integerContractRejectsFractionsOverflowAndNegativeCount() {
        for (value in listOf(-1, 2147483648L, 1.0, "1")) {
            assertNull(TodayWidgetSnapshot.parse(input("attentionCount" to value)))
        }
        assertNull(TodayWidgetSnapshot.parse(input("generatedAt" to 1.1)))
        assertNull(TodayWidgetSnapshot.parse(input("generatedAt" to -1)))
        assertEquals(Int.MAX_VALUE, parse("attentionCount" to Int.MAX_VALUE).attentionCount)
    }

    @Test fun moreThanThreeOrMalformedRowsFailClosed() {
        val row = mapOf("commitmentId" to "a", "title" to "b", "subtitle" to "")
        assertEquals(3, parse("rows" to List(3) { row }).rows.size)
        assertNull(TodayWidgetSnapshot.parse(input("rows" to List(4) { row })))
        assertNull(TodayWidgetSnapshot.parse(input("rows" to listOf(row - "commitmentId"))))
        assertNull(TodayWidgetSnapshot.parse(input("rows" to listOf(row + ("title" to "")))))
        assertNull(TodayWidgetSnapshot.parse(input("rows" to listOf(row + ("subtitle" to "a".repeat(501))))))
    }

    @Test fun privateMalformedRowsCannotLeak() {
        assertTrue(parse("private" to true, "rows" to listOf("sensitive")).rows.isEmpty())
    }

    @Test fun structuredDateIsOptionalBoundedAndIndependentOfPrivacy() {
        val parts = mapOf("day" to "۱۵", "month" to "آذر", "weekday" to "یکشنبه", "year" to "۱۴۰۵")
        assertEquals(parts, parse("dateParts" to parts).dateParts)
        assertEquals(parts, parse("dateParts" to parts, "private" to true).dateParts)
        assertTrue(parse().dateParts.isEmpty())
        assertNull(TodayWidgetSnapshot.parse(input("dateParts" to (parts - "year"))))
        assertNull(TodayWidgetSnapshot.parse(input("dateParts" to (parts + ("day" to "a".repeat(41))))))
    }

    @Test fun onlySupportedNavigationIsAdmitted() {
        assertEquals(mapOf("action" to "attention"), TodayWidgetNavigation.parse("attention", null)!!.toMap())
        assertEquals(mapOf("action" to "today"), TodayWidgetNavigation.parse("today", "ignored")!!.toMap())
        assertEquals(mapOf("action" to "quickAdd"), TodayWidgetNavigation.parse("quickAdd", null)!!.toMap())
        assertEquals(mapOf("action" to "details", "commitmentId" to "id"),
            TodayWidgetNavigation.parse("details", "id")!!.toMap())
        assertNull(TodayWidgetNavigation.parse("details", null))
        assertNull(TodayWidgetNavigation.parse("details", " "))
        assertNull(TodayWidgetNavigation.parse("confirm", "id"))
    }
}
