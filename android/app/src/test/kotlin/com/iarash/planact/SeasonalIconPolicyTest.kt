package com.iarash.planact

import org.junit.Assert.*
import org.junit.Test
import java.io.File
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime

class SeasonalIconPolicyTest {
    private fun date(value: String) = LocalDate.parse(value)
    private val windows = SeasonalIconPolicy.parseWindows(listOf(
        mapOf("key" to "yalda", "start" to "2026-12-20", "end" to "2026-12-22"),
        mapOf("key" to "christmas", "start" to "2026-12-22", "end" to "2027-01-02")
    ))

    @Test fun inclusiveBoundsAndOrderedPriority() {
        assertEquals("default", SeasonalIconPolicy.select(true, windows, date("2026-12-19")))
        assertEquals("yalda", SeasonalIconPolicy.select(true, windows, date("2026-12-20")))
        assertEquals("yalda", SeasonalIconPolicy.select(true, windows, date("2026-12-22")))
        assertEquals("christmas", SeasonalIconPolicy.select(true, windows, date("2027-01-02")))
        assertEquals("default", SeasonalIconPolicy.select(true, windows, date("2027-01-03")))
        assertEquals("default", SeasonalIconPolicy.select(false, windows, date("2026-12-20")))
        assertEquals("default", SeasonalIconPolicy.select(true, emptyList(), date("2026-12-20")))
    }

    @Test fun rejectsUnknownMalformedAndReversedWindows() {
        listOf(
            mapOf("key" to "unknown", "start" to "2026-12-20", "end" to "2026-12-22"),
            mapOf("key" to "yalda", "start" to "2026-2-20", "end" to "2026-12-22"),
            mapOf("key" to "yalda", "start" to "2026-02-30", "end" to "2026-12-22"),
            mapOf("key" to "yalda", "start" to "2026-12-23", "end" to "2026-12-22")
        ).forEach { raw ->
            try { SeasonalIconPolicy.parseWindows(listOf(raw)); fail("Invalid window admitted") }
            catch (_: RuntimeException) { }
        }
    }

    @Test fun nextMidnightUsesCivilDayAcrossDstAndYearBoundary() {
        val zone = ZoneId.of("America/Los_Angeles")
        val spring = ZonedDateTime.of(2026, 3, 8, 0, 0, 0, 0, zone)
        assertEquals(23 * 60 * 60 * 1000L,
            SeasonalIconPolicy.nextMidnight(spring) - spring.toInstant().toEpochMilli())
        val fall = ZonedDateTime.of(2026, 11, 1, 0, 0, 0, 0, zone)
        assertEquals(25 * 60 * 60 * 1000L,
            SeasonalIconPolicy.nextMidnight(fall) - fall.toInstant().toEpochMilli())
        val year = ZonedDateTime.of(2026, 12, 31, 23, 59, 0, 0, zone)
        assertEquals(ZonedDateTime.of(2027, 1, 1, 0, 0, 0, 0, zone).toInstant().toEpochMilli(),
            SeasonalIconPolicy.nextMidnight(year))
    }

    @Test fun failedCommitNeverSwitchesAndSwitchFailurePropagates() {
        var switched = false
        try { SeasonalIconSync.apply({ false }, { switched = true }); fail("Commit failure ignored") }
        catch (_: IllegalStateException) { }
        assertFalse(switched)
        val order = mutableListOf<String>()
        SeasonalIconSync.apply({ order.add("commit"); true }, { order.add("switch") })
        assertEquals(listOf("commit", "switch"), order)
        try { SeasonalIconSync.apply({ true }, { throw SecurityException() }); fail("Switch failure ignored") }
        catch (_: SecurityException) { }
    }

    @Test fun manifestKeepsExplicitActivityAndOnlyDefaultAliasEnabled() {
        val manifest = File("src/main/AndroidManifest.xml").readText()
        val activity = manifest.substringAfter("android:name=\".MainActivity\"").substringBefore("</activity>")
        assertFalse(activity.contains("CATEGORY_LAUNCHER"))
        assertFalse(activity.contains("android.intent.category.LAUNCHER"))
        assertFalse(activity.contains("android:enabled=\"false\""))
        val aliases = Regex("<activity-alias[\\s\\S]*?</activity-alias>").findAll(manifest).toList()
        assertEquals(5, aliases.size)
        assertEquals(1, aliases.count { it.value.contains("android:enabled=\"true\"") })
        val expectedThemes = mapOf(
            ".LauncherDefault" to "@style/LaunchTheme",
            ".LauncherNowruz" to "@style/LaunchThemeNowruz",
            ".LauncherYalda" to "@style/LaunchThemeYalda",
            ".LauncherChristmas" to "@style/LaunchThemeChristmas",
            ".LauncherValentines" to "@style/LaunchThemeValentines"
        )
        aliases.forEach {
            assertTrue(it.value.contains("android:targetActivity=\".MainActivity\""))
            assertTrue(it.value.contains("android.intent.category.LAUNCHER"))
            val name = Regex("android:name=\"([^\"]+)\"").find(it.value)!!.groupValues[1]
            assertTrue(it.value.contains("android:theme=\"${expectedThemes.getValue(name)}\""))
        }
        val styleSets = listOf("values", "values-night", "values-v31", "values-night-v31")
        expectedThemes.values.filterNot { it == "@style/LaunchTheme" }.forEach { theme ->
            val name = theme.removePrefix("@style/")
            styleSets.forEach { directory ->
                assertTrue(File("src/main/res/$directory/styles.xml").readText().contains("name=\"$name\""))
            }
        }
        val seasons = listOf("nowruz", "yalda", "christmas", "valentines")
        seasons.forEach { season ->
            listOf("drawable", "drawable-v21").forEach { directory ->
                val background = File("src/main/res/$directory/launch_background_$season.xml").readText()
                assertTrue(background.contains("@drawable/ic_launcher_${season}_foreground"))
            }
            listOf("values-v31", "values-night-v31").forEach { directory ->
                val styles = File("src/main/res/$directory/styles.xml").readText()
                assertTrue(styles.contains("@mipmap/ic_launcher_$season"))
            }
        }
        val sources = File("src/main/kotlin").walkTopDown().filter { it.extension == "kt" }
        sources.forEach { assertFalse(it.readText().contains("getLaunchIntentForPackage")) }
    }
}
