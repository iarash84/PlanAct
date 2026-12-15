package com.iarash.planact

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

    @Test fun connectionFailsClosedWithoutLaunchingAuthorizationOrAcceptingIdentity() {
        val result = Result()
        GoogleDriveProviderBridge.handle(MethodCall("connect", null), result)
        assertEquals("personalEligibilityUnavailable", result.code)
        assertFalse(result.succeeded)
        val forged = Result()
        GoogleDriveProviderBridge.handle(MethodCall("connect", mapOf("personal" to true, "email" to "fake@gmail.com")), forged)
        assertEquals("invalidData", forged.code)
    }

    @Test fun everyOperationRejectsForgedAccountsTokensPathsAndConsent() {
        for (operation in listOf("disconnect", "list", "upload", "download", "publish", "delete")) {
            val result = Result()
            GoogleDriveProviderBridge.handle(MethodCall(operation, mapOf("accountRef" to "forged",
                "accessToken" to "must-not-be-used", "path" to "/private/file", "confirmed" to true)), result)
            assertEquals("authorization", result.code)
            assertFalse(result.succeeded)
        }
        val result = Result()
        GoogleDriveProviderBridge.handle(MethodCall("getToken", null), result)
        assertTrue(result.unknown)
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
            bytes.copyOf().also { it[3] = 2 }, ByteArray(16385))) {
            try { GoogleDriveCredential.decode(invalid); fail("Malformed credential accepted") }
            catch (_: IllegalArgumentException) {} catch (_: java.io.IOException) {}
        }
        assertFalse(value.toString().contains("synthetic-token"))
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
