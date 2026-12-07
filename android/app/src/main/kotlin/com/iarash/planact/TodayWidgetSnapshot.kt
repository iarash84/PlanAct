package com.iarash.planact

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/** Cache policy only: never reads domain data or invents a fresh generation time. */
internal data class TodayWidgetRow(val commitmentId: String, val title: String, val subtitle: String)

internal data class TodayWidgetSnapshot(
    val dateKey: String,
    val dateLabel: String,
    val generatedAt: Long,
    val attentionCount: Int,
    val private: Boolean,
    val rows: List<TodayWidgetRow>,
    val appearance: TodayWidgetAppearance? = null,
    val dateParts: Map<String, String> = emptyMap(),
) {
    fun isFresh(now: Long, zone: ZoneId): Boolean =
        generatedAt <= now && now - generatedAt <= MAX_AGE &&
            Instant.ofEpochMilli(now).atZone(zone).toLocalDate().toString() == dateKey &&
            Instant.ofEpochMilli(generatedAt).atZone(zone).toLocalDate().toString() == dateKey

    companion object {
        const val MAX_AGE = 30 * 60 * 1000L

        fun parse(value: Any?): TodayWidgetSnapshot? = runCatching {
            val map = value as? Map<*, *> ?: return null
            val dateKey = map["dateKey"] as? String ?: return null
            if (!Regex("\\d{4}-\\d{2}-\\d{2}").matches(dateKey)) return null
            LocalDate.parse(dateKey)
            val label = map["dateLabel"] as? String ?: return null
            if (label.isBlank() || label.length > 200) return null
            val generated = integer(map["generatedAt"]) ?: return null
            val count = integer(map["attentionCount"]) ?: return null
            if (generated < 0 || count !in 0..Int.MAX_VALUE.toLong()) return null
            val private = map["private"] as? Boolean ?: return null
            val rawRows = map["rows"] as? List<*> ?: return null
            if (rawRows.size > 3) return null
            // Even a malformed private publisher cannot put titles into persistent cache.
            val rows = if (private) emptyList() else rawRows.map {
                val row = it as? Map<*, *> ?: return null
                val id = row["commitmentId"] as? String ?: return null
                val title = row["title"] as? String ?: return null
                val subtitle = row["subtitle"] as? String ?: return null
                if (id.isBlank() || id.length > 256 || title.isBlank() ||
                    title.length > 500 || subtitle.length > 500) return null
                TodayWidgetRow(id, title, subtitle)
            }
            TodayWidgetSnapshot(dateKey, label, generated, count.toInt(), private, rows,
                TodayWidgetAppearance.parse(map["appearance"]),
                (map["dateParts"] as? Map<*, *>)?.let { parts ->
                    listOf("day", "month", "weekday", "year").associateWith { key ->
                        (parts[key] as? String)?.takeIf { it.isNotBlank() && it.length <= 40 }
                            ?: return null
                    }
                } ?: emptyMap())
        }.getOrNull()

        private fun integer(value: Any?): Long? = when (value) {
            is Int -> value.toLong()
            is Long -> value
            else -> null
        }
    }
}

internal data class TodayWidgetNavigation(val action: String, val commitmentId: String? = null) {
    fun toMap(): Map<String, String> = if (commitmentId == null) mapOf("action" to action)
        else mapOf("action" to action, "commitmentId" to commitmentId)

    companion object {
        fun parse(action: String?, id: String?): TodayWidgetNavigation? = when (action) {
            "today", "attention", "quickAdd" -> TodayWidgetNavigation(action)
            "details" -> id?.takeIf { it.isNotBlank() && it.length <= 256 }
                ?.let { TodayWidgetNavigation(action, it) }
            else -> null
        }
    }
}
