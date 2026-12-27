package com.iarash.planact

import android.accounts.Account
import android.app.Activity
import android.app.KeyguardManager
import android.content.Intent
import com.google.android.gms.auth.GoogleAuthUtil
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.os.UserManager
import android.util.Log
import androidx.credentials.CredentialManager
import androidx.credentials.CredentialManagerCallback
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetCredentialResponse
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import androidx.credentials.exceptions.GetCredentialInterruptedException
import androidx.lifecycle.Lifecycle
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.AuthorizationResult
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.Scope
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/** Foreground provider. The isolated authorization-only channel remains independently gated. */
internal class GoogleDriveProviderBridge(private val activity: MainActivity) {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val vault = GoogleDriveCredentialVault(activity.applicationContext)
    private val broker = NativeDatabaseAdmission.broker(activity.applicationContext)
    private val staging = GoogleDriveStaging(File(activity.noBackupFilesDir, "cloud-google-staging"))
    private val attempts = GoogleAuthorizationAttempt()
    private val client by lazy { Identity.getAuthorizationClient(activity) }
    private var pending: MethodChannel.Result? = null
    private var cancellation: CancellationSignal? = null
    private var nonce: String? = null
    private var verified: GoogleDriveIdentity.Verified? = null
    private var previous: GoogleDriveCredential? = null
    private var call: MethodCall? = null
    private var generation: Long? = null
    private var externalUi = false
    @Volatile private var destroyed = false
    @Volatile private var executing = false
    @Volatile private var activeId: Int? = null

    private fun unlocked() = !activity.isDeviceProtectedStorage &&
        activity.getSystemService(UserManager::class.java).isUserUnlocked &&
        activity.getSystemService(KeyguardManager::class.java).let { it.isDeviceSecure && !it.isKeyguardLocked }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method !in OPERATIONS) { result.notImplemented(); return }
        if (pending != null) { result.error("stale", "Provider operation pending", null); return }
        if (destroyed || !unlocked() || !activity.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)) {
            result.error("deviceLocked", "Foreground unlocked device required", null); return
        }
        try { validate(call) } catch (_: Exception) {
            result.error("invalidData", "Invalid provider arguments", null); return
        }
        val id = attempts.begin()
        activeId = id
        pending = result
        this.call = call
        worker.execute {
            try {
                val gen = broker.acquire().use { it.generation }
                val old = if (call.method == "connect" && call.argument<String>("accountRef") == null) vault.retainedIdentity()
                    else vault.identity(string(call, "accountRef"))
                if (old != null && old.databaseGeneration != gen && call.method !in setOf("disconnect", "connect")) {
                    throw GoogleDriveFailure("stale")
                }
                main.post {
                    if (!attempts.owns(id)) return@post
                    generation = gen; previous = old
                    if (call.method == "connect") signIn(id)
                    else if (call.method == "disconnect" || call.method.startsWith("stage")) execute(id, null)
                    else authorize(id, old!!.email)
                }
            } catch (error: Exception) { main.post { fail(id, code(error)) } }
        }
    }

    private fun signIn(id: Int) {
        val challenge = GoogleDriveIdentity.nonce()
        nonce = challenge
        val signal = CancellationSignal()
        cancellation = signal
        val request = GetCredentialRequest.Builder().addCredentialOption(
            GetSignInWithGoogleOption.Builder(GoogleDriveIdentity.WEB_CLIENT_ID).setNonce(challenge).build()
        ).build()
        externalUi = true
        try {
            CredentialManager.create(activity).getCredentialAsync(activity, request, signal,
                java.util.concurrent.Executor { main.post(it) }, object : CredentialManagerCallback<GetCredentialResponse, GetCredentialException> {
                    override fun onResult(result: GetCredentialResponse) {
                        if (!attempts.owns(id)) return
                        externalUi = false
                        // Consume before any parsing/network work; no callback can reuse the challenge.
                        val expected = nonce ?: return fail(id, "stale")
                        nonce = null
                        val token = try {
                            val credential = result.credential
                            require(credential.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL)
                            GoogleIdTokenCredential.createFrom(credential.data).idToken
                        } catch (_: Exception) { return fail(id, "authorization") }
                        worker.execute {
                            try {
                                val identity = GoogleDriveIdentity().verify(token, expected, System.currentTimeMillis())
                                main.post {
                                    if (!attempts.owns(id)) return@post
                                    if (!unlocked()) fail(id, "deviceLocked")
                                    else if (!sameIdentity(previous, identity.subject, identity.email)) {
                                        fail(id, "authorization")
                                    } else { verified = identity; authorize(id, identity.email) }
                                }
                            } catch (error: Exception) { main.post { fail(id, code(error)) } }
                        }
                    }
                    override fun onError(e: GetCredentialException) {
                        externalUi = false
                        Log.w(CREDENTIAL_LOG_TAG, credentialFailureDiagnostic(e))
                        fail(id, credentialFailureCode(e))
                    }
                })
        } catch (_: Exception) { externalUi = false; fail(id, "authorization") }
    }

    private fun authorize(id: Int, email: String) {
        if (!attempts.owns(id)) return
        if (!unlocked()) { fail(id, "deviceLocked"); return }
        val request = AuthorizationRequest.builder()
            .setAccount(Account(email, "com.google"))
            .setRequestedScopes(listOf(Scope(GoogleDriveAuthorizationBridge.APP_DATA_SCOPE)))
            .setOptOutIncludingGrantedScopes(false).build()
        client.authorize(request).addOnSuccessListener { authorization ->
            if (!attempts.owns(id)) return@addOnSuccessListener
            if (authorization.hasResolution()) {
                // Renewal never prompts or switches account. Reconnect is an explicit user journey.
                if (call?.method != "connect") { fail(id, "authorization"); return@addOnSuccessListener }
                val intent = authorization.pendingIntent
                if (intent == null) { fail(id, "authorization"); return@addOnSuccessListener }
                externalUi = true
                try { activity.startIntentSenderForResult(intent.intentSender, id, null, 0, 0, 0) }
                catch (_: Exception) { externalUi = false; fail(id, "authorization") }
            } else accept(id, authorization)
        }.addOnFailureListener { fail(id, "authorization") }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!attempts.owns(requestCode) || !externalUi) return
        externalUi = false
        if (resultCode != Activity.RESULT_OK) { fail(requestCode, "cancelled"); return }
        try { accept(requestCode, client.getAuthorizationResultFromIntent(data)) }
        catch (_: Exception) { fail(requestCode, "authorization") }
    }

    private fun accept(id: Int, authorization: AuthorizationResult) {
        if (!attempts.owns(id)) return
        if (!unlocked() || authorization.hasResolution() || authorization.accessToken.isNullOrBlank() ||
            !grantedScopesMatch(authorization.grantedScopes)) {
            fail(id, "authorization"); return
        }
        execute(id, authorization.accessToken)
    }

    private fun execute(id: Int, token: String?) {
        val command = call ?: return fail(id, "stale")
        val expectedGeneration = generation ?: return fail(id, "stale")
        val old = previous
        val identity = verified
        executing = true
        worker.execute {
            try {
                val value = broker.acquire().use { lease ->
                    if (lease.generation != expectedGeneration || destroyed || activeId != id || !unlocked()) throw GoogleDriveFailure("stale")
                    if (command.method == "disconnect") {
                        vault.disconnect(old!!.accountRef)
                        null
                    } else if (command.method.startsWith("stage")) {
                        vault.withCredential(old!!.accountRef) { stage(command) }
                    } else {
                        val sending = command.method in setOf("upload", "publish", "delete")
                        val https = GoogleDriveHttps(accessToken = { token ?: throw GoogleDriveFailure("authorization") },
                            invalidToken = { invalid -> GoogleAuthUtil.clearToken(activity.applicationContext, invalid) })
                        val transport = GoogleDriveTransport(GoogleDriveHttp { request, consume ->
                            if (sending) admitSending(command)
                            https.execute(request, consume)
                            if (sending) admitSending(command)
                        })
                        val permission = transport.aboutPermissionId(old?.email ?: identity!!.email)
                        if (destroyed || activeId != id || !unlocked()) throw GoogleDriveFailure("stale")
                        if (old != null && permission != old.permissionId) throw GoogleDriveFailure("authorization")
                        val credential = GoogleDriveCredential(old?.accountRef ?: UUID.randomUUID().toString(), permission,
                            token!!, System.currentTimeMillis() + 300000, old?.subject ?: identity!!.subject,
                            old?.email ?: identity!!.email, expectedGeneration)
                        vault.save(credential, requireExisting = old != null,
                            reconnectFromGeneration = if (command.method == "connect") old?.databaseGeneration else null)
                        if (command.method == "connect") mapOf("accountRef" to credential.accountRef)
                        else vault.withCredential(credential.accountRef) { current ->
                            if (current.subject != credential.subject || current.databaseGeneration != lease.generation) {
                                throw GoogleDriveFailure("stale")
                            }
                            operation(command, transport)
                        }
                    }
                }
                main.post { finish(id, value) }
            } catch (error: Exception) { main.post { fail(id, code(error)) } }
        }
    }

    /** Read-only admission: never create/migrate the operational store or hold its writer over HTTP. */
    private fun admitSending(command: MethodCall) = CloudSendingAdmission.admit(activity.applicationContext, command)

    private fun stage(call: MethodCall): Any? = when (call.method) {
        "stageCreate" -> mapOf("stagedRef" to staging.create())
        "stageAppend" -> { staging.append(string(call, "stagedRef"), number(call, "offset"),
            call.argument<ByteArray>("bytes") ?: throw GoogleDriveFailure("invalidData")); null }
        "stageRead" -> staging.read(string(call, "stagedRef"), number(call, "offset"))
        "stageDelete" -> { staging.delete(string(call, "stagedRef")); null }
        else -> throw GoogleDriveFailure("invalidData")
    }

    private fun operation(call: MethodCall, transport: GoogleDriveTransport): Any? = when (call.method) {
        "list" -> transport.list(call.argument<String>("pageRef")).let { page ->
            mapOf("objects" to (0 until page.getJSONArray("files").length()).map {
                remote(page.getJSONArray("files").getJSONObject(it))
            }, "nextPageRef" to page.optString("nextPageToken").takeIf { it.isNotEmpty() })
        }
        "upload" -> remote(staging.upload(transport, string(call, "stagedRef"), string(call, "operationId"),
            string(call, "backupId"), string(call, "collectionId"), number(call, "length"), string(call, "sha256")))
        "download" -> mapOf("stagedRef" to staging.download(transport, string(call, "objectId")))
        "publish" -> remote(transport.publish(string(call, "objectId"), number(call, "length"), string(call, "sha256")))
        "delete" -> { transport.delete(string(call, "objectId"), string(call, "collectionId")); null }
        else -> throw GoogleDriveFailure("invalidData")
    }

    private fun remote(item: JSONObject): Map<String, Any> = mapOf("objectId" to item.getString("id"),
        "backupId" to item.getJSONObject("appProperties").getString("backup"),
        "collectionId" to item.getJSONObject("appProperties").getString("collection"),
        "bytes" to item.getString("size").toLong())

    private fun finish(id: Int, value: Any?) {
        if (!attempts.finish(id)) return
        val result = clear()
        result?.success(value)
    }
    private fun fail(id: Int, code: String) {
        if (!attempts.finish(id)) return
        val result = clear()
        result?.error(code, "Google Drive operation unavailable", null)
    }
    private fun clear(): MethodChannel.Result? {
        val result = pending
        pending = null; nonce = null; verified = null; previous = null; call = null; generation = null
        activeId = null; executing = false
        externalUi = false; cancellation?.cancel(); cancellation = null
        return result
    }
    // Once durable/remote work starts, retain its result rather than reporting a committed command as cancelled.
    fun onPause() { if (!externalUi && !executing) attempts.current?.let { fail(it, "stale") } }
    fun onDestroy() {
        destroyed = true
        if (!executing) attempts.current?.let { fail(it, "stale") }
        worker.shutdown()
    }

    companion object {
        const val CHANNEL = "planact/cloud-google-drive"
        private const val CREDENTIAL_LOG_TAG = "PlanActGoogleCredential"
        private val OPERATIONS = setOf("connect", "disconnect", "list", "upload", "download", "publish", "delete",
            "stageCreate", "stageAppend", "stageRead", "stageDelete")
        internal fun validate(call: MethodCall) {
            val args = call.arguments as? Map<*, *> ?: throw GoogleDriveFailure("invalidData")
            val sending = call.method in setOf("upload", "publish", "delete")
            val required = (when (call.method) {
                "connect" -> setOf("personalAccountAttested")
                "disconnect" -> setOf("accountRef")
                "list" -> setOf("accountRef")
                "upload" -> setOf("accountRef", "stagedRef", "operationId", "backupId", "collectionId", "length", "sha256")
                "download" -> setOf("accountRef", "objectId")
                "publish" -> setOf("accountRef", "objectId", "length", "sha256")
                "delete" -> setOf("accountRef", "objectId", "collectionId")
                "stageCreate" -> setOf("accountRef")
                "stageAppend" -> setOf("accountRef", "stagedRef", "offset", "bytes")
                "stageRead" -> setOf("accountRef", "stagedRef", "offset")
                "stageDelete" -> setOf("accountRef", "stagedRef")
                else -> throw GoogleDriveFailure("invalidData")
            }) + if (sending) setOf("owner", "configGeneration", "backupId") else emptySet()
            require(args.keys.containsAll(required) && args.keys.all { it in required ||
                (call.method == "list" && it == "pageRef") || (call.method == "connect" && it == "accountRef") })
            if (call.method == "connect" && args.containsKey("accountRef")) {
                require(UUID.fromString(string(call, "accountRef")).toString() == string(call, "accountRef"))
            }
            if (call.method == "connect") require(args["personalAccountAttested"] == true)
            else require(UUID.fromString(string(call, "accountRef")).toString() == string(call, "accountRef"))
            if (sending) {
                require(number(call, "configGeneration") >= 0)
                require(string(call, "owner").matches(Regex("[A-Za-z0-9_-]{1,128}")))
            }
            for (key in required - setOf("personalAccountAttested", "length", "offset", "bytes", "configGeneration")) require(string(call, key).isNotBlank())
            if ("length" in required) require(number(call, "length") in 1..GoogleDriveTransport.MAX_BYTES)
            if ("offset" in required) require(number(call, "offset") in 0..GoogleDriveTransport.MAX_BYTES)
            if ("bytes" in required) require(call.argument<ByteArray>("bytes")?.size in 1..65536)
        }
        internal fun sameIdentity(previous: GoogleDriveCredential?, subject: String, email: String): Boolean =
            previous == null || (previous.subject == subject && previous.email == email)

        internal fun grantedScopesMatch(scopes: Collection<String>): Boolean =
            scopes.toSet() == setOf(GoogleDriveAuthorizationBridge.APP_DATA_SCOPE)

        internal fun credentialFailureCode(error: GetCredentialException): String = when (error) {
            is GetCredentialCancellationException -> "cancelled"
            is GetCredentialInterruptedException -> "temporary"
            else -> "authorization"
        }

        internal fun credentialFailureDiagnostic(error: GetCredentialException): String =
            "Credential Manager failure class=${error.javaClass.name} type=${error.type}"

        internal fun sendingAdmissionMatches(expectedGeneration: Long, expectedOwner: String, expectedAccount: String,
            generation: Long, enabled: Int, provider: String?, account: String?, operationGeneration: Long,
            owner: String?, leaseUntil: Long, startedAt: Long, stage: String?, expectedStage: String, now: Long): Boolean =
            expectedGeneration >= 0 && generation == expectedGeneration && operationGeneration == generation &&
                enabled == 1 && provider == "googleDrive" && account == expectedAccount && owner == expectedOwner &&
                now >= startedAt && startedAt >= 0 && now < leaseUntil && now - startedAt < 86_400_000 && stage == expectedStage

        private fun string(call: MethodCall, key: String) = call.argument<String>(key) ?: throw GoogleDriveFailure("invalidData")
        private fun number(call: MethodCall, key: String): Long = when (val value = call.argument<Any>(key)) {
            is Long -> value
            is Int -> value.toLong()
            else -> throw GoogleDriveFailure("invalidData")
        }
        private fun code(error: Exception) = (error as? GoogleDriveFailure)?.code ?: "invalidData"
    }
}
