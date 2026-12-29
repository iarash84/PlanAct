package com.iarash.planact

import android.accounts.Account
import android.content.Context
import android.os.UserManager
import com.google.android.gms.auth.GoogleAuthUtil
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.Scope
import com.google.android.gms.tasks.Tasks
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Background transfer bridge for the WorkManager run only. Silent
 * authorization for the already-verified account; any required consent
 * resolution fails closed to an actionable user journey. The credential vault
 * is read, never rewritten, and sending admission is re-checked around every
 * HTTP request. No tokens or private paths cross the channel.
 */
internal class GoogleDriveWorkerBridge(private val app: Context) {
    private val vault = GoogleDriveCredentialVault(app)
    private val staging = GoogleDriveStaging(File(app.noBackupFilesDir, "cloud-google-staging"))
    private val worker = Executors.newSingleThreadExecutor()
    private val client by lazy { Identity.getAuthorizationClient(app) }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method !in OPERATIONS) { result.notImplemented(); return }
        try { GoogleDriveProviderBridge.validate(call) } catch (_: Exception) {
            result.error("invalidData", "Invalid worker arguments", null); return
        }
        worker.execute {
            try { result.success(execute(call)) }
            catch (error: Exception) { result.error(code(error), "Worker transfer unavailable", null) }
        }
    }

    private fun unlocked() = !app.isDeviceProtectedStorage &&
        app.getSystemService(UserManager::class.java).isUserUnlocked

    private fun execute(call: MethodCall): Any? {
        if (!unlocked()) throw GoogleDriveFailure("deviceLocked")
        val credential = vault.identity(string(call, "accountRef"))
        val token = authorize(credential.email)
        val https = GoogleDriveHttps(
            accessToken = { token },
            invalidToken = { invalid -> GoogleAuthUtil.clearToken(app, invalid) },
        )
        val sending = call.method in setOf("upload", "publish", "delete")
        val transport = GoogleDriveTransport(GoogleDriveHttp { request, consume ->
            if (sending) CloudSendingAdmission.admit(app, call)
            https.execute(request, consume)
            if (sending) CloudSendingAdmission.admit(app, call)
        })
        val permission = transport.aboutPermissionId(credential.email)
        if (permission != credential.permissionId) throw GoogleDriveFailure("authorization")
        return operation(call, transport)
    }

    /** Background renewal never prompts or switches account; it fails closed. */
    private fun authorize(email: String): String {
        val request = AuthorizationRequest.builder()
            .setAccount(Account(email, "com.google"))
            .setRequestedScopes(listOf(Scope(GoogleDriveAuthorizationBridge.APP_DATA_SCOPE)))
            .setOptOutIncludingGrantedScopes(false).build()
        val authorization = try {
            Tasks.await(client.authorize(request), 60, TimeUnit.SECONDS)
        } catch (_: Exception) { throw GoogleDriveFailure("temporary") }
        if (authorization.hasResolution() || authorization.accessToken.isNullOrBlank() ||
            authorization.grantedScopes.toSet() != setOf(GoogleDriveAuthorizationBridge.APP_DATA_SCOPE)) {
            throw GoogleDriveFailure("authorization")
        }
        return authorization.accessToken!!
    }

    private fun operation(call: MethodCall, transport: GoogleDriveTransport): Any? = when (call.method) {
        "upload" -> remote(staging.upload(transport, string(call, "stagedRef"), string(call, "operationId"),
            string(call, "backupId"), string(call, "collectionId"), number(call, "length"), string(call, "sha256")))
        "download" -> mapOf("stagedRef" to staging.download(transport, string(call, "objectId")))
        "publish" -> remote(transport.publish(string(call, "objectId"), number(call, "length"), string(call, "sha256")))
        "delete" -> { transport.delete(string(call, "objectId"), string(call, "collectionId")); null }
        "stageCreate" -> mapOf("stagedRef" to staging.create())
        "stageAppend" -> { staging.append(string(call, "stagedRef"), number(call, "offset"),
            call.argument<ByteArray>("bytes") ?: throw GoogleDriveFailure("invalidData")); null }
        "stageRead" -> staging.read(string(call, "stagedRef"), number(call, "offset"))
        "stageDelete" -> { staging.delete(string(call, "stagedRef")); null }
        else -> throw GoogleDriveFailure("invalidData")
    }

    private fun remote(item: org.json.JSONObject): Map<String, Any> = mapOf(
        "objectId" to item.getString("id"),
        "backupId" to item.getJSONObject("appProperties").getString("backup"),
        "collectionId" to item.getJSONObject("appProperties").getString("collection"),
        "bytes" to item.getString("size").toLong(),
    )

    private fun code(error: Exception): String =
        (error as? GoogleDriveFailure)?.code ?: "invalidData"

    companion object {
        const val CHANNEL = "planact/cloud-worker-drive"
        private val OPERATIONS = setOf(
            "upload", "download", "publish", "delete",
            "stageCreate", "stageAppend", "stageRead", "stageDelete",
        )
        private fun string(call: MethodCall, key: String) =
            call.argument<String>(key) ?: throw GoogleDriveFailure("invalidData")
        private fun number(call: MethodCall, key: String): Long = when (val value = call.argument<Any>(key)) {
            is Long -> value
            is Int -> value.toLong()
            else -> throw GoogleDriveFailure("invalidData")
        }
    }
}
