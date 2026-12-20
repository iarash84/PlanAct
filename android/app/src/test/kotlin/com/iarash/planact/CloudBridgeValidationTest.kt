package com.iarash.planact

import io.flutter.plugin.common.MethodCall
import org.junit.Assert.*
import org.junit.Test

/** Pure argument validation only; construction needs a real Android context. */
class CloudBridgeValidationTest {
    private fun call(method: String, arguments: Map<String, Any?>?) =
        MethodCall(method, arguments)

    @Test fun keyVaultRejectsMalformedKeyIdsAndUnknownArguments() {
        for (arguments in listOf(
            mapOf("keyId" to 22),
            mapOf("keyId" to "short"),
            mapOf("keyId" to "AAAAAAAAAAAAAAAAAAAAAA", "forbidden" to "x"),
        )) {
            try {
                CloudKeyVaultBridge.validate(call("create", arguments))
                fail("Invalid key vault arguments accepted")
            } catch (_: IllegalArgumentException) {} catch (_: GoogleDriveFailure) {}
        }
        CloudKeyVaultBridge.validate(call("create", mapOf("keyId" to "AAAAAAAAAAAAAAAAAAAAAA")))
        CloudKeyVaultBridge.validate(call("reveal", mapOf("keyId" to "AAAAAAAAAAAAAAAAAAAAAA")))
        CloudKeyVaultBridge.validate(call("status", emptyMap()))
        CloudKeyVaultBridge.validate(call("authenticate", emptyMap()))
        CloudKeyVaultBridge.validate(call("deviceSecure", emptyMap()))
        CloudKeyVaultBridge.validate(call("secureScreen", mapOf("enable" to true)))
        try {
            CloudKeyVaultBridge.validate(call("secureScreen", mapOf("enable" to "yes")))
            fail("Non-boolean secure flag accepted")
        } catch (_: IllegalArgumentException) {} catch (_: GoogleDriveFailure) {}
    }

    @Test fun workSchedulingValidatesExplicitChoicesAndDurableRetryIntent() {
        for (arguments in listOf(
            mapOf<String, Any?>("generation" to -1, "schedule" to "daily", "unmeteredOnly" to true),
            mapOf<String, Any?>("generation" to 4, "schedule" to "hourly", "unmeteredOnly" to true),
            mapOf<String, Any?>("generation" to 4, "schedule" to "daily", "unmeteredOnly" to "yes"),
            mapOf<String, Any?>("generation" to 4, "unmeteredOnly" to true),
        )) {
            try {
                CloudWorkBridge.validate(call("schedule", arguments))
                fail("Invalid scheduling accepted")
            } catch (_: IllegalArgumentException) {} catch (_: GoogleDriveFailure) {}
        }
        CloudWorkBridge.validate(
            call("schedule", mapOf("generation" to 4, "schedule" to "weekly", "unmeteredOnly" to false))
        )
        CloudWorkBridge.validate(call("enqueueNow", mapOf("generation" to 4, "unmeteredOnly" to true)))
        for (arguments in listOf(
            mapOf<String, Any?>("backupId" to "short", "generation" to 4, "attempt" to 1,
                "dueAtMillis" to 1, "unmeteredOnly" to true),
            mapOf<String, Any?>("backupId" to "AAAAAAAAAAAAAAAAAAAAAA", "generation" to 4,
                "attempt" to 0, "dueAtMillis" to 1, "unmeteredOnly" to true),
            mapOf<String, Any?>("backupId" to "AAAAAAAAAAAAAAAAAAAAAA", "generation" to -1,
                "attempt" to 1, "dueAtMillis" to 1, "unmeteredOnly" to true),
            mapOf<String, Any?>("backupId" to "AAAAAAAAAAAAAAAAAAAAAA", "generation" to 4,
                "attempt" to 1, "unmeteredOnly" to true),
        )) {
            try {
                CloudWorkBridge.validate(call("enqueueRetry", arguments))
                fail("Invalid retry intent accepted")
            } catch (_: IllegalArgumentException) {} catch (_: GoogleDriveFailure) {}
        }
        CloudWorkBridge.validate(
            call("enqueueRetry", mapOf("backupId" to "AAAAAAAAAAAAAAAAAAAAAA", "generation" to 4,
                "attempt" to 2, "dueAtMillis" to 100, "unmeteredOnly" to true))
        )
        CloudWorkBridge.validate(call("cancelAll", emptyMap()))
        try {
            CloudWorkBridge.validate(call("cancelAll", mapOf("generation" to 1)))
            fail("Cancel arguments accepted")
        } catch (_: IllegalArgumentException) {} catch (_: GoogleDriveFailure) {}
    }

    @Test fun scheduleRepeatIntervalsMatchApprovedDailyWeeklyPeriods() {
        assertEquals(24L * 60, CloudWorkBridge.repeatIntervalMinutes("daily"))
        assertEquals(7L * 24 * 60, CloudWorkBridge.repeatIntervalMinutes("weekly"))
        for (schedule in listOf("hourly", "")) {
            try {
                CloudWorkBridge.repeatIntervalMinutes(schedule)
                fail("Unknown schedule accepted")
            } catch (_: GoogleDriveFailure) {}
        }
    }

    @Test fun retryDelayNeverSchedulesInThePast() {
        assertEquals(0, CloudWorkBridge.retryDelayMillis(100, 500))
        assertEquals(50, CloudWorkBridge.retryDelayMillis(150, 100))
        assertEquals(0, CloudWorkBridge.retryDelayMillis(100, 100))
    }
}
