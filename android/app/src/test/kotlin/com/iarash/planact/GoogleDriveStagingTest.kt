package com.iarash.planact

import org.junit.Assert.*
import org.junit.Test
import java.nio.file.Files

class GoogleDriveStagingTest {
    @Test fun acceptsOnlyExistingPrivateRelativeFilesAndRejectsTraversal() {
        val root = Files.createTempDirectory("google-staging").toFile().canonicalFile
        try {
            val reference = "00000000-0000-4000-8000-000000000001.pacb"
            val file = java.io.File(root, reference).apply { writeText("synthetic ciphertext") }
            val staging = GoogleDriveStaging(root)
            assertEquals(file, staging.resolve(reference))
            for (invalid in listOf("../$reference", file.absolutePath, "missing.pacb", "00000000-0000-4000-8000-000000000002.pacb")) {
                try { staging.resolve(invalid); fail("Invalid staging reference") }
                catch (error: GoogleDriveFailure) { assertEquals("invalidData", error.code) }
            }
        } finally { root.deleteRecursively() }
    }

    @Test fun boundedChunksRequireExactOffsetAndRemainReadableAfterReopen() {
        val root = Files.createTempDirectory("google-staging").toFile().canonicalFile
        try {
            val staging = GoogleDriveStaging(root)
            val reference = staging.create()
            staging.append(reference, 0, byteArrayOf(1, 2, 3))
            for ((offset, bytes) in listOf(0L to byteArrayOf(4), 3L to ByteArray(65537),
                -1L to byteArrayOf(4), 3L to ByteArray(0))) {
                try { staging.append(reference, offset, bytes); fail("Invalid chunk accepted") }
                catch (_: GoogleDriveFailure) {}
            }
            val reopened = GoogleDriveStaging(root)
            assertArrayEquals(byteArrayOf(1, 2, 3), reopened.read(reference, 0))
            assertArrayEquals(byteArrayOf(3), reopened.read(reference, 2))
            assertEquals(0, reopened.read(reference, 3).size)
            reopened.delete(reference)
            assertEquals(0, root.listFiles()!!.size)
        } finally { root.deleteRecursively() }
    }

    @Test fun failedDownloadCleansItsIncompleteFile() {
        val root = Files.createTempDirectory("google-staging").toFile().canonicalFile
        try {
            val transport = GoogleDriveTransport(GoogleDriveHttp { _, _ -> throw GoogleDriveFailure("temporary") })
            try { GoogleDriveStaging(root).download(transport, "remote_1"); fail("Expected failure") }
            catch (error: GoogleDriveFailure) { assertEquals("temporary", error.code) }
            assertEquals(0, root.listFiles()!!.size)
        } finally { root.deleteRecursively() }
    }
}
