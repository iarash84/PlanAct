package com.iarash.planact

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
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
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager,
        id: Int, options: Bundle) = render(context, manager, id)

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
            put("generatedAt", snapshot.generatedAt)
            put("attentionCount", snapshot.attentionCount)
            put("private", snapshot.private)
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
                "dateKey" to json.get("dateKey"), "dateLabel" to json.get("dateLabel"),
                "generatedAt" to json.get("generatedAt"), "attentionCount" to json.get("attentionCount"),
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

        private fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val snapshot = read(context)
            val fresh = snapshot?.isFresh(System.currentTimeMillis(), ZoneId.systemDefault()) == true
            val views = RemoteViews(context.packageName, R.layout.today_widget)
            views.setTextViewText(R.id.widget_date, if (fresh) snapshot.dateLabel
                else context.getString(R.string.today_widget_stale))
            views.setTextViewText(R.id.widget_count, if (snapshot == null)
                context.getString(R.string.today_widget_unknown)
                else context.getString(R.string.today_widget_count,
                    NumberFormat.getIntegerInstance(Locale.forLanguageTag("fa"))
                        .format(snapshot.attentionCount)))
            views.setTextViewText(R.id.widget_state, context.getString(when {
                !fresh -> R.string.today_widget_open_to_update
                snapshot.private -> R.string.today_widget_private
                snapshot.rows.isEmpty() -> R.string.today_widget_no_rows
                else -> R.string.today_widget_snapshot
            }))
            views.setOnClickPendingIntent(R.id.widget_header, launch(context, "today"))
            views.setOnClickPendingIntent(R.id.widget_quick_add, launch(context, "quickAdd"))
            val containerIds = intArrayOf(R.id.widget_row_1, R.id.widget_row_2, R.id.widget_row_3)
            val titleIds = intArrayOf(R.id.widget_title_1, R.id.widget_title_2, R.id.widget_title_3)
            val subtitleIds = intArrayOf(R.id.widget_subtitle_1, R.id.widget_subtitle_2, R.id.widget_subtitle_3)
            // Reserve scaled space for the heading, count, state and Quick Add before rows.
            val height = manager.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 180)
            val scale = context.resources.configuration.fontScale.coerceAtLeast(1f)
            val capacity = ((height - 32 - 200 * scale) / (88 * scale)).toInt().coerceIn(0, 3)
            val rows = if (fresh && !snapshot.private) snapshot.rows.take(capacity) else emptyList()
            containerIds.indices.forEach { index ->
                val row = rows.getOrNull(index)
                views.setViewVisibility(containerIds[index], if (row == null) View.GONE else View.VISIBLE)
                views.setTextViewText(titleIds[index], row?.title ?: "")
                views.setTextViewText(subtitleIds[index], row?.subtitle ?: "")
                if (row != null) views.setOnClickPendingIntent(containerIds[index],
                    launch(context, "details", row.commitmentId))
            }
            manager.updateAppWidget(id, views)
        }
    }
}
