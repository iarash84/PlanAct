package com.iarash.planact

import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.io.File
import java.security.MessageDigest
import java.util.ArrayDeque

class GoogleDriveTransportTest {
    private val id = "AAAAAAAAAAAAAAAAAAAAAA"
    private val bytes = "synthetic encrypted envelope".toByteArray()
    private val sha = MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }
    private fun item(complete: Boolean = false) = JSONObject().put("id", "remote_1")
        .put("name", "$id.pacb").put("size", bytes.size.toString()).put("trashed", false)
        .put("spaces", JSONArray().put("appDataFolder"))
        .put("appProperties", JSONObject().put("planact", "cloud-v1").put("operation", id)
            .put("backup", id).put("collection", id).put("sha256", sha).put("complete", complete.toString()))

    private class Http(vararg replies: ByteArray) : GoogleDriveHttp {
        val replies = ArrayDeque(replies.toList())
        val requests = mutableListOf<GoogleDriveRequest>()
        val bodies = mutableListOf<ByteArray>()
        override fun execute(request: GoogleDriveRequest, consume: (java.io.InputStream) -> Unit) {
            requests.add(request)
            bodies.add(ByteArrayOutputStream().also { request.write?.invoke(it) }.toByteArray())
            consume(replies.removeFirst().inputStream())
        }
    }
    private fun encoded(value: JSONObject) = value.toString().toByteArray()
    private fun failure(code: String = "invalidData", block: () -> Unit) {
        try { block(); fail("Expected failure") } catch (error: GoogleDriveFailure) { assertEquals(code, error.code) }
    }

    @Test fun listUsesOnlyAppDataAndCompletedPlanActFilesWithPaging() {
        val http = Http(encoded(JSONObject().put("files", JSONArray().put(item(true))).put("nextPageToken", "next")))
        val page = GoogleDriveTransport(http).list("page+one")
        assertEquals("next", page.getString("nextPageToken"))
        val path = http.requests.single().path
        assertTrue(path.startsWith("/drive/v3/files?spaces=appDataFolder"))
        assertTrue(path.contains("pageToken=page%2Bone"))
        assertTrue(path.contains("complete"))
        assertFalse(path.contains("access_token"))
    }

    @Test fun rejectsIncompleteForeignOrOversizedListEntries() {
        for (invalid in listOf(item(), item(true).put("spaces", JSONArray().put("drive")),
            item(true).put("size", (GoogleDriveTransport.MAX_BYTES + 1).toString()),
            item(true).put("name", "private-name.pacb"))) {
            val http = Http(encoded(JSONObject().put("files", JSONArray().put(invalid))))
            failure { GoogleDriveTransport(http).list() }
        }
    }

    @Test fun uploadStreamsMultipartAndNeverPublishes() {
        val file = File.createTempFile("cloud-test", ".pacb")
        try {
            file.writeBytes(bytes)
            val http = Http(encoded(JSONObject().put("files", JSONArray())), encoded(item()))
            GoogleDriveTransport(http).upload(id, id, id, file, bytes.size.toLong(), sha)
            assertEquals(listOf("GET", "POST"), http.requests.map { it.method })
            assertTrue(http.requests.last().path.startsWith("/upload/drive/v3/files?uploadType=multipart"))
            val body = http.bodies.last().toString(Charsets.UTF_8)
            assertTrue(body.contains("\"parents\":[\"appDataFolder\"]"))
            assertTrue(body.contains("\"complete\":\"false\""))
            assertTrue(body.contains(bytes.toString(Charsets.UTF_8)))
            assertEquals(http.bodies.last().size.toLong(), http.requests.last().length)
        } finally { file.delete() }
    }

    @Test fun uploadReplaysObjectWithoutCreatingDuplicate() {
        val file = File.createTempFile("cloud-test", ".pacb")
        try {
            file.writeBytes(bytes)
            val http = Http(encoded(JSONObject().put("files", JSONArray().put(item()))))
            assertEquals("remote_1", GoogleDriveTransport(http).upload(id,id,id,file,bytes.size.toLong(),sha).getString("id"))
            assertEquals(1, http.requests.size)
        } finally { file.delete() }
    }

    @Test fun ambiguousReplayAndChangedStagedBytesNeverUpload() {
        val file = File.createTempFile("cloud-test", ".pacb")
        try {
            file.writeBytes(bytes)
            val http = Http(encoded(JSONObject().put("files", JSONArray().put(item()).put(item()))))
            failure("stale") { GoogleDriveTransport(http).upload(id,id,id,file,bytes.size.toLong(),sha) }
            file.writeBytes(ByteArray(bytes.size))
            val noNetwork = Http()
            failure { GoogleDriveTransport(noNetwork).upload(id,id,id,file,bytes.size.toLong(),sha) }
            assertTrue(noNetwork.requests.isEmpty())
        } finally { file.delete() }
    }

    @Test fun publishFullyRedownloadsBeforeCompletionPatch() {
        val http = Http(encoded(item()), bytes, encoded(item(true)))
        GoogleDriveTransport(http).publish("remote_1", bytes.size.toLong(), sha)
        assertEquals(listOf("GET", "GET", "PATCH"), http.requests.map { it.method })
        assertTrue(http.requests[1].path.endsWith("?alt=media"))
        assertEquals("{\"appProperties\":{\"complete\":\"true\"}}", http.bodies.last().toString(Charsets.UTF_8))
    }

    @Test fun corruptShortAndOverlongDownloadsCannotPublish() {
        for (invalid in listOf(bytes.copyOf(bytes.size - 1), bytes + byteArrayOf(1), ByteArray(bytes.size))) {
            val http = Http(encoded(item()), invalid)
            failure { GoogleDriveTransport(http).publish("remote_1", bytes.size.toLong(), sha) }
            assertEquals(listOf("GET", "GET"), http.requests.map { it.method })
        }
    }

    @Test fun downloadStreamsAndChecksBytes() {
        val http = Http(encoded(item(true)), bytes)
        val output = ByteArrayOutputStream()
        GoogleDriveTransport(http).download("remote_1", output)
        assertArrayEquals(bytes, output.toByteArray())
    }

    @Test fun deletionIsOneValidatedSameCollectionObject() {
        val http = Http(encoded(item(true)), byteArrayOf())
        GoogleDriveTransport(http).delete("remote_1", id)
        assertEquals("DELETE", http.requests.last().method)
        val denied = Http(encoded(item(true)))
        failure { GoogleDriveTransport(denied).delete("remote_1", "AQEBAQEBAQEBAQEBAQEBAQ") }
        assertEquals(1, denied.requests.size)
    }

    @Test fun rejectsPathInjectionBeforeNetwork() {
        val http = Http()
        failure { GoogleDriveTransport(http).download("../other?token=secret", ByteArrayOutputStream()) }
        assertTrue(http.requests.isEmpty())
    }

    @Test fun metadataHasHardSizeLimit() {
        val http = Http(ByteArray(1024 * 1024 + 1) { 32 })
        failure { GoogleDriveTransport(http).list() }
    }

    @Test fun metadataMustMatchRequestedObjectBeforeDownloadOrDelete() {
        val http = Http(encoded(item().put("id", "different")))
        failure { GoogleDriveTransport(http).download("remote_1", ByteArrayOutputStream()) }
        assertEquals(1, http.requests.size)
        val deletion = Http(encoded(item().put("id", "different")))
        failure { GoogleDriveTransport(deletion).delete("remote_1", id) }
        assertEquals(1, deletion.requests.size)
    }

    @Test fun uploadResponseAndReplayMustMatchOperation() {
        val file = File.createTempFile("cloud-test", ".pacb")
        try {
            file.writeBytes(bytes)
            val wrong = item().also {
                it.getJSONObject("appProperties").put("operation", "AQEBAQEBAQEBAQEBAQEBAQ")
            }
            val created = Http(encoded(JSONObject().put("files", JSONArray())), encoded(wrong))
            failure { GoogleDriveTransport(created).upload(id,id,id,file,bytes.size.toLong(),sha) }
            val replay = Http(encoded(JSONObject().put("files", JSONArray().put(wrong))))
            failure("stale") { GoogleDriveTransport(replay).upload(id,id,id,file,bytes.size.toLong(),sha) }
            assertEquals(1, replay.requests.size)
        } finally { file.delete() }
    }

    @Test fun publicationResponseCannotSubstituteAnotherObject() {
        val http = Http(encoded(item()), bytes, encoded(item(true).put("id", "different")))
        failure { GoogleDriveTransport(http).publish("remote_1", bytes.size.toLong(), sha) }
    }

    @Test fun driveIdentityIsReadOnlyAndNotPersonalEvidence() {
        val http = Http(encoded(JSONObject().put("user", JSONObject().put("me", true).put("permissionId", "opaque_user"))))
        assertEquals("opaque_user", GoogleDriveTransport(http).aboutPermissionId())
        assertEquals("/drive/v3/about?fields=user(permissionId,me)", http.requests.single().path)
    }
}
