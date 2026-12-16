package com.iarash.planact

import com.nimbusds.jose.JWSAlgorithm
import com.nimbusds.jose.crypto.RSASSAVerifier
import com.nimbusds.jose.jwk.JWKSet
import com.nimbusds.jose.jwk.RSAKey
import com.nimbusds.jwt.SignedJWT
import java.net.URL
import java.security.SecureRandom
import java.util.Base64
import javax.net.ssl.HttpsURLConnection

/** Public Google keys are fetched afresh for each admission: no stale-key cache or tokeninfo. */
internal class GoogleDriveIdentity(private val keys: () -> String = ::fetchGoogleIdentityKeys) {
    class Verified(val subject: String, val email: String)

    fun verify(token: String, nonce: String, nowMillis: Long): Verified {
        try {
            require(token.length in 1..16384 && nonce.length >= 32 && nowMillis > 0)
            val jwt = SignedJWT.parse(token)
            require(jwt.header.algorithm == JWSAlgorithm.RS256)
            require(!jwt.header.keyID.isNullOrBlank())
            val candidates = JWKSet.parse(keys()).keys.filter {
                it.keyID == jwt.header.keyID && it is RSAKey &&
                    (it.algorithm == null || it.algorithm == JWSAlgorithm.RS256) &&
                    (it.keyUse == null || it.keyUse == com.nimbusds.jose.jwk.KeyUse.SIGNATURE)
            }
            require(candidates.size == 1)
            val key = candidates.single() as RSAKey
            require(!key.isPrivate && key.toRSAPublicKey().modulus.bitLength() >= 2048)
            require(jwt.verify(RSASSAVerifier(key)))
            val claims = jwt.jwtClaimsSet
            require(claims.issuer in setOf("https://accounts.google.com", "accounts.google.com"))
            require(claims.audience == listOf(WEB_CLIENT_ID))
            require(claims.getStringClaim("azp").let { it == null || it == WEB_CLIENT_ID })
            require(claims.expirationTime != null && claims.expirationTime.time > nowMillis)
            require(claims.issueTime != null && claims.issueTime.time <= nowMillis + 30000 &&
                claims.issueTime.time >= nowMillis - 300000)
            require(claims.notBeforeTime == null || claims.notBeforeTime.time <= nowMillis)
            require(claims.getStringClaim("nonce") == nonce)
            require(!claims.claims.containsKey("hd"))
            val subject = claims.subject
            require(subject != null && subject.matches(Regex("[A-Za-z0-9_-]{1,255}")))
            val email = claims.getStringClaim("email")
            require(claims.getBooleanClaim("email_verified") == true && email != null &&
                email.length in 3..320 && email.count { it == '@' } == 1 && email.all { it > ' ' && it.code <= 126 })
            return Verified(subject, email)
        } catch (_: Exception) { throw GoogleDriveFailure("authorization") }
    }

    companion object {
        const val WEB_CLIENT_ID = "9068873971-7det3sonjmdlegbaplcb8f56v1f9vr17.apps.googleusercontent.com"
        fun nonce(): String = Base64.getUrlEncoder().withoutPadding().encodeToString(
            ByteArray(32).also { SecureRandom().nextBytes(it) })
    }
}

private fun fetchGoogleIdentityKeys(): String {
    val connection = URL("https://www.googleapis.com/oauth2/v3/certs").openConnection() as HttpsURLConnection
    try {
        connection.instanceFollowRedirects = false
        connection.useCaches = false
        connection.connectTimeout = 15000
        connection.readTimeout = 15000
        connection.setRequestProperty("Cache-Control", "no-cache")
        require(connection.responseCode == 200)
        return connection.inputStream.use {
            val bytes = java.io.ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            while (true) {
                val count = it.read(buffer)
                if (count < 0) break
                require(bytes.size() + count <= 65536)
                bytes.write(buffer, 0, count)
            }
            bytes.toString("UTF-8")
        }
    } finally { connection.disconnect() }
}
