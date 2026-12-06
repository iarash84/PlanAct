package com.iarash.planact

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.content.res.Configuration
import android.view.View
import android.widget.RemoteViews
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.text.NumberFormat
import java.time.ZoneId
import java.util.Locale

/** Owns only a disposable, backup-excluded app-private presentation cache. */
class TodayWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { render(context, manager, it) }
        TodayWidgetRefresh.request()
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager,
        id: Int, options: Bundle) {
        render(context, manager, id)
        TodayWidgetRefresh.request()
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action in setOf(Intent.ACTION_DATE_CHANGED, Intent.ACTION_TIME_CHANGED,
                Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_BOOT_COMPLETED,
                Intent.ACTION_MY_PACKAGE_REPLACED)) rerender(context)
    }

    companion object {
        const val CHANNEL = "planact/today_widget"
        private const val PREFS = "planact_today_widget"
        private const val LAUNCH = "com.iarash.planact.TODAY_WIDGET"
        private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        fun handle(context: Context, call: MethodCall, result: MethodChannel.Result) {
            try {
                when (call.method) {
                    "publish" -> {
                        val snapshot = TodayWidgetSnapshot.parse(call.arguments)
                        // Invalid input replaces any formerly public rows with a safe empty cache.
                        val edit = prefs(context).edit().remove("snapshot")
                        if (snapshot != null) edit.putString("snapshot", encode(snapshot).toString())
                        val saved = edit.commit()
                        rerender(context)
                        if (!saved) result.error("widget_cache_write", "Widget cache could not be saved", null)
                        else if (snapshot == null) result.error("invalid_snapshot", "Invalid widget snapshot", null)
                        else result.success(null)
                    }
                    "invalidate" -> {
                        val saved = prefs(context).edit().remove("snapshot").commit()
                        rerender(context)
                        if (saved) result.success(null)
                        else result.error("widget_cache_write", "Widget cache could not be cleared", null)
                    }
                    "takeNavigation" -> {
                        val store = prefs(context)
                        val navigation = TodayWidgetNavigation.parse(store.getString("action", null),
                            store.getString("commitmentId", null))
                        if (!store.edit().remove("action").remove("commitmentId").commit()) {
                            result.error("widget_navigation_write", "Widget navigation could not be taken", null)
                        } else result.success(navigation?.toMap())
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                // No arguments, titles, IDs or other personal data enter logs/errors.
                result.error("widget_unavailable", "Widget operation is unavailable", null)
            }
        }

        /** Latest pending tap wins; consumed intent extras prevent recreation replay. */
        fun recordLaunch(context: Context, intent: Intent?): Boolean {
            if (intent?.action != LAUNCH) return false
            val navigation = TodayWidgetNavigation.parse(intent.getStringExtra("widgetAction"),
                intent.getStringExtra("commitmentId")) ?: return false
            val saved = prefs(context).edit().putString("action", navigation.action)
                .putString("commitmentId", navigation.commitmentId).commit()
            if (saved) {
                intent.removeExtra("widgetAction")
                intent.removeExtra("commitmentId")
            }
            return saved
        }

        private fun encode(snapshot: TodayWidgetSnapshot): JSONObject = JSONObject().apply {
            put("dateKey", snapshot.dateKey)
            put("dateLabel", snapshot.dateLabel)
            if (snapshot.dateParts.isNotEmpty()) put("dateParts", JSONObject(snapshot.dateParts))
            put("generatedAt", snapshot.generatedAt)
            put("attentionCount", snapshot.attentionCount)
            put("private", snapshot.private)
            snapshot.appearance?.let { put("appearance", JSONObject(it.toMap())) }
            put("rows", JSONArray().apply {
                snapshot.rows.forEach { row -> put(JSONObject().apply {
                    put("commitmentId", row.commitmentId)
                    put("title", row.title)
                    put("subtitle", row.subtitle)
                }) }
            })
        }

        private fun read(context: Context): TodayWidgetSnapshot? = runCatching {
            val raw = prefs(context).getString("snapshot", null) ?: return null
            val json = JSONObject(raw)
            val rows = json.getJSONArray("rows")
            TodayWidgetSnapshot.parse(mapOf(
                "dateParts" to json.optJSONObject("dateParts")?.let { parts ->
                    listOf("day", "month", "weekday", "year").associateWith { parts.opt(it) } },
                "dateKey" to json.get("dateKey"), "dateLabel" to json.get("dateLabel"),
                "generatedAt" to json.get("generatedAt"), "attentionCount" to json.get("attentionCount"),
                "appearance" to json.optJSONObject("appearance")?.let { appearance ->
                    mapOf("mode" to appearance.optString("mode"),
                        "cornerRadius" to appearance.optDouble("cornerRadius", 16.0),
                        "light" to appearance.optJSONObject("light")?.let { palette ->
                            TodayWidgetAppearance.KEYS.associateWith { palette.opt(it) } },
                        "dark" to appearance.optJSONObject("dark")?.let { palette ->
                            TodayWidgetAppearance.KEYS.associateWith { palette.opt(it) } })
                },
                "private" to json.get("private"), "rows" to (0 until rows.length()).map { index ->
                    val row = rows.getJSONObject(index)
                    mapOf("commitmentId" to row.get("commitmentId"), "title" to row.get("title"),
                        "subtitle" to row.get("subtitle"))
                }))
        }.getOrNull()

        private fun launch(context: Context, action: String, id: String? = null): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                this.action = LAUNCH
                data = Uri.Builder().scheme("planact-widget").authority(action)
                    .apply { if (id != null) appendPath(id) }.build()
                flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra("widgetAction", action)
                if (id != null) putExtra("commitmentId", id)
            }
            return PendingIntent.getActivity(context, 0, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        fun rerender(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            manager.getAppWidgetIds(ComponentName(context, TodayWidgetProvider::class.java))
                .forEach { render(context, manager, it) }
        }

        private fun applyAppearance(context: Context, views: RemoteViews,
            appearance: TodayWidgetAppearance?, attention: Boolean, width: Int, height: Int) {
            val systemDark = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
                Configuration.UI_MODE_NIGHT_YES
            val roles = appearance?.roles(systemDark) ?: mapOf(
                "surface" to context.getColor(R.color.today_widget_surface),
                "card" to context.getColor(R.color.today_widget_card),
                "outline" to context.getColor(R.color.today_widget_outline),
                "text" to context.getColor(R.color.today_widget_text),
                "muted" to context.getColor(R.color.today_widget_muted),
                "primary" to context.getColor(R.color.today_widget_action),
                "onPrimary" to context.getColor(R.color.today_widget_on_action),
                "primaryContainer" to context.getColor(R.color.today_widget_primary_container),
                "onPrimaryContainer" to context.getColor(R.color.today_widget_on_primary_container),
                "attention" to context.getColor(R.color.today_widget_attention),
                "attentionContainer" to context.getColor(R.color.today_widget_attention_container))
            val radius = appearance?.cornerRadius ?: 16f
            // Color/geometry only; native text remains scalable, never rasterized.
            // Fixed dp-resolution cap bounds RemoteViews bitmap IPC memory.
            val density = 1f
            val w = (width.coerceIn(140, 320) * density).toInt().coerceAtLeast(1)
            val h = (height.coerceIn(140, 320) * density).toInt().coerceAtLeast(1)
            val bitmap = android.graphics.Bitmap.createBitmap(w, h, android.graphics.Bitmap.Config.ARGB_8888)
            val canvas = android.graphics.Canvas(bitmap)
            android.graphics.drawable.GradientDrawable().apply {
                cornerRadius = radius * density
                setColor(TodayWidgetTonal.surface(roles.getValue("surface")))
                setStroke(density.toInt().coerceAtLeast(1), roles.getValue("outline"))
                setBounds(0, 0, w, h)
                draw(canvas)
            }
            views.setInt(R.id.widget_root, "setBackgroundColor", android.graphics.Color.TRANSPARENT)
            views.setImageViewBitmap(R.id.widget_surface, bitmap)
            // Geometry-only images work on API 30 too: setBackgroundColor would
            // replace the rounded drawable, and RemoteViews tint requires API 31.
            fun background(id: Int, role: String, imageWidth: Int, imageHeight: Int,
                outlined: Boolean = false) {
                val image = android.graphics.Bitmap.createBitmap(imageWidth.coerceIn(1, 512),
                    imageHeight.coerceIn(1, 512), android.graphics.Bitmap.Config.ARGB_8888)
                android.graphics.drawable.GradientDrawable().apply {
                    cornerRadius = radius
                    setColor(roles.getValue(role))
                    if (outlined) setStroke(1, roles.getValue("outline"))
                    setBounds(0, 0, image.width, image.height)
                    draw(android.graphics.Canvas(image))
                }
                views.setImageViewBitmap(id, image)
            }
            // Tint vector icons as icons (not text) on older RemoteViews hosts too.
            fun icon(id: Int, resource: Int, role: String) {
                val drawable = context.getDrawable(resource)!!.mutate()
                drawable.setTint(roles.getValue(role))
                val size = (24 * context.resources.displayMetrics.density).toInt().coerceAtLeast(1)
                val image = android.graphics.Bitmap.createBitmap(size, size, android.graphics.Bitmap.Config.ARGB_8888)
                drawable.setBounds(0, 0, size, size)
                drawable.draw(android.graphics.Canvas(image))
                views.setImageViewBitmap(id, image)
            }
            val contentWidth = (width - 24).coerceAtLeast(48)
            val scale = context.resources.configuration.fontScale.coerceAtLeast(1f)
            val capacity = TodayWidgetLayout.capacity(width, height, scale)
            background(R.id.widget_schedule_surface, "card", contentWidth,
                64 + capacity * 80, outlined = true)
            background(R.id.widget_count_surface, if (attention) "attentionContainer" else "card",
                contentWidth, 48, outlined = !attention)
            intArrayOf(R.id.widget_row_1_surface, R.id.widget_row_2_surface,
                R.id.widget_row_3_surface).forEach {
                background(it, "surface", contentWidth - 24, 72)
            }
            background(R.id.widget_add_surface, "primaryContainer", 48, 48)
            icon(R.id.widget_compact_add, R.drawable.today_widget_add, "onPrimaryContainer")
            icon(R.id.widget_count_icon, R.drawable.today_widget_attention_icon,
                if (attention) "attention" else "muted")
            views.setTextColor(R.id.widget_count_text,
                roles.getValue(if (attention) "attention" else "muted"))
            intArrayOf(R.id.widget_schedule_heading, R.id.widget_heading, R.id.widget_title_1, R.id.widget_title_2,
                R.id.widget_title_3).forEach { views.setTextColor(it, roles.getValue("text")) }
            intArrayOf(R.id.widget_date, R.id.widget_state, R.id.widget_compact_state, R.id.widget_subtitle_1,
                R.id.widget_subtitle_2, R.id.widget_subtitle_3).forEach {
                views.setTextColor(it, roles.getValue("muted")) }
        }

        private fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val snapshot = read(context)
            val fresh = snapshot?.isFresh(System.currentTimeMillis(), ZoneId.systemDefault()) == true
            val views = RemoteViews(context.packageName, R.layout.today_widget)
            views.setTextViewText(R.id.widget_date, if (fresh) snapshot.dateLabel
                else context.getString(R.string.today_widget_stale))
            val options = manager.getAppWidgetOptions(id)
            val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 240)
            val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250)
            val scale = context.resources.configuration.fontScale.coerceAtLeast(1f)
            val capacity = TodayWidgetLayout.capacity(width, height, scale)
            val state = TodayWidgetState.resolve(snapshot != null, fresh,
                snapshot?.private != false, snapshot?.rows?.size ?: 0, capacity)
            val attentionText = if (snapshot == null)
                context.getString(R.string.today_widget_unknown)
                else context.getString(if (fresh) R.string.today_widget_count
                    else R.string.today_widget_previous_count,
                    NumberFormat.getIntegerInstance(Locale.forLanguageTag("fa"))
                        .format(snapshot.attentionCount))
            views.setTextViewText(R.id.widget_count_text, attentionText)
            views.setContentDescription(R.id.widget_count, attentionText)
            val stateResource = when (state) {
                TodayWidgetState.UNAVAILABLE, TodayWidgetState.STALE -> R.string.today_widget_open_to_update
                TodayWidgetState.PRIVATE -> R.string.today_widget_private
                TodayWidgetState.EMPTY -> R.string.today_widget_no_rows
                TodayWidgetState.COMPACT -> R.string.today_widget_snapshot
                TodayWidgetState.ROWS -> R.string.today_widget_rows
            }
            views.setTextViewText(R.id.widget_state, context.getString(stateResource))
            views.setOnClickPendingIntent(R.id.widget_header, launch(context, "today"))
            views.setOnClickPendingIntent(R.id.widget_compact_add, launch(context, "quickAdd"))
            views.setOnClickPendingIntent(R.id.widget_count, launch(context, "attention"))
            views.setOnClickPendingIntent(R.id.widget_schedule, launch(context, "today"))
            views.setContentDescription(R.id.widget_header,
                context.getString(R.string.today_widget_today) + ". " +
                    (if (fresh) snapshot.dateLabel else context.getString(R.string.today_widget_stale)) + ". " +
                    context.getString(stateResource) + ". " +
                    attentionText)
            val containerIds = intArrayOf(R.id.widget_row_1, R.id.widget_row_2, R.id.widget_row_3)
            val titleIds = intArrayOf(R.id.widget_title_1, R.id.widget_title_2, R.id.widget_title_3)
            val subtitleIds = intArrayOf(R.id.widget_subtitle_1, R.id.widget_subtitle_2, R.id.widget_subtitle_3)
            val parts = if (fresh) snapshot.dateParts else emptyMap()
            views.setTextViewText(R.id.widget_heading,
                parts["day"] ?: context.getString(R.string.today_widget_today))
            if (parts.isNotEmpty()) {
                views.setTextViewText(R.id.widget_date,
                    parts.getValue("month") + "، " + parts.getValue("weekday") +
                    if (width >= 320 * scale) "، " + parts.getValue("year") else "")
            }
            // Full context remains available in the header's accessibility label.
            val showSchedule = height >= 208 * scale
            views.setViewVisibility(R.id.widget_heading, if (showSchedule) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_date, if (!showSchedule) View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.widget_count, View.VISIBLE)
            views.setViewVisibility(R.id.widget_schedule, if (showSchedule) View.VISIBLE else View.GONE)
            // Even the smallest layout explains why rows are absent, rather than
            // silently resembling an empty schedule. No title is exposed here.
            views.setViewVisibility(R.id.widget_compact_state, if (showSchedule) View.GONE else View.VISIBLE)
            views.setTextViewText(R.id.widget_compact_state, context.getString(stateResource))
            val rows = if (state == TodayWidgetState.ROWS) snapshot!!.rows.take(capacity) else emptyList()
            views.setViewVisibility(R.id.widget_rows, if (rows.isEmpty()) View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.widget_state, if (rows.isEmpty()) View.VISIBLE else View.GONE)
            applyAppearance(context, views, snapshot?.appearance, snapshot != null && snapshot.attentionCount > 0, width, height)
            containerIds.indices.forEach { index ->
                val row = rows.getOrNull(index)
                views.setViewVisibility(containerIds[index], if (row == null) View.GONE else View.VISIBLE)
                views.setTextViewText(titleIds[index], row?.title ?: "")
                views.setTextViewText(subtitleIds[index], row?.subtitle ?: "")
                views.setContentDescription(containerIds[index], row?.let { it.title + ". " + it.subtitle } ?: "")
                if (row != null) views.setOnClickPendingIntent(containerIds[index],
                    launch(context, "details", row.commitmentId))
            }
            manager.updateAppWidget(id, views)
        }
    }
}
