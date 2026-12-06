package com.iarash.planact

/** Optional disposable presentation metadata. Invalid/old metadata uses native defaults. */
internal data class TodayWidgetAppearance(
    val mode: String,
    val light: Map<String, Int>,
    val dark: Map<String, Int>,
) {
    fun roles(systemDark: Boolean): Map<String, Int> =
        if (mode == "dark" || (mode == "system" && systemDark)) dark else light

    fun toMap(): Map<String, Any> = mapOf("mode" to mode,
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
            return TodayWidgetAppearance(mode, palette(map["light"]) ?: return null,
                palette(map["dark"]) ?: return null)
        }
    }
}

/** Conservative measured text budget; never reduces system text size. */
internal object TodayWidgetLayout {
    fun capacity(width: Int, height: Int, fontScale: Float): Int {
        val scale = fontScale.coerceAtLeast(1f)
        // Header, date, exact count, explanatory state and primary action wrap.
        val narrow = width < 280 * scale
        val chrome = 32 + (if (narrow) 300 else 248) * scale
        val row = 16 + (if (narrow) 116 else 100) * scale
        return ((height - chrome) / row).toInt().coerceIn(0, 3)
    }
}
