package com.iarash.planact

import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.io.OutputStream
import java.net.URL
import java.net.URLEncoder
import java.security.MessageDigest
import java.util.UUID
import javax.net.ssl.HttpsURLConnection

internal class GoogleDriveFailure(val code: String, val retryAfterSeconds: Long? = null) :
    Exception(code)

/** Injectable only in native code; neither tokens nor arbitrary URLs cross Flutter. */
internal fun interface GoogleDriveHttp {
    fun execute(request: GoogleDriveRequest, consume: (InputStream) -> Unit)
}

internal class GoogleDriveRequest(
    val method: String,
    val path: String,
    val contentType: String? = null,
    val length: Long? = null,
    val write: ((OutputStream) -> Unit)? = null,
)

internal class GoogleDriveHttps(private val accessToken: () -> String,
    private val invalidToken: (String) -> Unit = {}) : GoogleDriveHttp {
    override fun execute(request: GoogleDriveRequest, consume: (InputStream) -> Unit) {
        require(request.path.startsWith("/drive/v3/") || request.path.startsWith("/upload/drive/v3/"))
        require(!request.path.contains('#') && !request.path.contains('\\'))
        val token = accessToken()
        if (token.isBlank() || token.any { it <= ' ' || it.code > 126 }) {
            throw GoogleDriveFailure("authorization")
        }
        val connection = URL("https://www.googleapis.com${request.path}").openConnection() as HttpsURLConnection
        try {
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 30_000
            connection.readTimeout = 60_000
            connection.requestMethod = request.method
            connection.useCaches = false
            connection.setRequestProperty("Authorization", "Bearer $token")
            connection.setRequestProperty("Accept-Encoding", "identity")
            request.contentType?.let { connection.setRequestProperty("Content-Type", it) }
            request.write?.let { write ->
                connection.doOutput = true
                request.length?.let { connection.setFixedLengthStreamingMode(it) }
                    ?: connection.setChunkedStreamingMode(64 * 1024)
                connection.outputStream.use(write)
            }
            val status = connection.responseCode
            if (status !in 200..299) {
                // Provider error bodies and redirect locations can contain private data.
                val retry = connection.getHeaderField("Retry-After")?.toLongOrNull()?.takeIf { it >= 0 }
                clearInvalidToken(status, token, invalidToken)
                throw GoogleDriveFailure(when (status) {
                    401 -> "authorization"
                    403 -> "accessDenied"
                    404 -> "notFound"
                    408, 429 -> "temporary"
                    in 500..599 -> "temporary"
                    else -> "invalidData"
                }, retry)
            }
            if (connection.contentLengthLong > GoogleDriveTransport.MAX_BYTES) {
                throw GoogleDriveFailure("invalidData")
            }
            connection.inputStream.use(consume)
        } catch (error: GoogleDriveFailure) {
            throw error
        } catch (_: Exception) {
            throw GoogleDriveFailure("temporary")
        } finally {
            connection.disconnect()
        }
    }
    companion object {
        internal fun clearInvalidToken(status: Int, token: String, clear: (String) -> Unit) {
            if (status == 401) {
                try { clear(token) } catch (_: Exception) { throw GoogleDriveFailure("authorization") }
            }
        }
    }
}

/** Real appData HTTP implementation, deliberately not wired to an unverified account. */
internal class GoogleDriveTransport(private val http: GoogleDriveHttp) {
    fun aboutPermissionId(expectedEmail: String? = null): String {
        val fields = if (expectedEmail == null) "user(permissionId,me)" else "user(permissionId,me,emailAddress)"
        val user = json(GoogleDriveRequest("GET", "/drive/v3/about?fields=$fields"))
            .getJSONObject("user")
        if (!user.getBoolean("me") || (expectedEmail != null && user.getString("emailAddress") != expectedEmail)) {
            throw GoogleDriveFailure("authorization")
        }
        return user.getString("permissionId").also { remoteId(it) }
    }

    fun list(pageToken: String? = null): JSONObject {
        if (pageToken != null && (pageToken.isEmpty() || pageToken.length > 4096)) invalid()
        val query = "trashed = false and appProperties has { key='planact' and value='cloud-v1' } " +
            "and appProperties has { key='complete' and value='true' }"
        val path = "/drive/v3/files?spaces=appDataFolder&pageSize=100&orderBy=createdTime%20desc" +
            "&q=${escape(query)}&fields=${escape("nextPageToken,files($FIELDS)")}" +
            (pageToken?.let { "&pageToken=${escape(it)}" } ?: "")
        val result = json(GoogleDriveRequest("GET", path))
        val files = result.getJSONArray("files")
        if (files.length() > 100) invalid()
        for (index in 0 until files.length()) validate(files.getJSONObject(index), complete = true)
        return result
    }

    fun upload(operationId: String, backupId: String, collectionId: String,
        source: File, length: Long, sha256: String): JSONObject {
        localId(operationId); localId(backupId); localId(collectionId); digest(sha256)
        if (length !in 1..MAX_BYTES || !source.isFile || source.length() != length) invalid()
        source.inputStream().use { verify(it, length, sha256) }
        val query = "trashed = false and appProperties has { key='planact' and value='cloud-v1' } " +
            "and appProperties has { key='operation' and value='$operationId' }"
        val existing = json(GoogleDriveRequest("GET", "/drive/v3/files?spaces=appDataFolder&pageSize=2" +
            "&q=${escape(query)}&fields=${escape("nextPageToken,files($FIELDS)")}"))
        val matches = existing.getJSONArray("files")
        if (existing.has("nextPageToken") || matches.length() > 1) throw GoogleDriveFailure("stale")
        if (matches.length() == 1) {
            val item = matches.getJSONObject(0)
            validate(item)
            val props = item.getJSONObject("appProperties")
            if (props.getString("operation") != operationId ||
                props.getString("backup") != backupId || props.getString("collection") != collectionId ||
                props.getString("sha256") != sha256 || item.getString("size").toLong() != length) {
                throw GoogleDriveFailure("stale")
            }
            return item
        }
        val metadata = JSONObject().put("name", "$backupId.pacb")
            .put("parents", JSONArray().put("appDataFolder"))
            .put("appProperties", JSONObject().put("planact", "cloud-v1")
                .put("operation", operationId).put("backup", backupId).put("collection", collectionId)
                .put("sha256", sha256).put("complete", "false"))
        val boundary = "planact-${UUID.randomUUID()}"
        val prefix = ("--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n" +
            metadata.toString() + "\r\n--$boundary\r\nContent-Type: application/octet-stream\r\n\r\n").toByteArray()
        val suffix = "\r\n--$boundary--\r\n".toByteArray()
        val result = json(GoogleDriveRequest("POST",
            "/upload/drive/v3/files?uploadType=multipart&fields=${escape(FIELDS)}",
            "multipart/related; boundary=$boundary", prefix.size + length + suffix.size, { output ->
                output.write(prefix)
                source.inputStream().use { input -> copy(input, output, length, sha256) }
                output.write(suffix)
            }))
        validate(result)
        val returned = result.getJSONObject("appProperties")
        if (returned.getString("operation") != operationId || returned.getString("backup") != backupId ||
            returned.getString("collection") != collectionId || returned.getString("sha256") != sha256 ||
            result.getString("size").toLong() != length || returned.getString("complete") != "false") invalid()
        return result
    }

    fun download(objectId: String, destination: OutputStream): JSONObject {
        val item = metadata(objectId)
        val length = item.getString("size").toLong()
        http.execute(GoogleDriveRequest("GET", "/drive/v3/files/${remoteId(objectId)}?alt=media")) {
            copy(it, destination, length, item.getJSONObject("appProperties").getString("sha256"))
        }
        return item
    }

    /** Defense in depth: publication itself re-downloads, never trusts a caller boolean. */
    fun publish(objectId: String, length: Long, sha256: String): JSONObject {
        digest(sha256)
        val item = metadata(objectId)
        if (item.getString("size").toLong() != length ||
            item.getJSONObject("appProperties").getString("sha256") != sha256) invalid()
        http.execute(GoogleDriveRequest("GET", "/drive/v3/files/${remoteId(objectId)}?alt=media")) {
            verify(it, length, sha256)
        }
        val body = JSONObject().put("appProperties", JSONObject().put("complete", "true")).toString().toByteArray()
        return json(GoogleDriveRequest("PATCH", "/drive/v3/files/${remoteId(objectId)}?fields=${escape(FIELDS)}",
            "application/json", body.size.toLong(), { it.write(body) })).also {
                validate(it, complete = true)
                if (it.getString("id") != objectId || it.getString("size").toLong() != length) invalid()
                val before = item.getJSONObject("appProperties")
                val after = it.getJSONObject("appProperties")
                for (key in listOf("operation", "backup", "collection", "sha256")) {
                    if (before.getString(key) != after.getString(key)) invalid()
                }
            }
    }

    /** Caller must first authorize a same-collection retention candidate after new success. */
    fun delete(objectId: String, collectionId: String) {
        localId(collectionId)
        val item = metadata(objectId)
        if (item.getJSONObject("appProperties").getString("collection") != collectionId) invalid()
        http.execute(GoogleDriveRequest("DELETE", "/drive/v3/files/${remoteId(objectId)}")) { input ->
            if (input.read() != -1) invalid()
        }
    }

    private fun metadata(id: String) = json(GoogleDriveRequest("GET",
        "/drive/v3/files/${remoteId(id)}?fields=${escape(FIELDS)}")).also {
            validate(it)
            if (it.getString("id") != id) invalid()
        }

    private fun validate(item: JSONObject, complete: Boolean = false) {
        remoteId(item.getString("id"))
        val spaces = item.getJSONArray("spaces")
        if ((0 until spaces.length()).none { spaces.getString(it) == "appDataFolder" } ||
            item.optBoolean("trashed", true)) invalid()
        val size = item.getString("size").toLongOrNull() ?: invalid()
        if (size !in 1..MAX_BYTES) invalid()
        val props = item.getJSONObject("appProperties")
        if (props.getString("planact") != "cloud-v1" ||
            props.getString("complete") !in setOf("true", "false") ||
            (complete && props.getString("complete") != "true")) invalid()
        localId(props.getString("operation")); localId(props.getString("backup"))
        localId(props.getString("collection")); digest(props.getString("sha256"))
        if (item.getString("name") != props.getString("backup") + ".pacb") invalid()
    }

    private fun json(request: GoogleDriveRequest): JSONObject {
        val output = ByteArrayOutputStream()
        http.execute(request) { input ->
            val buffer = ByteArray(8192)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                if (output.size() + count > MAX_METADATA) invalid()
                output.write(buffer, 0, count)
            }
        }
        return try { JSONObject(output.toString("UTF-8")) } catch (_: Exception) { invalid() }
    }

    companion object {
        const val MAX_BYTES = 96L * 1024 * 1024
        private const val MAX_METADATA = 1024 * 1024
        private const val FIELDS = "id,name,size,spaces,trashed,appProperties,createdTime"
        private fun invalid(): Nothing = throw GoogleDriveFailure("invalidData")
        private fun escape(value: String) = URLEncoder.encode(value, "UTF-8")
        private fun remoteId(value: String): String {
            if (!value.matches(Regex("[A-Za-z0-9_-]{1,256}"))) invalid()
            return value
        }
        private fun localId(value: String) {
            if (!value.matches(Regex("[A-Za-z0-9_-]{22}")) ||
                java.util.Base64.getUrlDecoder().decode(value).let {
                    it.size != 16 || java.util.Base64.getUrlEncoder().withoutPadding().encodeToString(it) != value
                }) invalid()
        }
        private fun digest(value: String) {
            if (!value.matches(Regex("[a-f0-9]{64}"))) invalid()
        }
        private fun verify(input: InputStream, length: Long, sha256: String) =
            copy(input, object : OutputStream() { override fun write(value: Int) {}
                override fun write(bytes: ByteArray, offset: Int, length: Int) {} }, length, sha256)

        private fun copy(input: InputStream, output: OutputStream, length: Long, sha256: String) {
            if (length !in 1..MAX_BYTES) invalid()
            val hash = MessageDigest.getInstance("SHA-256")
            val buffer = ByteArray(64 * 1024)
            var total = 0L
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                total += count
                if (total > length) invalid()
                hash.update(buffer, 0, count)
                output.write(buffer, 0, count)
            }
            val actual = hash.digest().joinToString("") { "%02x".format(it) }
            if (total != length || actual != sha256) invalid()
        }
    }
}
