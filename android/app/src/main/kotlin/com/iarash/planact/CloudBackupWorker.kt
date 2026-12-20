package com.iarash.planact

import android.content.Context
import androidx.work.Worker
import androidx.work.WorkerParameters
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * AndroidX WorkManager job. Dart owns the whole pipeline; this worker only
 * starts a dedicated engine, binds the same admission boundaries as the
 * foreground and relays the durable result. No fake success: completion is
 * acknowledged by Dart after its own durable state transitions. Work data
 * carries non-secret identifiers only.
 */
class CloudBackupWorker(context: Context, parameters: WorkerParameters) :
    Worker(context, parameters) {

    private val latch = CountDownLatch(1)
    private val main = android.os.Handler(android.os.Looper.getMainLooper())
    @Volatile private var retry = false
    @Volatile private var engine: FlutterEngine? = null
    @Volatile private var channel: MethodChannel? = null
    @Volatile private var stopped = false

    override fun doWork(): Result {
        val app = applicationContext
        return try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(app)
            loader.ensureInitializationComplete(app, null)
            val flutter = FlutterEngine(app)
            engine = flutter
            val messenger = flutter.dartExecutor.binaryMessenger
            DatabaseAdmissionBridge(app, messenger)
            MethodChannel(messenger, CloudKeyVaultBridge.CHANNEL)
                .setMethodCallHandler(CloudKeyVaultBridge(null)::handle)
            MethodChannel(messenger, CloudWorkBridge.CHANNEL)
                .setMethodCallHandler { call, result -> CloudWorkBridge.handle(app, call, result) }
            MethodChannel(messenger, GoogleDriveWorkerBridge.CHANNEL)
                .setMethodCallHandler(GoogleDriveWorkerBridge(app)::handle)
            channel = MethodChannel(messenger, WORKER_CHANNEL).also { bridge ->
                bridge.setMethodCallHandler { call, result ->
                    when (call.method) {
                        "ready" -> result.success(
                            mapOf(
                                "cancelled" to stopped,
                                "generation" to (inputData.getLong("generation", -1)),
                                "kind" to (inputData.getString("kind") ?: "now"),
                                "backupId" to inputData.getString("backupId"),
                                "attempt" to inputData.getInt("attempt", 0),
                            ),
                        )
                        "isCancelled" -> result.success(stopped)
                        "complete" -> {
                            retry = call.argument<Boolean>("retry") == true
                            result.success(null)
                            latch.countDown()
                        }
                        else -> result.notImplemented()
                    }
                }
            }
            flutter.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(
                    loader.findAppBundlePath(),
                    "package:planact/features/cloud_backup/data/cloud_backup_worker_entrypoint.dart",
                    "cloudBackupWorkerMain",
                ),
            )
            // The transfer heartbeat keeps the durable lease alive; this upper
            // bound only prevents an orphaned process from occupying the slot.
            if (!latch.await(30, TimeUnit.MINUTES)) return Result.retry()
            if (retry) Result.retry() else Result.success()
        } catch (_: Exception) {
            // Durable operational state still governs; WorkManager backoff retries.
            Result.retry()
        } finally {
            main.post {
                channel?.setMethodCallHandler(null)
                channel = null
                engine?.destroy()
                engine = null
            }
        }
    }

    override fun onStopped() {
        stopped = true
        // Cooperative cancellation only; durable generation invalidation by the
        // user's stop command remains the authoritative rejection path.
        channel?.invokeMethod("stop", null)
    }

    companion object {
        const val WORKER_CHANNEL = "planact/cloud-worker"
    }
}
