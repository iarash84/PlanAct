package com.iarash.planact

import android.app.Activity
import android.app.KeyguardManager
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.os.UserManager
import android.util.Base64
import android.view.WindowManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Cloud root-key journeys. `create`/`reveal`/`copy` and fresh device
 * authentication are foreground-only; a background worker engine binds this
 * without an activity and may only `status`/`load` for scheduled encryption.
 * Key bytes and text never reach logs; the sensitive surface stays
 * FLAG_SECURE while a protected key journey is visible.
 */
internal class CloudKeyVaultBridge(private val activity: Activity?) {
    private val app: Context = activity?.applicationContext ?: throw IllegalStateException("context")
    private val vault = CloudKeyVault(app)
    private val main = android.os.Handler(android.os.Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var pending: MethodChannel.Result? = null
    private var protectedCall: MethodCall? = null
    private var externalUi = false

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method !in OPERATIONS) { result.notImplemented(); return }
        if (pending != null) { result.error("busy", "Key vault operation pending", null); return }
        try { validate(call) } catch (_: Exception) {
            result.error("invalidData", "Invalid key vault arguments", null); return
        }
        when (call.method) {
            "secureScreen" -> secureScreen(call, result)
            "deviceSecure" -> result.success(
                app.getSystemService(KeyguardManager::class.java).isDeviceSecure
            )
            "status" -> worker.execute {
                finish(result, runCatching { vault.retainedKeyId()?.let { mapOf("keyId" to it) } })
            }
            "load" -> worker.execute {
                finish(result, runCatching { mapOf("text" to encode(vault.load(string(call, "keyId")))) })
            }
            else -> requestProtected(call, result)
        }
    }

    private fun unlocked() = !app.isDeviceProtectedStorage &&
        app.getSystemService(UserManager::class.java).isUserUnlocked &&
        app.getSystemService(KeyguardManager::class.java).isDeviceSecure

    private fun secureScreen(call: MethodCall, result: MethodChannel.Result) {
        val window = activity?.window ?: run {
            result.error("incompatible", "Foreground journey required", null); return
        }
        if (call.argument<Boolean>("enable") == true) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        result.success(null)
    }

    /** Fresh, separate device credential confirmation per protected journey. */
    private fun requestProtected(call: MethodCall, result: MethodChannel.Result) {
        val activity = activity ?: run {
            result.error("incompatible", "Foreground journey required", null); return
        }
        if (!unlocked()) {
            result.error("deviceLocked", "Unlocked device with secure lock required", null); return
        }
        val manager = app.getSystemService(KeyguardManager::class.java)
        val intent = try { manager.createConfirmDeviceCredentialIntent(null, null) } catch (_: Exception) { null }
        if (intent == null) {
            result.error("deviceLocked", "Device authentication unavailable", null); return
        }
        pending = result
        protectedCall = call
        externalUi = true
        try {
            activity.startActivityForResult(intent, PROTECTED_REQUEST)
        } catch (_: Exception) {
            externalUi = false
            pending = null
            protectedCall = null
            result.error("deviceLocked", "Device authentication unavailable", null)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int) {
        if (requestCode != PROTECTED_REQUEST || !externalUi) return
        externalUi = false
        val result = pending
        val call = protectedCall
        pending = null
        protectedCall = null
        if (result == null || call == null) return
        if (resultCode != Activity.RESULT_OK) {
            result.error("cancelled", "Device authentication cancelled", null); return
        }
        worker.execute {
            finish(result, runCatching {
                when (call.method) {
                    "create" -> mapOf("text" to encode(vault.create(string(call, "keyId"))))
                    "reveal" -> mapOf("text" to encode(vault.load(string(call, "keyId"))))
                    "copy" -> {
                        val text = encode(vault.load(string(call, "keyId")))
                        app.getSystemService(ClipboardManager::class.java)
                            .setPrimaryClip(ClipData.newPlainText("PlanAct", text))
                        null
                    }
                    "authenticate" -> null
                    else -> throw GoogleDriveFailure("invalidData")
                }
            })
        }
    }

    fun onPause() {
        if (externalUi) return
        pending?.let { result ->
            pending = null
            protectedCall = null
            result.error("stale", "Key vault journey interrupted", null)
        }
    }

    fun onDestroy() = onPause()

    private fun finish(result: MethodChannel.Result, outcome: Result<Any?>) {
        main.post {
            outcome.onSuccess { result.success(it) }
                .onFailure { result.error(code(it), "Key vault unavailable", null) }
        }
    }

    private fun code(error: Throwable): String = when (error.message) {
        "device_locked" -> "deviceLocked"
        "key_exists" -> "stale"
        "storage_busy" -> "busy"
        "storage_unavailable" -> "incompatible"
        "invalid_data" -> "invalidData"
        "key_missing" -> "keyMissing"
        else -> (error as? GoogleDriveFailure)?.code ?: "incompatible"
    }

    companion object {
        const val CHANNEL = "planact/cloud-key-vault"
        private const val PROTECTED_REQUEST = 42021
        private val OPERATIONS = setOf(
            "status", "create", "load", "reveal", "copy", "secureScreen",
            "authenticate", "deviceSecure",
        )

        private fun string(call: MethodCall, key: String) =
            call.argument<String>(key) ?: throw GoogleDriveFailure("invalidData")

        private fun encode(bytes: ByteArray): String {
            val text = Base64.encodeToString(
                bytes, Base64.URL_SAFE or Base64.NO_PADDING or Base64.NO_WRAP
            )
            bytes.fill(0)
            return text
        }

        internal fun validate(call: MethodCall) {
            val args = call.arguments as? Map<*, *> ?: throw GoogleDriveFailure("invalidData")
            val required = when (call.method) {
                "status", "secureScreen", "authenticate", "deviceSecure" -> emptySet()
                else -> setOf("keyId")
            }
            require(args.keys.containsAll(required) && args.keys.all {
                it in required || (call.method == "secureScreen" && it == "enable")
            })
            if (call.method == "secureScreen") require(args["enable"] is Boolean)
            if ("keyId" in required) {
                val keyId = args["keyId"]
                require(keyId is String && keyId.length == 22)
            }
        }
    }
}
