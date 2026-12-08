package com.iarash.planact

import java.time.LocalDate
import java.time.ZonedDateTime

/** Dates are projected by Dart; native code never invents holiday/calendar rules. */
internal data class SeasonalIconWindow(val key: String, val start: LocalDate, val end: LocalDate)

internal object SeasonalIconPolicy {
    val keys = listOf("default", "nowruz", "yalda", "christmas", "valentines")

    fun parseWindows(value: Any?): List<SeasonalIconWindow> {
        require(value is List<*> && value.size <= 64) { "Invalid seasonal windows" }
        return value.map { raw ->
            require(raw is Map<*, *>) { "Invalid seasonal window" }
            val key = raw["key"] as? String
            require(key in keys.drop(1)) { "Unknown seasonal icon" }
            val start = parseDate(raw["start"])
            val end = parseDate(raw["end"])
            require(!end.isBefore(start)) { "Reversed seasonal window" }
            SeasonalIconWindow(key!!, start, end)
        }
    }

    private fun parseDate(value: Any?): LocalDate {
        require(value is String && Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}").matches(value)) {
            "Invalid civil date"
        }
        return LocalDate.parse(value)
    }

    fun select(enabled: Boolean, windows: List<SeasonalIconWindow>, today: LocalDate): String =
        if (!enabled) "default" else windows.firstOrNull {
            !today.isBefore(it.start) && !today.isAfter(it.end)
        }?.key ?: "default"

    fun nextMidnight(now: ZonedDateTime): Long =
        now.toLocalDate().plusDays(1).atStartOfDay(now.zone).toInstant().toEpochMilli()
}

/** Testable ordering: a failed durable save must never reach the launcher. */
internal object SeasonalIconSync {
    fun apply(commit: () -> Boolean, reconcile: () -> Unit) {
        check(commit()) { "Seasonal icon cache could not be saved" }
        reconcile()
    }
}
