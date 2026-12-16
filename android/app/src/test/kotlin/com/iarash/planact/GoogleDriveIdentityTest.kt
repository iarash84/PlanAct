package com.iarash.planact

import com.nimbusds.jose.JOSEObjectType
import com.nimbusds.jose.JWSAlgorithm
import com.nimbusds.jose.JWSHeader
import com.nimbusds.jose.crypto.RSASSASigner
import com.nimbusds.jose.jwk.JWKSet
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator
import com.nimbusds.jwt.JWTClaimsSet
import com.nimbusds.jwt.SignedJWT
import org.junit.Assert.*
import org.junit.Test
import java.util.Date

class GoogleDriveIdentityTest {
    private val key = RSAKeyGenerator(2048).keyID("rotated-key").generate()
    private val now = 1800000000000L
    private val nonce = GoogleDriveIdentity.nonce()
    private fun token(change: JWTClaimsSet.Builder.() -> Unit = {}): String {
        val claims = JWTClaimsSet.Builder().issuer("https://accounts.google.com")
            .audience(GoogleDriveIdentity.WEB_CLIENT_ID).subject("stable_subject")
            .issueTime(Date(now)).expirationTime(Date(now + 60000))
            .claim("nonce", nonce).claim("email", "person@example.com")
            .claim("email_verified", true).apply(change).build()
        return SignedJWT(JWSHeader.Builder(JWSAlgorithm.RS256).type(JOSEObjectType.JWT)
            .keyID(key.keyID).build(), claims).apply { sign(RSASSASigner(key)) }.serialize()
    }
    private fun verifier() = GoogleDriveIdentity { JWKSet(key.toPublicJWK()).toString() }

    @Test fun signedUnmanagedIdentityIsAcceptedWithoutEmailSuffixPolicy() {
        val verified = verifier().verify(token(), nonce, now)
        assertEquals("stable_subject", verified.subject)
        assertEquals("person@example.com", verified.email)
        assertNotEquals(nonce, GoogleDriveIdentity.nonce())
    }

    @Test fun rejectsEveryUntrustedIdentityBoundary() {
        val invalid = listOf(
            token { issuer("https://attacker.invalid") },
            token { audience("other-client") },
            token { audience(listOf(GoogleDriveIdentity.WEB_CLIENT_ID, "other-client")) },
            token { expirationTime(Date(now)) },
            token { issueTime(Date(now - 300001)) },
            token { issueTime(Date(now + 31000)) },
            token { notBeforeTime(Date(now + 1000)) },
            token { claim("nonce", "replayed") },
            token { claim("hd", "company.example") },
            token { claim("hd", "") },
            token { subject("") },
            token { claim("email_verified", false) },
            token { claim("azp", "another-client") },
            "not-a-jwt"
        )
        for ((index, value) in invalid.withIndex()) {
            try { verifier().verify(value, nonce, now); fail("Invalid identity accepted at case $index") }
            catch (error: GoogleDriveFailure) { assertEquals("authorization", error.code) }
        }
    }

    @Test fun fetchesKeysForEachAdmissionAndRejectsRotationMismatchOrOutage() {
        var calls = 0
        val verifier = GoogleDriveIdentity { calls++; JWKSet(key.toPublicJWK()).toString() }
        repeat(2) { verifier.verify(token(), nonce, now) }
        assertEquals(2, calls)
        for (keys in listOf("{}", JWKSet(RSAKeyGenerator(2048).keyID(key.keyID).generate().toPublicJWK()).toString())) {
            try { GoogleDriveIdentity { keys }.verify(token(), nonce, now); fail("Invalid key accepted") }
            catch (_: GoogleDriveFailure) {}
        }
        try { GoogleDriveIdentity { throw java.io.IOException() }.verify(token(), nonce, now); fail("Outage accepted") }
        catch (_: GoogleDriveFailure) {}
    }
}
