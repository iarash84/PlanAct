package com.iarash.planact

import android.app.KeyguardManager
import android.content.Context
import android.os.UserManager
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.File
import java.io.RandomAccessFile
import java.security.KeyStore
import java.util.UUID
import java.util.concurrent.TimeUnit
import java.util.concurrent.locks.ReentrantLock
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Native-only short-lived access credential. Google SDK, not a web secret, renews authorization. */
internal class GoogleDriveCredential(
    val accountRef: String,
    val permissionId: String,
    val accessToken: String,
    val expiresAtMillis: Long,
    val subject: String = "",
    val email: String = "",
    val databaseGeneration: Long = -1,
) {
    fun encode(): ByteArray {
        require(accountRef.matches(Regex("[0-9a-f-]{36}")) && UUID.fromString(accountRef).toString() == accountRef)
        require(permissionId.matches(Regex("[A-Za-z0-9_-]{1,256}")))
        require(accessToken.length in 1..8192 && accessToken.all { it > ' ' && it.code <= 126 })
        require(expiresAtMillis > 0)
        return ByteArrayOutputStream().also { bytes ->
            DataOutputStream(bytes).use {
                it.writeInt(2); it.writeUTF(accountRef); it.writeUTF(permissionId)
                it.writeUTF(accessToken); it.writeLong(expiresAtMillis)
                it.writeUTF(subject); it.writeUTF(email); it.writeLong(databaseGeneration)
            }
        }.toByteArray()
    }

    companion object {
        fun decode(bytes: ByteArray): GoogleDriveCredential {
            require(bytes.size <= 16 * 1024)
            return DataInputStream(ByteArrayInputStream(bytes)).use {
                require(it.readInt() == 2)
                val result = GoogleDriveCredential(it.readUTF(), it.readUTF(), it.readUTF(), it.readLong(),
                    it.readUTF(), it.readUTF(), it.readLong())
                require(it.read() == -1)
                result.encode().fill(0)
                result
            }
        }
    }
}

/** Separate from root recovery keys, excluded from portable and OS backup. No Flutter read API. */
internal class GoogleDriveCredentialVault(private val context: Context) {
    private val directory get() = File(context.noBackupFilesDir, "cloud-google-credentials")
    private val alias = "planact.cloud.google.credentials.wrap.v1"
    private val aad get() = (context.packageName + ":" + alias).toByteArray(Charsets.UTF_8)
    private val record get() = AtomicFile(File(directory, "credential.v1"))
    private fun retained() = listOf("credential.v1", "credential.v1.bak", "credential.v1.new")
        .any { File(directory, it).exists() }

    private fun available() {
        if (context.isDeviceProtectedStorage ||
            !context.getSystemService(UserManager::class.java).isUserUnlocked ||
            !context.getSystemService(KeyguardManager::class.java).isDeviceSecure) {
            throw GoogleDriveFailure("deviceLocked")
        }
    }

    private fun key(create: Boolean): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(alias, null) as? SecretKey)?.let { return it }
        if (!create || retained()) throw GoogleDriveFailure("credentialMissing")
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setKeySize(256).setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true).setUserAuthenticationRequired(false).build())
        }.generateKey()
    }

    /** Only a future trusted personal-account admission may call this; never raw channel input. */
    fun save(credential: GoogleDriveCredential, requireExisting: Boolean = false,
        reconnectFromGeneration: Long? = null) = locked {
        if (requireExisting && !retained()) throw GoogleDriveFailure("stale")
        val plain = credential.encode()
        try {
            if (retained()) {
                val previous = read()
                if (previous.accountRef != credential.accountRef || previous.permissionId != credential.permissionId ||
                    previous.subject != credential.subject || previous.email != credential.email ||
                    !generationUpdateAllowed(previous.databaseGeneration, credential.databaseGeneration, reconnectFromGeneration)) {
                    throw GoogleDriveFailure("stale")
                }
            }
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, key(create = true)); cipher.updateAAD(aad)
            val encrypted = cipher.doFinal(plain)
            val stream = record.startWrite()
            try {
                DataOutputStream(stream).apply {
                    writeInt(1); write(cipher.iv); writeInt(encrypted.size); write(encrypted); flush()
                }
                record.finishWrite(stream)
            } catch (error: Exception) {
                record.failWrite(stream)
                throw error
            }
        } finally { plain.fill(0) }
    }

    /** Discovery is native-only; returning it to Flutter still requires fresh explicit sign-in. */
    fun retainedIdentity(): GoogleDriveCredential? = locked {
        if (!retained()) null else read().also { validateIdentity(it) }
    }

    /** Expired access tokens do not erase the verified account used for official renewal. */
    fun identity(accountRef: String): GoogleDriveCredential = locked {
        read().also { validateIdentity(it); if (it.accountRef != accountRef) throw GoogleDriveFailure("stale") }
    }

    /** Serialize remote use with disconnect and renewal across processes, not the personal DB. */
    fun <T> withCredential(accountRef: String, action: (GoogleDriveCredential) -> T): T = locked {
        val credential = read()
        if (credential.accountRef != accountRef) throw GoogleDriveFailure("stale")
        action(credential)
    }

    fun load(accountRef: String, nowMillis: Long): GoogleDriveCredential = locked {
        val credential = read()
        if (credential.accountRef != accountRef) throw GoogleDriveFailure("stale")
        if (nowMillis < 0 || credential.expiresAtMillis <= nowMillis) throw GoogleDriveFailure("authorization")
        credential
    }

    private fun read(): GoogleDriveCredential {
        if (!retained()) throw GoogleDriveFailure("credentialMissing")
        val bytes = record.openRead().use { input ->
            DataInputStream(input).use {
                if (it.readInt() != 1) throw GoogleDriveFailure("credentialMissing")
                val nonce = ByteArray(12).also(it::readFully)
                val length = it.readInt()
                if (length !in 17..(16 * 1024 + 16)) throw GoogleDriveFailure("credentialMissing")
                val encrypted = ByteArray(length).also(it::readFully)
                if (it.read() != -1) throw GoogleDriveFailure("credentialMissing")
                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(Cipher.DECRYPT_MODE, key(create = false), GCMParameterSpec(128, nonce))
                cipher.updateAAD(aad)
                cipher.doFinal(encrypted)
            }
        }
        return try { GoogleDriveCredential.decode(bytes) } finally { bytes.fill(0) }
    }

    fun disconnect(accountRef: String) = locked {
        if (retained()) {
            if (read().accountRef != accountRef) throw GoogleDriveFailure("stale")
            record.delete()
            if (retained()) throw GoogleDriveFailure("storageUnavailable")
        }
        // Recovery root and remote backups are unrelated and never deleted here.
    }

    private fun <T> locked(action: () -> T): T {
        if (!monitor.tryLock(30, TimeUnit.SECONDS)) throw GoogleDriveFailure("storageBusy")
        try {
            available()
            if (!directory.isDirectory && !directory.mkdirs()) throw GoogleDriveFailure("storageUnavailable")
            val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(30)
            return RandomAccessFile(File(directory, "credentials.lock"), "rw").use { file ->
                while (true) {
                    val lock = try { file.channel.tryLock() }
                        catch (_: java.nio.channels.OverlappingFileLockException) { null }
                    if (lock != null) return@use lock.use { available(); action() }
                    if (System.nanoTime() >= deadline) throw GoogleDriveFailure("storageBusy")
                    Thread.sleep(25)
                }
                @Suppress("UNREACHABLE_CODE")
                error("storageBusy")
            }
        } catch (error: GoogleDriveFailure) {
            throw error
        } catch (_: Exception) {
            throw GoogleDriveFailure("credentialMissing")
        } finally { monitor.unlock() }
    }

    companion object {
        private val monitor = ReentrantLock()
        private fun validateIdentity(value: GoogleDriveCredential) {
            if (value.subject.isEmpty() || value.email.isEmpty() || value.databaseGeneration < 0) {
                throw GoogleDriveFailure("stale")
            }
        }
        internal fun generationUpdateAllowed(previous: Long, next: Long, reconnectFrom: Long?): Boolean =
            previous >= 0 && next >= 0 && if (reconnectFrom == null) previous == next else previous == reconnectFrom
    }
}
