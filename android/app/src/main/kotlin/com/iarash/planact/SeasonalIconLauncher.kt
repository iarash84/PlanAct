package com.iarash.planact

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.time.ZonedDateTime

/** Disposable native cache, not the authoritative user preference or backup data. */
internal object SeasonalIconLauncher {
    const val CHANNEL = "planact/seasonal-icons"
    private const val PREFS = "planact_seasonal_icons_v1"
    private const val ACTION = "com.iarash.planact.SEASONAL_ICON_MIDNIGHT"
    private const val REQUEST = 6307
    // SharedPreferences can publish in memory even when commit returns false.
    // Do not let a later resume/broadcast consume that uncommitted process cache.
    private var cacheCommitFailed = false

    @Synchronized
    fun handle(context: Context, call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "reconcile") {
            result.notImplemented()
            return
        }
        try {
            val args = call.arguments as? Map<*, *> ?: throw IllegalArgumentException("Missing arguments")
            val enabled = args["enabled"] as? Boolean ?: throw IllegalArgumentException("Missing enabled")
            val windows = SeasonalIconPolicy.parseWindows(args["windows"])
            val encoded = JSONArray().apply {
                windows.forEach { window ->
                    put(JSONObject().put("key", window.key)
                        .put("start", window.start.toString()).put("end", window.end.toString()))
                }
            }.toString()
            SeasonalIconSync.apply(commit = {
                cacheCommitFailed = true
                val committed = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                    .putBoolean("enabled", enabled).putString("windows", encoded)
                    .putBoolean("synchronized", true).commit()
                cacheCommitFailed = !committed
                committed
            }, reconcile = { reconcileCached(context) })
            result.success(null)
        } catch (_: IllegalArgumentException) {
            result.error("seasonal_icons_invalid", "Invalid seasonal icon arguments", null)
        } catch (_: Exception) {
            // No private data or exception contents cross the channel/log boundary.
            // The committed cache is retained so retry can repair a partial old-API switch.
            result.error("seasonal_icons_failed", "Seasonal icon reconciliation failed", null)
        }
    }

    @Synchronized
    private fun reconcileCached(context: Context) {
        if (cacheCommitFailed) return
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        // Missing preference means ON, but no switching/scheduling before durable Dart sync.
        if (!prefs.getBoolean("synchronized", false)) return
        try {
            val json = JSONArray(prefs.getString("windows", "[]"))
            val raw = (0 until json.length()).map { index ->
                val item = json.getJSONObject(index)
                mapOf("key" to item.getString("key"), "start" to item.getString("start"),
                    "end" to item.getString("end"))
            }
            val windows = SeasonalIconPolicy.parseWindows(raw)
            val now = ZonedDateTime.now()
            val target = SeasonalIconPolicy.select(prefs.getBoolean("enabled", true), windows, now.toLocalDate())
            switch(context, target)
        } finally {
            // Also arrange a later repair after a transient launcher failure. Inexact alarms
            // can be delayed by Doze/force-stop; resume and system broadcasts repair as well.
            schedule(context, prefs.getBoolean("enabled", true))
        }
    }

    fun reconcileInBackground(context: Context) {
        try {
            reconcileCached(context.applicationContext)
        } catch (_: Exception) {
            // No UI exists here. Retry is bounded to next midnight/broadcast/resume;
            // there is deliberately no service, exact alarm, or tight retry loop.
            Log.w("PlanActSeasonalIcons", "Background launcher reconciliation failed; awaiting retry")
        }
    }

    private fun switch(context: Context, target: String) {
        val manager = context.packageManager
        val components = SeasonalIconPolicy.keys.associateWith {
            ComponentName(context.packageName, "${context.packageName}.Launcher${it.replaceFirstChar(Char::uppercaseChar)}")
        }
        val desired = components.map { (key, component) ->
            component to if (key == target) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        }.filter { (component, state) -> manager.getComponentEnabledSetting(component) != state }
        if (desired.isEmpty()) return
        if (Build.VERSION.SDK_INT >= 33) {
            manager.setComponentEnabledSettings(desired.map { (component, state) ->
                PackageManager.ComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
            })
        } else {
            // Older APIs have no batch transaction. Enable first so an interruption never
            // deliberately leaves zero launchers. OEM launchers may briefly show duplicates.
            val selected = components.getValue(target)
            manager.setComponentEnabledSetting(selected, PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP)
            desired.filter { it.first != selected }.forEach { (component, state) ->
                manager.setComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
            }
        }
    }

    private fun schedule(context: Context, enabled: Boolean) {
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pending = PendingIntent.getBroadcast(context, REQUEST,
            Intent(context, SeasonalIconReceiver::class.java).setAction(ACTION),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        if (!enabled) {
            alarm.cancel(pending)
            return
        }
        alarm.set(AlarmManager.RTC_WAKEUP, SeasonalIconPolicy.nextMidnight(ZonedDateTime.now()), pending)
    }
}

class SeasonalIconReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        SeasonalIconLauncher.reconcileInBackground(context)
    }
}
