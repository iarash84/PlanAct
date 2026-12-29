package com.iarash.planact

import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialInterruptedException
import androidx.credentials.exceptions.GetCredentialProviderConfigurationException
import androidx.credentials.exceptions.GetCredentialUnknownException
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.junit.Assert.*
import org.junit.Test

class GoogleDriveSecurityTest {
    private class Result : MethodChannel.Result {
        var code: String? = null
        var succeeded = false
        var unknown = false
        override fun success(result: Any?) { succeeded = true }
        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            code = errorCode
            assertNull(errorDetails)
        }
        override fun notImplemented() { unknown = true }
    }

    @Test fun connectionRequiresExplicitAttestationAndRejectsClaimsOrSecrets() {
        for (arguments in listOf(null, mapOf("personalAccountAttested" to false),
            mapOf("personalAccountAttested" to true, "email" to "fake@gmail.com"))) {
            try {
                GoogleDriveProviderBridge.validate(MethodCall("connect", arguments))
                fail("Invalid admission accepted")
            } catch (_: IllegalArgumentException) {} catch (_: GoogleDriveFailure) {}
        }
        GoogleDriveProviderBridge.validate(MethodCall("connect", mapOf("personalAccountAttested" to true)))
    }

    @Test fun everyOperationRejectsForgedAccountsTokensPathsAndConsent() {
        for (operation in listOf("disconnect", "list", "upload", "download", "publish", "delete")) {
            try {
                GoogleDriveProviderBridge.validate(MethodCall(operation, mapOf("accountRef" to "forged",
                    "accessToken" to "must-not-be-used", "path" to "/private/file", "confirmed" to true)))
                fail("Injected arguments accepted")
            } catch (_: IllegalArgumentException) {} catch (_: GoogleDriveFailure) {}
        }
    }

    @Test fun credentialRecordRoundTripHasOpaqueLocalAccountAndStrictVersion() {
        val value = GoogleDriveCredential("00000000-0000-4000-8000-000000000001", "opaque_permission", "synthetic-token", 123456)
        val bytes = value.encode()
        val decoded = GoogleDriveCredential.decode(bytes)
        assertEquals(value.accountRef, decoded.accountRef)
        assertEquals(value.permissionId, decoded.permissionId)
        assertEquals(value.accessToken, decoded.accessToken)
        assertEquals(value.expiresAtMillis, decoded.expiresAtMillis)
        for (invalid in listOf(bytes.copyOf(bytes.size - 1), bytes + byteArrayOf(1),
            bytes.copyOf().also { it[3] = 3 }, ByteArray(16385))) {
            try { GoogleDriveCredential.decode(invalid); fail("Malformed credential accepted") }
            catch (_: IllegalArgumentException) {} catch (_: java.io.IOException) {}
        }
        assertFalse(value.toString().contains("synthetic-token"))
    }

    @Test fun orphanRecoveryOnlyAcceptsRetainedVerifiedIdentity() {
        val retained = GoogleDriveCredential("00000000-0000-4000-8000-000000000001", "permission", "token", 1,
            "verified-subject", "synthetic@example.test", 4)
        assertTrue(GoogleDriveProviderBridge.sameIdentity(retained, "verified-subject", "synthetic@example.test"))
        assertFalse(GoogleDriveProviderBridge.sameIdentity(retained, "other-subject", "synthetic@example.test"))
        assertFalse(GoogleDriveProviderBridge.sameIdentity(retained, "verified-subject", "other@example.test"))
        assertTrue(GoogleDriveProviderBridge.sameIdentity(null, "new-subject", "synthetic@example.test"))
    }

    @Test fun generationRebindRequiresExplicitReconnectAgainstUnchangedPreviousGeneration() {
        assertTrue(GoogleDriveCredentialVault.generationUpdateAllowed(4, 4, null))
        assertFalse(GoogleDriveCredentialVault.generationUpdateAllowed(4, 5, null))
        assertTrue(GoogleDriveCredentialVault.generationUpdateAllowed(4, 5, 4))
        assertFalse(GoogleDriveCredentialVault.generationUpdateAllowed(5, 6, 4))
        assertFalse(GoogleDriveCredentialVault.generationUpdateAllowed(-1, 5, -1))
    }

    @Test fun sendingRequiresDurableOwnerGenerationAccountConsentAndLiveLease() {
        fun admitted(generation: Long = 7, owner: String = "owner", enabled: Int = 1,
            account: String = "account", provider: String = "googleDrive", lease: Long = 200,
            started: Long = 50, stage: String = "prepared", now: Long = 100) =
            GoogleDriveProviderBridge.sendingAdmissionMatches(7, "owner", "account", generation,
                enabled, provider, account, 7, owner, lease, started, stage, "prepared", now)
        assertTrue(admitted())
        assertFalse(admitted(generation = 8))
        assertFalse(admitted(owner = "replacement"))
        assertFalse(admitted(enabled = 0))
        assertFalse(admitted(account = "other"))
        assertFalse(admitted(provider = "oneDrive"))
        assertFalse(admitted(lease = 100))
        assertFalse(admitted(started = 101))
        assertFalse(admitted(stage = "invalidated"))
        assertFalse(admitted(now = 86_400_050, lease = Long.MAX_VALUE))
    }

    @Test fun sendingChannelRejectsMissingOwnerAndGeneration() {
        val arguments = mapOf("accountRef" to "00000000-0000-4000-8000-000000000001",
            "objectId" to "remote", "length" to 1, "sha256" to "0".repeat(64),
            "backupId" to "AAAAAAAAAAAAAAAAAAAAAA")
        try {
            GoogleDriveProviderBridge.validate(MethodCall("publish", arguments))
            fail("Missing admission accepted")
        } catch (_: IllegalArgumentException) {}
        GoogleDriveProviderBridge.validate(MethodCall("publish", arguments + mapOf(
            "owner" to "00000000-0000-4000-8000-000000000002", "configGeneration" to 7)))
    }

    @Test fun onlyUnauthorizedResponsesClearCachedTokenAndClearFailureStaysAuthorization() {
        val cleared = mutableListOf<String>()
        for (status in listOf(200, 403, 429, 500)) {
            GoogleDriveHttps.clearInvalidToken(status, "synthetic", cleared::add)
        }
        assertTrue(cleared.isEmpty())
        GoogleDriveHttps.clearInvalidToken(401, "synthetic", cleared::add)
        assertEquals(listOf("synthetic"), cleared)
        try {
            GoogleDriveHttps.clearInvalidToken(401, "synthetic") { throw IllegalStateException("private") }
            fail("Clear failure ignored")
        } catch (error: GoogleDriveFailure) { assertEquals("authorization", error.code) }
    }

    @Test fun credentialFailuresOnlyTreatCancellationAndOfficialInterruptionAsRetryable() {
        assertEquals("cancelled", GoogleDriveProviderBridge.credentialFailureCode(
            GetCredentialCancellationException()))
        assertEquals("temporary", GoogleDriveProviderBridge.credentialFailureCode(
            GetCredentialInterruptedException()))
        assertEquals("authorization", GoogleDriveProviderBridge.credentialFailureCode(
            GetCredentialProviderConfigurationException()))
        assertEquals("authorization", GoogleDriveProviderBridge.credentialFailureCode(
            GetCredentialUnknownException()))
    }

    @Test fun credentialFailureDiagnosticContainsOnlySdkClassAndType() {
        val error = GetCredentialUnknownException("private-message-must-not-be-logged")
        val diagnostic = GoogleDriveProviderBridge.credentialFailureDiagnostic(error)
        assertEquals(
            "Credential Manager failure class=${error.javaClass.name} type=${error.type}",
            diagnostic)
        assertFalse(diagnostic.contains("private-message-must-not-be-logged"))
    }

    @Test fun authorizationRequiresExactlyTheApprovedAppDataScope() {
        assertTrue(GoogleDriveProviderBridge.grantedScopesMatch(
            listOf(GoogleDriveAuthorizationBridge.APP_DATA_SCOPE)))
        assertFalse(GoogleDriveProviderBridge.grantedScopesMatch(emptyList()))
        assertFalse(GoogleDriveProviderBridge.grantedScopesMatch(listOf(
            GoogleDriveAuthorizationBridge.APP_DATA_SCOPE,
            "https://www.googleapis.com/auth/drive.file")))
    }

    @Test fun credentialRecordRejectsInvalidAccountAndHeaderInjection() {
        for (value in listOf(
            GoogleDriveCredential("email@gmail.com", "permission", "token", 1),
            GoogleDriveCredential("00000000-0000-4000-8000-000000000001", "permission", "token\r\nInjected: yes", 1),
            GoogleDriveCredential("00000000-0000-4000-8000-000000000001", "permission", "token", 0))) {
            try { value.encode(); fail("Invalid credential accepted") } catch (_: IllegalArgumentException) {}
        }
    }
}
