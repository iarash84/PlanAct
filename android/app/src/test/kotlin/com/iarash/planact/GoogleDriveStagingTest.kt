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
