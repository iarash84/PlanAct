package com.iarash.planact

import android.content.Context
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequest
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequest
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.workDataOf
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.TimeUnit

/**
 * AndroidX WorkManager scheduling bridge. Approximate system scheduling only:
 * no exact alarms, no permanent service, no Flutter timer. Work data carries
 * non-secret identifiers only; durable consent and generation live in the
 * operational SQLite store and are re-checked by every worker run.
 */
internal object CloudWorkBridge {
    const val CHANNEL = "planact/cloud-work"
    const val PERIODIC_NAME = "planact-cloud-periodic"
    const val NOW_NAME = "planact-cloud-now"
    const val RETRY_NAME = "planact-cloud-retry"

    internal fun networkType(unmeteredOnly: Boolean): NetworkType =
        if (unmeteredOnly) NetworkType.UNMETERED else NetworkType.CONNECTED

    internal fun constraints(unmeteredOnly: Boolean): Constraints = Constraints.Builder()
        .setRequiredNetworkType(networkType(unmeteredOnly))
        .setRequiresBatteryNotLow(true)
        .build()

    internal fun repeatIntervalMinutes(schedule: String): Long = when (schedule) {
        "daily" -> TimeUnit.DAYS.toMinutes(1)
        "weekly" -> TimeUnit.DAYS.toMinutes(7)
        else -> throw GoogleDriveFailure("invalidData")
    }

    /** Retry delay is durable policy; WorkManager only approximates the due time. */
    internal fun retryDelayMillis(dueAtMillis: Long, nowMillis: Long): Long =
        (dueAtMillis - nowMillis).coerceAtLeast(0)

    internal fun data(generation: Long, unmeteredOnly: Boolean) = workDataOf(
        "generation" to generation,
        "unmeteredOnly" to unmeteredOnly,
    )

    internal fun retryData(
        backupId: String,
        generation: Long,
        attempt: Int,
        unmeteredOnly: Boolean,
    ) = workDataOf(
        "backupId" to backupId,
        "generation" to generation,
        "attempt" to attempt,
        "unmeteredOnly" to unmeteredOnly,
    )

    internal fun periodicRequest(schedule: String, generation: Long, unmeteredOnly: Boolean):
        PeriodicWorkRequest = PeriodicWorkRequestBuilder<CloudBackupWorker>(
            repeatIntervalMinutes(schedule), TimeUnit.MINUTES,
        )
            .setConstraints(constraints(unmeteredOnly))
            .setInputData(data(generation, unmeteredOnly))
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.SECONDS)
            .build()

    internal fun oneTimeRequest(generation: Long, unmeteredOnly: Boolean): OneTimeWorkRequest =
        OneTimeWorkRequestBuilder<CloudBackupWorker>()
            .setConstraints(constraints(unmeteredOnly))
            .setInputData(data(generation, unmeteredOnly))
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.SECONDS)
            .build()

    internal fun retryRequest(
        backupId: String,
        generation: Long,
        attempt: Int,
        delayMillis: Long,
        unmeteredOnly: Boolean,
    ): OneTimeWorkRequest = OneTimeWorkRequestBuilder<CloudBackupWorker>()
        .setConstraints(constraints(unmeteredOnly))
        .setInputData(retryData(backupId, generation, attempt, unmeteredOnly))
        .setInitialDelay(delayMillis, TimeUnit.MILLISECONDS)
        .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 30, TimeUnit.SECONDS)
        .build()

    internal fun validate(call: MethodCall) {
        val args = call.arguments as? Map<*, *> ?: throw GoogleDriveFailure("invalidData")
        when (call.method) {
            "schedule" -> {
                require(setOf("generation", "schedule", "unmeteredOnly").all { args.containsKey(it) })
                require(number(call, "generation") >= 0)
                require(call.argument<String>("schedule") in setOf("daily", "weekly"))
                require(args["unmeteredOnly"] is Boolean)
            }
            "enqueueNow" -> {
                require(number(call, "generation") >= 0 && args["unmeteredOnly"] is Boolean)
            }
            "enqueueRetry" -> {
                require(args.containsKey("backupId") && args.containsKey("generation") &&
                    args.containsKey("attempt") && args.containsKey("dueAtMillis") &&
                    args["unmeteredOnly"] is Boolean)
                require(number(call, "generation") >= 0 && number(call, "attempt") >= 1)
                require(call.argument<String>("backupId")!!.matches(Regex("[A-Za-z0-9_-]{22}")))
            }
            "cancelAll" -> require(args.isEmpty())
            else -> throw GoogleDriveFailure("invalidData")
        }
    }

    fun handle(context: Context, call: MethodCall, result: MethodChannel.Result) {
        try {
            validate(call)
            val manager = WorkManager.getInstance(context)
            val unmeteredOnly = call.argument<Boolean>("unmeteredOnly") == true
            when (call.method) {
                "schedule" -> {
                    val generation = number(call, "generation")
                    val schedule = call.argument<String>("schedule")!!
                    manager.enqueueUniquePeriodicWork(
                        PERIODIC_NAME,
                        ExistingPeriodicWorkPolicy.UPDATE,
                        periodicRequest(schedule, generation, unmeteredOnly),
                    )
                    result.success(null)
                }
                "enqueueNow" -> {
                    val generation = number(call, "generation")
                    manager.enqueueUniqueWork(
                        NOW_NAME, ExistingWorkPolicy.REPLACE, oneTimeRequest(generation, unmeteredOnly),
                    )
                    result.success(null)
                }
                "enqueueRetry" -> {
                    val backupId = call.argument<String>("backupId")!!
                    val generation = number(call, "generation")
                    val attempt = number(call, "attempt").toInt()
                    val delay = retryDelayMillis(number(call, "dueAtMillis"), System.currentTimeMillis())
                    manager.enqueueUniqueWork(
                        RETRY_NAME,
                        ExistingWorkPolicy.REPLACE,
                        retryRequest(backupId, generation, attempt, delay, unmeteredOnly),
                    )
                    result.success(null)
                }
                "cancelAll" -> {
                    manager.cancelUniqueWork(PERIODIC_NAME)
                    manager.cancelUniqueWork(NOW_NAME)
                    manager.cancelUniqueWork(RETRY_NAME)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (error: GoogleDriveFailure) {
            result.error(error.code, "Cloud scheduling unavailable", null)
        } catch (_: Exception) {
            result.error("temporary", "Cloud scheduling unavailable", null)
        }
    }

    private fun number(call: MethodCall, key: String): Long = when (val value = call.argument<Any>(key)) {
        is Long -> value
        is Int -> value.toLong()
        else -> throw GoogleDriveFailure("invalidData")
    }
}
