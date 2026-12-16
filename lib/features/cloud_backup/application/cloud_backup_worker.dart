import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/core/database/database_admission.dart';
import 'package:sqlite3/sqlite3.dart';

import '../domain/cloud_format.dart';
import 'cloud_backup_contracts.dart';
import 'cloud_backup_preparation.dart';
import 'cloud_backup_transfer.dart';
import 'cloud_operational_state.dart';
import 'cloud_retention_coordinator.dart';
import 'cloud_retry_coordinator.dart';

/// Worker-side database boundary. The WorkManager run is the native job
/// admission; the OS file lock arbitrates with every other engine. A timed-out
/// exclusive acquisition defers the snapshot instead of failing a backup.
/// Restore never runs here, so the foreground restore boundary is refused.
class WorkerCloudBoundary implements CloudDatabaseBoundary {
  WorkerCloudBoundary({
    required this.admission,
    required this.path,
    this.cancelled,
  });

  final DatabaseAdmission admission;
  final String path;
  final bool Function()? cancelled;

  void _check() {
    if (cancelled?.call() ?? false) {
      throw const CloudBackupFailure(CloudFailure.cancelled);
    }
  }

  @override
  Future<T> withSharedAdmission<T>(
    Future<T> Function(int databaseGeneration) action,
  ) async {
    final lease = await admission.acquire(path);
    try {
      return await action(lease.generation);
    } finally {
      await lease.release();
    }
  }

  @override
  Future<T> withExclusiveSnapshotBoundary<T>(
    Future<T> Function(int databaseGeneration) action,
  ) async {
    _check();
    DatabaseLease? lease;
    try {
      lease = await admission.acquire(path, exclusive: true);
      return await action(lease.generation);
    } on Exception catch (error) {
      if (error is CloudBackupFailure) rethrow;
      // Native admission denial is a deferral: the durable configuration is
      // unchanged and a later run retries the snapshot from the beginning.
      throw const CloudBackupFailure(CloudFailure.temporary);
    } finally {
      await lease?.release();
    }
  }

  @override
  Future<T> withForegroundRestoreBoundary<T>(
    Future<T> Function(int databaseGeneration) action,
  ) => throw const CloudBackupFailure(CloudFailure.incompatible);
}

/// Consistent redacted snapshot from a read-only connection inside the short
/// exclusive boundary. Identical redaction SQL to the manual export path; the
/// temporary target never survives the call.
Future<Uint8List> cloudWorkerSnapshotBytes(File live) async {
  final target = File('${live.path}.cloud-export');
  try {
    if (await target.exists()) await target.delete();
    final escaped = target.path.replaceAll("'", "''");
    final source = sqlite3.open(live.path, mode: OpenMode.readOnly);
    try {
      source.execute("VACUUM INTO '$escaped'");
    } finally {
      source.close();
    }
    final copy = sqlite3.open(target.path);
    try {
      copy.execute('PRAGMA secure_delete = ON');
      copy.execute("UPDATE staged_imports SET raw_text = ''");
      copy.execute(
        'UPDATE reminder_instances SET platform_notification_id = NULL',
      );
      copy.execute('VACUUM');
    } finally {
      copy.close();
    }
    return await target.readAsBytes();
  } finally {
    if (await target.exists()) await target.delete();
  }
}

/// Trusted schema reference built with the real current creation/migration
/// code, exactly like the foreground host. Validation never weakens.
Future<(int, List<String>)> cloudWorkerReferenceSchema(
  Directory temporary,
) async {
  final reference = File('${temporary.path}/cloud-schema-reference.sqlite');
  if (await reference.exists()) await reference.delete();
  final expected = AppDatabase(NativeDatabase(reference));
  try {
    await expected.customSelect('SELECT 1').get();
    final version = expected.schemaVersion;
    await expected.close();
    final db = sqlite3.open(reference.path, mode: OpenMode.readOnly);
    final schema = _schemaOf(db);
    db.close();
    return (version, schema);
  } finally {
    if (await reference.exists()) await reference.delete();
  }
}

List<String> _schemaOf(Database db) => db
    .select(
      "SELECT type, name, tbl_name, sql FROM sqlite_master "
      "WHERE name NOT LIKE 'sqlite_%' ORDER BY type, name",
    )
    .map(
      (row) =>
          '${row['type']}|${row['name']}|${row['tbl_name']}|'
          '${(row['sql'] as String? ?? '').replaceAll(RegExp(r'\s+'), ' ').replaceAll('IF NOT EXISTS ', '').trim()}',
    )
    .toList();

/// Worker snapshot port: the short exclusive boundary owns the read-only
/// export; validation enforces the trusted current schema version bound.
class WorkerSnapshotPort implements CloudSnapshotPort {
  const WorkerSnapshotPort({
    required this.boundary,
    required this.createSnapshot,
    required this.maxPayloadBytes,
    required this.schemaVersion,
  });

  final CloudDatabaseBoundary boundary;
  final Future<Uint8List> Function() createSnapshot;

  @override
  final int maxPayloadBytes;
  final int schemaVersion;

  @override
  Future<Uint8List> createValidatedRedactedSnapshot() =>
      boundary.withExclusiveSnapshotBoundary((_) async {
        final payload = await createSnapshot();
        _check(payload);
        return payload;
      });

  void _check(Uint8List payload) {
    if (payload.isEmpty ||
        payload.length > maxPayloadBytes ||
        payload.length > cloudPlaintextLimit) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
  }

  @override
  Future<void> validateCandidate(
    Uint8List plaintext,
    CloudHeader header,
  ) async {
    _check(plaintext);
    if (header.payloadBytes != plaintext.length ||
        header.schemaVersion <= 0 ||
        header.schemaVersion > schemaVersion) {
      throw const CloudBackupFailure(CloudFailure.incompatible);
    }
  }
}

/// One complete WorkManager run: expiry, resume-or-fresh backup, transfer,
/// durable completion and same-collection retention. Returns only the
/// WorkManager retry flag; durable intent and state stay authoritative.
class CloudBackupWorkerRun {
  CloudBackupWorkerRun({
    required this.state,
    required this.boundary,
    required this.files,
    required this.provider,
    required this.secrets,
    required this.encryption,
    required this.retries,
    required this.retryScheduler,
    required this.clock,
    required this.random,
    required this.schemaVersion,
    required this.appVersion,
    required this.maxPayloadBytes,
    required this.createSnapshot,
    required this.isCancelled,
    this.retention,
  });

  final CloudOperationalState state;
  final CloudDatabaseBoundary boundary;
  final CloudPreparationFiles files;
  final CloudBackupProvider provider;
  final CloudSecretStore secrets;
  final CloudPackageEncryption encryption;
  final CloudRetryState retries;
  final CloudRetryScheduler retryScheduler;
  final DateTime Function() clock;
  final CloudRandomSource random;
  final int schemaVersion;
  final String appVersion;
  final int maxPayloadBytes;
  final Future<Uint8List> Function() createSnapshot;
  final bool Function() isCancelled;
  final CloudRetentionCoordinator? retention;

  bool _retryable(CloudBackupFailure failure) =>
      failure.kind == CloudFailure.temporary ||
      failure.kind == CloudFailure.rateLimited;

  Future<bool> run() async {
    final configuration = state.readConfiguration();
    if (!configuration.enabled || isCancelled()) return false;
    final expired = state.expireAfterNativeAdmission(
      expectedGeneration: configuration.generation,
      now: clock(),
    );
    for (final reference in expired) {
      try {
        await files.delete(reference);
      } catch (_) {
        // Cleanup failure never decides the run outcome.
      }
    }
    if (isCancelled() || !state.readConfiguration().enabled) return false;
    final generation = state.readConfiguration().generation;
    final active = state.activeBackupId();
    try {
      if (active != null) {
        await _resume(active, generation);
      } else {
        await _fresh(generation);
      }
      return false;
    } on CloudBackupFailure catch (failure) {
      if (isCancelled() ||
          failure.kind == CloudFailure.stale ||
          failure.kind == CloudFailure.cancelled) {
        return false;
      }
      if (!_retryable(failure)) return false;
      final id = state.activeBackupId();
      if (id != null && retries.pendingRetry(id, clock()) != null) {
        // Durable retry intent exists; native retry work owns the schedule.
        return false;
      }
      return true;
    }
  }

  Future<void> _resume(String backupId, int generation) async {
    final operation = state.operation(backupId);
    if (operation == null ||
        operation.generation != generation ||
        !{'prepared', 'verified'}.contains(operation.stage) ||
        clock().isAfter(operation.startedAt.add(cloudOperationLifetime))) {
      return;
    }
    final pending = retries.pendingRetry(backupId, clock());
    if (pending != null && clock().isBefore(pending.dueAt)) return;
    var owner = operation.owner;
    if (!clock().isBefore(operation.leaseUntil)) {
      // The WorkManager run is the native admission for ownership takeover; an
      // expired logical lease never grants silent continuation.
      owner = _newOwner();
      state.takeOverAfterNativeAdmission(
        backupId: backupId,
        generation: generation,
        previousOwner: operation.owner,
        newOwner: owner,
        now: clock(),
      );
    }
    await _transfer(backupId, generation, owner);
    final configuration = state.readConfiguration();
    final accountRef = configuration.accountRef;
    final collectionId = configuration.collectionId;
    if (configuration.generation != generation ||
        configuration.provider != provider.provider ||
        accountRef == null ||
        collectionId == null) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
    await retention?.afterCompletion(
      backupId: backupId,
      generation: generation,
      owner: owner,
      account: CloudAccount(provider.provider, accountRef),
      collectionId: collectionId,
      isCancelled: isCancelled,
    );
  }

  Future<void> _fresh(int generation) async {
    final configuration = state.readConfiguration();
    final account = CloudAccount(
      configuration.provider!,
      configuration.accountRef!,
    );
    final owner = _newOwner();
    final operation = await CloudBackupPreparation(
      state: state,
      snapshots: WorkerSnapshotPort(
        boundary: boundary,
        createSnapshot: createSnapshot,
        maxPayloadBytes: maxPayloadBytes,
        schemaVersion: schemaVersion,
      ),
      secrets: secrets,
      encryption: encryption,
      files: files,
      schemaVersion: schemaVersion,
      appVersion: appVersion,
      clock: clock,
    ).prepare(generation: generation, owner: owner);
    await _transfer(operation.backupId, generation, owner);
    await retention?.afterCompletion(
      backupId: operation.backupId,
      generation: generation,
      owner: owner,
      account: account,
      collectionId: configuration.collectionId!,
      isCancelled: isCancelled,
    );
  }

  Future<void> _transfer(String backupId, int generation, String owner) async {
    await CloudBackupTransfer(
      state: state,
      retries: retries,
      files: files,
      provider: provider,
      retryCoordinator: CloudRetryCoordinator(
        operations: state,
        retries: retries,
        scheduler: retryScheduler,
      ),
      clock: clock,
    ).send(backupId: backupId, generation: generation, owner: owner);
  }

  String _newOwner() {
    final raw = cloudEncode(random.bytes(cloudWorkerOwnerLength));
    // Keep the durable owner within the shared [A-Za-z0-9_-]{1,128} contract.
    return 'worker${raw.replaceAll('-', 'x').replaceAll('_', 'y')}';
  }
}

const cloudWorkerOwnerLength = 16;
