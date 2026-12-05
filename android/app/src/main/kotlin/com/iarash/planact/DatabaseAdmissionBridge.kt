package com.iarash.planact

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.system.Os
import android.system.OsConstants
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

internal object NativeDatabaseAdmission {
    private var broker: DatabaseAdmission? = null
    @Synchronized fun broker(context: Context): DatabaseAdmission = broker ?: DatabaseAdmission(
        File(context.noBackupFilesDir, "database-admission-v1")) { directory ->
        check(directory.isDirectory)
        val fd = Os.open(directory.path, OsConstants.O_RDONLY, 0)
        try { Os.fsync(fd) } finally { Os.close(fd) }
    }.also { broker = it }

    fun validatePath(context: Context, path: String) {
        val file = File(path).canonicalFile
        val root = File(context.applicationInfo.dataDir).canonicalFile
        require(file.path.startsWith(root.path + File.separator) && file.name == "planact.sqlite")
    }
}

/** Each engine owns its tokens. Engine teardown never releases an unclosed DB:
 * on unexpected loss process death, not a timer, releases the kernel lock. */
internal class DatabaseAdmissionBridge(context: Context, messenger: BinaryMessenger) {
    private val app = context.applicationContext
    private val broker = NativeDatabaseAdmission.broker(app)
    private val owned = mutableSetOf<String>()
    // Acquires may wait; releases must never queue behind a waiting acquire.
    private val worker = Executors.newCachedThreadPool()
    private val main = Handler(Looper.getMainLooper())
    init {
        MethodChannel(messenger, "planact/database-admission").setMethodCallHandler { call, result ->
            worker.execute {
                try {
                    val token = call.argument<String>("token")
                    val value: Any? = when (call.method) {
                        "acquire" -> {
                            NativeDatabaseAdmission.validatePath(app, call.argument<String>("path")!!)
                            val parent = call.argument<String>("parent")
                            if (parent != null) synchronized(owned) { check(parent in owned) }
                            val lease = broker.acquire(call.argument<Boolean>("exclusive") == true,
                                parent, call.argument<Boolean>("recovery") == true)
                            synchronized(owned) { owned.add(lease.token) }
                            mapOf("token" to lease.token, "generation" to lease.generation)
                        }
                        "release" -> {
                            synchronized(owned) { check(token in owned) }
                            broker.release(token!!)
                            synchronized(owned) { owned.remove(token) }
                            null
                        }
                        "beginReplacement" -> {
                            synchronized(owned) { check(token in owned) }
                            broker.beginReplacement(token!!)
                        }
                        "commitReplacement" -> {
                            synchronized(owned) { check(token in owned) }
                            broker.commitReplacement(token!!)
                            null
                        }
                        "privateCloudPath" -> File(app.noBackupFilesDir, "cloud-backup-v1").also {
                            check(it.isDirectory || it.mkdirs())
                        }.let { File(it, "operations.sqlite").path }
                        else -> throw IllegalArgumentException("Unsupported admission operation")
                    }
                    main.post { result.success(value) }
                } catch (_: Exception) {
                    main.post { result.error("database_admission", "Database admission unavailable", null) }
                }
            }
        }
    }
}
