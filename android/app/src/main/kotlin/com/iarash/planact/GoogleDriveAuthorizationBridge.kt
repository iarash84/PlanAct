package com.iarash.planact

import android.app.Activity
import android.app.KeyguardManager
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.os.UserManager
import androidx.lifecycle.Lifecycle
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.AuthorizationResult
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Scope
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Authorization foundation only: never returns/stores credentials or connects an account. */
internal class GoogleDriveAuthorizationBridge(private val activity: MainActivity) {
    private val attempts = GoogleAuthorizationAttempt()
    private var pending: MethodChannel.Result? = null
    private val client by lazy { Identity.getAuthorizationClient(activity) }

    private fun unlocked(): Boolean =
        !activity.isDeviceProtectedStorage &&
            activity.getSystemService(UserManager::class.java).isUserUnlocked &&
            activity.getSystemService(KeyguardManager::class.java).let {
                it.isDeviceSecure && !it.isKeyguardLocked
            }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "requestAppDataAuthorization") {
            result.notImplemented()
            return
        }
        // No ordinary installation entry point until personal-account and vault gates exist.
        if (activity.packageName != "com.iarash.planact.verification" ||
            activity.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) {
            result.error("incompatible", "Isolated debug verification only", null)
            return
        }
        if (call.arguments != null) {
            result.error("invalidData", "Arguments are not accepted", null)
            return
        }
        if (!unlocked() || !activity.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)) {
            result.error("deviceLocked", "Foreground unlocked device required", null)
            return
        }
        if (pending != null) {
            result.error("stale", "Authorization already pending", null)
            return
        }
        val id = try { attempts.begin() } catch (_: Exception) {
            result.error("incompatible", "Authorization unavailable", null)
            return
        }
        pending = result
        try {
            val request = AuthorizationRequest.builder()
                .setRequestedScopes(listOf(Scope(APP_DATA_SCOPE)))
                .setOptOutIncludingGrantedScopes(false)
                .build()
            client.authorize(request)
                .addOnSuccessListener { authorization ->
                    if (!attempts.owns(id)) return@addOnSuccessListener
                    if (!unlocked()) fail(id, "deviceLocked")
                    else if (authorization.hasResolution()) {
                        val intent = authorization.pendingIntent
                        if (intent == null || !attempts.resolution(id)) fail(id, "authorization")
                        else try {
                            activity.startIntentSenderForResult(intent.intentSender, id, null, 0, 0, 0)
                        } catch (_: Exception) { fail(id, "authorization") }
                    } else accept(id, authorization)
                }
                .addOnFailureListener { error -> fail(id, errorCode(error)) }
        } catch (_: Exception) { fail(id, "authorization") }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!attempts.owns(requestCode)) return
        if (resultCode != Activity.RESULT_OK) {
            complete(requestCode, null)
            return
        }
        try {
            accept(requestCode, client.getAuthorizationResultFromIntent(data))
        } catch (error: Exception) { fail(requestCode, errorCode(error)) }
    }

    private fun accept(id: Int, authorization: AuthorizationResult) {
        if (!attempts.owns(id)) return
        if (!unlocked() || activity.isFinishing || activity.isDestroyed) {
            fail(id, "deviceLocked")
        } else if (authorization.hasResolution() || authorization.accessToken.isNullOrBlank() ||
            authorization.grantedScopes.toSet() != setOf(APP_DATA_SCOPE)) {
            fail(id, "authorization")
        } else {
            // Do not retain the token, infer personal eligibility, or manufacture CloudAccount.
            complete(id, "authorizedNotConnected")
        }
    }

    private fun complete(id: Int, value: String?) {
        if (!attempts.finish(id)) return
        val result = pending
        pending = null
        result?.success(value)
    }

    private fun fail(id: Int, code: String) {
        if (!attempts.finish(id)) return
        val result = pending
        pending = null
        result?.error(code, "Google authorization did not connect an account", null)
    }

    fun onPause() { attempts.pause()?.let { fail(it, "stale") } }
    fun onDestroy() { attempts.current?.let { fail(it, "stale") } }

    private fun errorCode(error: Exception): String = when ((error as? ApiException)?.statusCode) {
        CommonStatusCodes.CANCELED -> "cancelled"
        CommonStatusCodes.NETWORK_ERROR, CommonStatusCodes.TIMEOUT -> "temporary"
        else -> "authorization"
    }

    companion object {
        const val CHANNEL = "planact/cloud-google-authorization"
        const val APP_DATA_SCOPE = "https://www.googleapis.com/auth/drive.appdata"
    }
}
