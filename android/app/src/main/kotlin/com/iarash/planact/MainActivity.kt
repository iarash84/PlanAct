package com.iarash.planact

import android.content.Intent
import android.content.Context
import android.net.Uri
import android.provider.Settings
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/** The engine owns live database connections, not an individual Activity.
 * Destroying an Activity cannot prove those connections have closed. Keep the
 * foreground engine until process death, which also releases its OS locks.
 * The background SMS engine remains separately owned by its job service.
 */
internal object ForegroundEngine {
    private var engine: FlutterEngine? = null

    @Synchronized
    fun obtain(context: Context): FlutterEngine = engine ?: FlutterEngine(
        context.applicationContext
    ).also {
        DatabaseAdmissionBridge(context.applicationContext, it.dartExecutor.binaryMessenger)
        engine = it
    }
}

class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // A restored FlutterFragment resolves its cached engine during super.
        // Process death clears the cache even when Android retains the task.
        getCachedEngineId()
        super.onCreate(savedInstanceState)
    }

    override fun getCachedEngineId(): String {
        // Use the cached-engine Fragment builder as well: the new-engine
        // builder otherwise defaults to destroying even a provided engine.
        val id = "planact-foreground"
        FlutterEngineCache.getInstance().put(id, ForegroundEngine.obtain(this))
        return id
    }

    override fun shouldDestroyEngineWithHost(): Boolean = false

    private var googleAuthorization: GoogleDriveAuthorizationBridge? = null
    private var googleDrive: GoogleDriveProviderBridge? = null
    private var cloudKeyVault: CloudKeyVaultBridge? = null
    private var notificationSettingsResult: MethodChannel.Result? = null
    private val notificationSettingsRequestCode = 4102
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Admission is bound once by ForegroundEngine: rebinding would lose the
        // token ownership set while the retained engine still holds connections.
        googleAuthorization = GoogleDriveAuthorizationBridge(this).also { bridge ->
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, GoogleDriveAuthorizationBridge.CHANNEL)
                .setMethodCallHandler(bridge::handle)
        }
        googleDrive = GoogleDriveProviderBridge(this).also { bridge ->
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, GoogleDriveProviderBridge.CHANNEL)
                .setMethodCallHandler(bridge::handle)
        }
        cloudKeyVault = CloudKeyVaultBridge(this).also { bridge ->
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CloudKeyVaultBridge.CHANNEL)
                .setMethodCallHandler(bridge::handle)
        }
        SmsBackgroundRuntime.bind(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        SmsDetectionNotifications.recordTap(applicationContext, intent)
        TodayWidgetProvider.recordLaunch(applicationContext, intent)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SeasonalIconLauncher.CHANNEL)
            .setMethodCallHandler { call, result -> SeasonalIconLauncher.handle(applicationContext, call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TodayWidgetProvider.CHANNEL)
            .setMethodCallHandler { call, result -> TodayWidgetProvider.handle(applicationContext, call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "planact/sms-notifications")
            .setMethodCallHandler { call, result -> SmsDetectionNotifications.handle(this, call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "planact/alarms")
            .setMethodCallHandler { call, result -> AlarmBridge.handle(applicationContext, call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "planact/reminder-settings")
            .setMethodCallHandler { call, result ->
                if (call.method != "openNotificationSettings") {
                    result.notImplemented()
                } else if (notificationSettingsResult != null) {
                    result.error("settings_busy", "Notification settings are already open", null)
                } else {
                    notificationSettingsResult = result
                    try {
                        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        startActivityForResult(intent, notificationSettingsRequestCode)
                    } catch (_: Exception) {
                        try {
                            startActivityForResult(
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.parse("package:$packageName")),
                                notificationSettingsRequestCode
                            )
                        } catch (_: Exception) {
                            notificationSettingsResult = null
                            result.error("settings_unavailable", "Notification settings are unavailable", null)
                        }
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "planact/sms")
            .setMethodCallHandler { call, result -> SmsBridge.configureMethods(this, call, result) }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "planact/sms/events")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) { SmsBridge.attach(events) }
                override fun onCancel(arguments: Any?) { }
            })
        if (!flutterEngine.dartExecutor.isExecutingDart) {
            flutterEngine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        googleAuthorization?.onActivityResult(requestCode, resultCode, data)
        googleDrive?.onActivityResult(requestCode, resultCode, data)
        cloudKeyVault?.onActivityResult(requestCode, resultCode)
        if (requestCode == notificationSettingsRequestCode) {
            val result = notificationSettingsResult
            notificationSettingsResult = null
            result?.success(null)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (TodayWidgetProvider.recordLaunch(applicationContext, intent)) {
            flutterEngine?.let { engine ->
                MethodChannel(engine.dartExecutor.binaryMessenger, TodayWidgetProvider.CHANNEL)
                    .invokeMethod("navigationAvailable", null)
            }
        }
        SmsDetectionNotifications.recordTap(applicationContext, intent)
        flutterEngine?.let { engine ->
            MethodChannel(engine.dartExecutor.binaryMessenger, "planact/sms-notifications")
                .invokeMethod("tapAvailable", null)
        }
    }

    override fun onResume() {
        super.onResume()
        SeasonalIconLauncher.reconcileInBackground(applicationContext)
        TodayWidgetRefresh.bind(this) {
            flutterEngine?.let { engine ->
                MethodChannel(engine.dartExecutor.binaryMessenger, TodayWidgetProvider.CHANNEL)
                    .invokeMethod("refreshRequested", null)
            }
        }
    }

    override fun onPause() {
        TodayWidgetRefresh.unbind(this)
        googleAuthorization?.onPause()
        googleDrive?.onPause()
        cloudKeyVault?.onPause()
        super.onPause()
    }

    override fun onDestroy() {
        TodayWidgetRefresh.unbind(this)
        googleAuthorization?.onDestroy()
        googleAuthorization = null
        googleDrive?.onDestroy()
        googleDrive = null
        cloudKeyVault?.onDestroy()
        cloudKeyVault = null
        flutterEngine?.let { SmsBackgroundRuntime.detach(it.dartExecutor.binaryMessenger) }
        SmsDetectionNotifications.detach()
        SmsBridge.onActivityDestroyed(this)
        notificationSettingsResult?.error("activity_destroyed", "Activity was closed", null)
        notificationSettingsResult = null
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        SmsBridge.onRequestPermissionsResult(this, requestCode)
        if (requestCode == SmsDetectionNotifications.PERMISSION_REQUEST) {
            SmsDetectionNotifications.permissionFinished(this)
        }
    }
}
