package com.iarash.planact

import java.io.File
import java.nio.file.Files
import java.nio.file.LinkOption
import java.util.UUID

/** Root must be the host's credential-encrypted noBackupFilesDir/cloud-google-staging. */
internal class GoogleDriveStaging(private val root: File) {
    private fun directory(): File {
        if ((!root.isDirectory && !root.mkdirs()) || Files.isSymbolicLink(root.toPath()) ||
            root.absoluteFile != root.canonicalFile) throw GoogleDriveFailure("invalidData")
        return root
    }

    fun create(): String {
        val file = File(directory(), UUID.randomUUID().toString() + ".pacb")
        if (!file.createNewFile()) throw GoogleDriveFailure("storageUnavailable")
        return file.name
    }

    fun append(reference: String, offset: Long, bytes: ByteArray) {
        if (bytes.isEmpty() || bytes.size > 65536 || offset < 0 || offset > GoogleDriveTransport.MAX_BYTES - bytes.size) {
            throw GoogleDriveFailure("invalidData")
        }
        java.io.RandomAccessFile(resolve(reference), "rw").use {
            if (it.length() != offset) throw GoogleDriveFailure("stale")
            it.seek(offset); it.write(bytes); it.fd.sync()
        }
    }

    fun read(reference: String, offset: Long): ByteArray {
        java.io.RandomAccessFile(resolve(reference), "r").use {
            if (it.length() > GoogleDriveTransport.MAX_BYTES || offset < 0 || offset > it.length()) {
                throw GoogleDriveFailure("invalidData")
            }
            it.seek(offset)
            return ByteArray(minOf(65536L, it.length() - offset).toInt()).also(it::readFully)
        }
    }

    fun delete(reference: String) {
        if (!resolve(reference).delete()) throw GoogleDriveFailure("storageUnavailable")
    }

    fun upload(transport: GoogleDriveTransport, stagedRef: String, operationId: String,
        backupId: String, collectionId: String, length: Long, sha256: String) =
        transport.upload(operationId, backupId, collectionId, resolve(stagedRef), length, sha256)

    /** The caller receives a private relative reference, never a large channel payload. */
    fun download(transport: GoogleDriveTransport, objectId: String): String {
        val target = File(directory(), UUID.randomUUID().toString() + ".pacb")
        if (!target.createNewFile()) throw GoogleDriveFailure("storageUnavailable")
        try {
            java.io.FileOutputStream(target).use { output ->
                transport.download(objectId, output)
                output.fd.sync()
            }
            return target.name
        } catch (error: Exception) {
            target.delete()
            throw error
        }
    }

    fun resolve(reference: String): File {
        if (!reference.matches(Regex("[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\\.pacb"))) {
            throw GoogleDriveFailure("invalidData")
        }
        val target = File(directory(), reference)
        if (target.canonicalFile.parentFile != root || Files.isSymbolicLink(target.toPath()) ||
            !Files.isRegularFile(target.toPath(), LinkOption.NOFOLLOW_LINKS)) {
            throw GoogleDriveFailure("invalidData")
        }
        return target
    }
}
