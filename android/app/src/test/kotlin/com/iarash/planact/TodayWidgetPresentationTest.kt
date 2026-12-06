package com.iarash.planact

import org.junit.Assert.*
import org.junit.Test

class TodayWidgetPresentationTest {
    private val light = TodayWidgetAppearance.KEYS.associateWith { 0xfff7fafbL }
    private val dark = TodayWidgetAppearance.KEYS.associateWith { 0xff101a1eL }
    private fun input(mode: Any = "system", day: Any = light): Map<String, Any> =
        mapOf("mode" to mode, "light" to day, "dark" to dark)

    @Test fun displayModeAndUnsignedColorsRoundTrip() {
        val appearance = TodayWidgetAppearance.parse(input())!!
        assertEquals(0xfff7fafb.toInt(), appearance.roles(false)["surface"])
        assertEquals(0xff101a1e.toInt(), appearance.roles(true)["surface"])
        assertEquals(appearance.light["primaryContainer"],
            appearance.roles(false)["primaryContainer"])
        assertEquals(appearance.dark["onPrimaryContainer"],
            appearance.roles(true)["onPrimaryContainer"])
        assertTrue("primaryContainer" in appearance.light)
        assertTrue("onPrimaryContainer" in appearance.dark)
        assertEquals(appearance, TodayWidgetAppearance.parse(appearance.toMap()))
        assertEquals(appearance.light, TodayWidgetAppearance.parse(input("light"))!!.roles(true))
        assertEquals(appearance.dark, TodayWidgetAppearance.parse(input("dark"))!!.roles(false))
    }

    @Test fun sharedRadiusRoundTripsAndOldCachesHaveSafeFallback() {
        assertEquals(16f, TodayWidgetAppearance.parse(input())!!.cornerRadius)
        val appearance = TodayWidgetAppearance.parse(input() + ("cornerRadius" to 20.0))!!
        assertEquals(20f, appearance.cornerRadius)
        assertEquals(appearance, TodayWidgetAppearance.parse(appearance.toMap()))
        for (invalid in listOf(-1.0, 100.0, Double.NaN, "wrong")) {
            assertEquals(16f, TodayWidgetAppearance.parse(input() + ("cornerRadius" to invalid))!!.cornerRadius)
        }
    }

    @Test fun malformedPresentationNeverBecomesPartiallyAppliedPalette() {
        assertNull(TodayWidgetAppearance.parse(null))
        assertNull(TodayWidgetAppearance.parse(input("other")))
        assertNull(TodayWidgetAppearance.parse(input(day = light - "text")))
        for (color in listOf(0x80112233L, -1, 0x100000000L, 1.0, "#ffffff")) {
            assertNull(TodayWidgetAppearance.parse(input(day = light + ("text" to color))))
        }
    }

    @Test fun tonalSurfacePreservesThemeRgbWithoutHighlights() {
        for (color in listOf(0xfff7fafb.toInt(), 0xff101a1e.toInt(), 0xff76508e.toInt())) {
            assertEquals(color and 0x00ffffff, TodayWidgetTonal.surface(color) and 0x00ffffff)
            assertEquals(250, TodayWidgetTonal.surface(color) ushr 24)
        }
    }

    @Test fun compactHeightHasSummaryAndResizingGraduallyRevealsRows() {
        assertEquals(0, TodayWidgetLayout.capacity(320, 140, 1f))
        assertEquals(1, TodayWidgetLayout.capacity(250, 240, 1f))
        assertEquals(1, TodayWidgetLayout.capacity(320, 240, 1f))
        assertTrue(TodayWidgetLayout.capacity(320, 360, 1f) >= 2)
        assertEquals(3, TodayWidgetLayout.capacity(320, 480, 1f))
        assertEquals(3, TodayWidgetLayout.capacity(320, 600, 1f))
        assertEquals(1, TodayWidgetLayout.capacity(180, 248, 1f))
        assertEquals(0, TodayWidgetLayout.capacity(320, 248, 2f))
    }

    @Test fun privacyStalenessEmptyAndLackOfSpaceAreDistinct() {
        assertEquals(TodayWidgetState.UNAVAILABLE,
            TodayWidgetState.resolve(false, false, true, 0, 0))
        assertEquals(TodayWidgetState.PRIVATE,
            TodayWidgetState.resolve(true, false, true, 3, 3))
        assertEquals(TodayWidgetState.STALE,
            TodayWidgetState.resolve(true, false, false, 3, 3))
        assertEquals(TodayWidgetState.EMPTY,
            TodayWidgetState.resolve(true, true, false, 0, 0))
        assertEquals(TodayWidgetState.COMPACT,
            TodayWidgetState.resolve(true, true, false, 3, 0))
        assertEquals(TodayWidgetState.ROWS,
            TodayWidgetState.resolve(true, true, false, 3,
                TodayWidgetLayout.capacity(250, 240, 1f)))
    }

    @Test fun resizeBudgetNeverAddsRowsWhenSpaceShrinksOrFontGrows() {
        assertEquals(0, TodayWidgetLayout.capacity(180, 180, 1f))
        assertEquals(3, TodayWidgetLayout.capacity(400, 800, 1f))
        assertTrue(TodayWidgetLayout.capacity(320, 400, 2f) < TodayWidgetLayout.capacity(320, 400, 1f))
        assertTrue(TodayWidgetLayout.capacity(320, 480, 2f) >= 1)
        for (width in listOf(180, 240, 320, 600)) {
            for (height in 180..1000 step 20) {
                val capacity = TodayWidgetLayout.capacity(width, height, 1f)
                assertTrue(capacity in 0..3)
                assertTrue(TodayWidgetLayout.capacity(width, height, 2f) <= capacity)
                assertTrue(TodayWidgetLayout.capacity(width, height - 20, 1f) <= capacity)
                assertTrue(TodayWidgetLayout.capacity(width - 20, height, 1f) <= capacity)
            }
        }
    }
}
