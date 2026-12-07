package com.iarash.planact

/** Optional disposable presentation metadata. Invalid/old metadata uses native defaults. */
internal data class TodayWidgetAppearance(
    val mode: String,
    val light: Map<String, Int>,
    val dark: Map<String, Int>,
    val cornerRadius: Float = 16f,
) {
    fun roles(systemDark: Boolean): Map<String, Int> =
        if (mode == "dark" || (mode == "system" && systemDark)) dark else light

    fun toMap(): Map<String, Any> = mapOf("mode" to mode, "cornerRadius" to cornerRadius,
        "light" to light.mapValues { it.value.toLong() and 0xffffffffL },
        "dark" to dark.mapValues { it.value.toLong() and 0xffffffffL })

    companion object {
        val KEYS = setOf("surface", "card", "text", "muted", "outline", "primary",
            "onPrimary", "primaryContainer", "onPrimaryContainer", "attention",
            "attentionContainer")
        fun parse(value: Any?): TodayWidgetAppearance? {
            val map = value as? Map<*, *> ?: return null
            val mode = map["mode"] as? String ?: return null
            if (mode !in setOf("system", "light", "dark")) return null
            fun palette(raw: Any?): Map<String, Int>? {
                val colors = raw as? Map<*, *> ?: return null
                return KEYS.associateWith { key ->
                    val number = when (val v = colors[key]) {
                        is Int -> v.toLong()
                        is Long -> v
                        else -> return null
                    }
                    if (number !in 0xff000000L..0xffffffffL) return null
                    number.toInt()
                }
            }
            val radius = (map["cornerRadius"] as? Number)?.toFloat()
                ?.takeIf { it.isFinite() && it in 0f..32f } ?: 16f
            return TodayWidgetAppearance(mode, palette(map["light"]) ?: return null,
                palette(map["dark"]) ?: return null, radius)
        }
    }
}

/** Nearly opaque tonal surface, independent of wallpaper colors. */
internal object TodayWidgetTonal {
    const val SURFACE_ALPHA = 250
    fun surface(color: Int): Int = (color and 0x00ffffff) or (SURFACE_ALPHA shl 24)
}

/** Conservative measured text budget; never reduces system text size. */
internal object TodayWidgetLayout {
    fun capacity(width: Int, height: Int, fontScale: Float): Int {
        val scale = fontScale.coerceAtLeast(1f)
        // Matches XML: 24dp outer insets, two 4dp card gaps, 16dp schedule
        // insets, 60sp date header, 24sp heading and a >=48dp attention target.
        // Rows use one title and one subtitle line, with full spoken context.
        val narrow = width < 240 * scale
        val attention = maxOf(48f, 16 + (if (narrow) 40 else 20) * scale)
        val chrome = 48 + 84 * scale + attention
        val row = 16 + 42 * scale
        return ((height - chrome) / row).toInt().coerceIn(0, 3)
    }
}

/** Presentation state only; privacy takes precedence over freshness and space. */
internal enum class TodayWidgetState {
    UNAVAILABLE, PRIVATE, STALE, EMPTY, COMPACT, ROWS;

    companion object {
        fun resolve(available: Boolean, fresh: Boolean, private: Boolean,
            rowCount: Int, capacity: Int): TodayWidgetState = when {
            !available -> UNAVAILABLE
            private -> PRIVATE
            !fresh -> STALE
            rowCount == 0 -> EMPTY
            capacity == 0 -> COMPACT
            else -> ROWS
        }
    }
}
