package com.iarash.planact

import android.app.KeyguardManager
import android.content.Context
import android.os.UserManager
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import android.util.Base64
import java.io.File
import java.io.RandomAccessFile
import java.nio.channels.OverlappingFileLockException
import java.security.KeyStore
import java.security.SecureRandom
import java.util.concurrent.TimeUnit
import java.util.concurrent.locks.ReentrantLock
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Credential-encrypted, non-portable cloud-only storage. Never log exceptions or keys. */
internal class CloudKeyVault(private val context: Context) {
    private val directory get() = File(context.noBackupFilesDir, "cloud-secrets")
    private val alias = "planact.cloud.root.wrap.v1"
    private fun hasRecord() = File(directory, "root.v1").exists() ||
        File(directory, "root.v1.bak").exists() || File(directory, "root.v1.new").exists()

    private fun available() {
        check(!context.isDeviceProtectedStorage) { "device_locked" }
        check(context.getSystemService(UserManager::class.java).isUserUnlocked) { "device_locked" }
        check(context.getSystemService(KeyguardManager::class.java).isDeviceSecure) { "device_locked" }
    }

    private fun validateId(id: String) {
        require(id.matches(Regex("[A-Za-z0-9_-]{22}"))) { "invalid_data" }
        val decoded = Base64.decode(id, Base64.URL_SAFE or Base64.NO_PADDING or Base64.NO_WRAP)
        require(decoded.size == 16 && encode(decoded) == id) { "invalid_data" }
    }

    private fun encode(bytes: ByteArray) = Base64.encodeToString(
        bytes, Base64.URL_SAFE or Base64.NO_PADDING or Base64.NO_WRAP
    )

    private fun <T> locked(action: () -> T): T {
        val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(30)
        check(monitor.tryLock(30, TimeUnit.SECONDS)) { "storage_busy" }
        try {
            available()
            check(directory.isDirectory || directory.mkdirs()) { "storage_unavailable" }
            return RandomAccessFile(File(directory, "vault.lock"), "rw").use { file ->
                while (true) {
                    val lease = try {
                        file.channel.tryLock()
                    } catch (_: OverlappingFileLockException) {
                        null
                    }
                    if (lease != null) {
                        return@use lease.use {
                            available()
                            action()
                        }
                    }
                    check(System.nanoTime() < deadline) { "storage_busy" }
                    Thread.sleep(25)
                }
                @Suppress("UNREACHABLE_CODE")
                error("storage_busy")
            }
        } finally {
            monitor.unlock()
        }
    }

    private fun wrappingKey(create: Boolean): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = store.getKey(alias, null)
        if (existing != null) return existing as SecretKey
        check(create && !hasRecord()) { "key_missing" }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(alias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setKeySize(256)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .setUserAuthenticationRequired(false)
                .build())
        }.generateKey()
    }

    fun create(id: String): ByteArray = locked {
        validateId(id)
        val target = AtomicFile(File(directory, "root.v1"))
        // Missing/corrupt wrapping keys never authorize replacing retained ciphertext.
        check(!hasRecord()) { "key_exists" }
        // A retained wrapping alias also proves this installation already started
        // key provisioning. Lost ciphertext is not permission to rotate the root.
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        check(!store.containsAlias(alias)) { "key_missing" }
        val key = wrappingKey(create = true)
        val root = ByteArray(32).also { SecureRandom().nextBytes(it) }
        try {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, key)
            cipher.updateAAD(id.toByteArray(Charsets.US_ASCII))
            val encrypted = cipher.doFinal(root)
            val output = CloudKeyRecord(id.toByteArray(Charsets.US_ASCII), cipher.iv, encrypted).encode()
            val stream = target.startWrite()
            try {
                stream.write(output)
                target.finishWrite(stream)
            } catch (error: Throwable) {
                target.failWrite(stream)
                throw error
            }
            available()
            root.copyOf()
        } finally {
            root.fill(0)
        }
    }

    fun load(id: String): ByteArray = locked {
        validateId(id)
        val record = readRecord()
        val storedId = record.id
        check(storedId.contentEquals(id.toByteArray(Charsets.US_ASCII))) { "key_missing" }
        val nonce = record.nonce
        val encrypted = record.ciphertext
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, wrappingKey(create = false), GCMParameterSpec(128, nonce))
        cipher.updateAAD(storedId)
        val root = cipher.doFinal(encrypted)
        try {
            check(root.size == 32) { "key_missing" }
            available()
            root.copyOf()
        } finally {
            root.fill(0)
        }
    }

    /** Non-secret key identity only; never unwraps or returns key material. */
    fun retainedKeyId(): String? = locked {
        if (!hasRecord()) null
        else String(readRecord().id, Charsets.US_ASCII)
    }

    private fun readRecord(): CloudKeyRecord {
        val target = AtomicFile(File(directory, "root.v1"))
        check(hasRecord()) { "key_missing" }
        val payload = target.openRead().use { input ->
            val bytes = ByteArray(CloudKeyRecord.SIZE + 1)
            var read = 0
            while (read < bytes.size) {
                val count = input.read(bytes, read, bytes.size - read)
                if (count < 0) break
                read += count
            }
            check(read == CloudKeyRecord.SIZE && input.read() == -1) { "key_missing" }
            bytes.copyOf(read)
        }
        return try { CloudKeyRecord.decode(payload) } finally { payload.fill(0) }
    }

    companion object {
        private val monitor = ReentrantLock()
    }
}
