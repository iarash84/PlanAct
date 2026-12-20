package com.iarash.planact

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import io.flutter.plugin.common.MethodCall
import java.io.File

/**
 * Read-only operational admission shared by the foreground bridge and the
 * background worker. Never creates/migrates the operational store and never
 * holds its writer across HTTP. Every sending request re-checks durable owner,
 * configuration generation, consent and live lease before and after network.
 */
internal object CloudSendingAdmission {
    fun file(context: Context) = File(context.noBackupFilesDir, "cloud-backup-v1/operations.sqlite")

    fun admit(context: Context, command: MethodCall) {
        val file = file(context)
        if (!file.isFile) throw GoogleDriveFailure("stale")
        SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
            if (db.version != 2) throw GoogleDriveFailure("incompatible")
            db.rawQuery("""SELECT c.generation,c.enabled,c.provider,c.account_ref,c.collection_id,
                o.generation,o.owner,o.lease_until,o.started_at,o.stage,o.wire_bytes,o.sha256,
                o.remote_object_id,p.collection_id,a.account_ref
                FROM configuration c JOIN operations o ON o.backup_id=?
                JOIN parameters p ON p.backup_id=o.backup_id
                JOIN accounts a ON a.provider=c.provider WHERE c.id=1""",
                arrayOf(string(command, "backupId"))).use { row ->
                if (!row.moveToFirst()) throw GoogleDriveFailure("stale")
                val now = System.currentTimeMillis()
                val expectedStage = when (command.method) {
                    "upload" -> "prepared"
                    "publish" -> "verified"
                    else -> "completed"
                }
                val valid = GoogleDriveProviderBridge.sendingAdmissionMatches(
                    number(command, "configGeneration"), string(command, "owner"),
                    string(command, "accountRef"), row.getLong(0), row.getInt(1), row.getString(2),
                    row.getString(3), row.getLong(5), row.getString(6), row.getLong(7), row.getLong(8),
                    row.getString(9), expectedStage, now
                ) && row.getString(4) == row.getString(13) && row.getString(14) == row.getString(3)
                if (!valid || row.moveToNext()) throw GoogleDriveFailure("stale")
                row.moveToFirst()
                if (command.method == "upload" && (string(command, "operationId") != string(command, "backupId") ||
                    string(command, "collectionId") != row.getString(4))) throw GoogleDriveFailure("stale")
                if (command.method != "delete" && (number(command, "length") != row.getLong(10) ||
                    string(command, "sha256") != row.getString(11))) throw GoogleDriveFailure("stale")
                if (command.method == "publish" && string(command, "objectId") != row.getString(12)) {
                    throw GoogleDriveFailure("stale")
                }
                if (command.method == "delete" && (string(command, "collectionId") != row.getString(4) ||
                    string(command, "objectId") == row.getString(12))) throw GoogleDriveFailure("stale")
            }
        }
    }

    private fun string(call: MethodCall, key: String) =
        call.argument<String>(key) ?: throw GoogleDriveFailure("invalidData")

    private fun number(call: MethodCall, key: String): Long = when (val value = call.argument<Any>(key)) {
        is Long -> value
        is Int -> value.toLong()
        else -> throw GoogleDriveFailure("invalidData")
    }
}
