import 'dart:async';

import 'package:crypto/crypto.dart' as crypto;

import '../domain/cloud_format.dart';
import 'cloud_backup_contracts.dart';
import 'cloud_operational_state.dart';
import 'cloud_retry_coordinator.dart';

/// Private encrypted staging only. Implementations must reject traversal and
/// symlinks and never resolve references inside the portable personal database.
abstract interface class CloudStagedFiles {
  Stream<List<int>> read(String reference);
  Future<void> delete(String reference);
}

class CloudTransferResult {
  const CloudTransferResult({required this.cleanupPending});
  final bool cleanupPending;
}

/// Transfers an already validated, encrypted, durably prepared operation.
/// The caller owns native job admission; this class never acquires a personal
/// database lock, opens a personal transaction or generates replacement bytes.
class CloudBackupTransfer {
  CloudBackupTransfer({
    required this.state,
    required this.retries,
    required this.files,
    required this.provider,
    this.retryCoordinator,
    DateTime Function()? clock,
  }) : clock = clock ?? (() => DateTime.now().toUtc());

  final CloudOperationalState state;
  final CloudRetryState retries;
  final CloudStagedFiles files;
  final CloudBackupProvider provider;
  final CloudRetryCoordinator? retryCoordinator;
  final DateTime Function() clock;

  Future<CloudTransferResult> send({
    required String backupId,
    required int generation,
    required String owner,
  }) async {
    CloudBackupFailure? heartbeatFailure;
    void check() {
      if (heartbeatFailure != null) throw heartbeatFailure!;
      final current = state.operation(backupId);
      final configuration = state.readConfiguration();
      final now = clock();
      if (!configuration.enabled ||
          configuration.generation != generation ||
          current == null ||
          current.generation != generation ||
          current.owner != owner ||
          !{'prepared', 'verified'}.contains(current.stage) ||
          now.isBefore(current.startedAt) ||
          !now.isBefore(current.leaseUntil) ||
          !now.isBefore(current.startedAt.add(cloudOperationLifetime))) {
        throw const CloudBackupFailure(CloudFailure.stale);
      }
    }

    check();
    final pending = retries.pendingRetry(backupId, clock());
    if (pending != null && clock().isBefore(pending.dueAt)) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
    final operation = state.operation(backupId)!;
    final configuration = state.readConfiguration();
    if (configuration.provider != provider.provider ||
        configuration.accountRef == null ||
        operation.stagedFileRef == null ||
        operation.wireBytes == null ||
        operation.sha256 == null ||
        !{'prepared', 'verified'}.contains(operation.stage)) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
    final header = CloudHeader.decode(operation.header);
    if (header.backupId != backupId ||
        header.collectionId != configuration.collectionId ||
        header.keyId != configuration.keyId) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
    final account = CloudAccount(provider.provider, configuration.accountRef!);
    final timer = Timer.periodic(cloudHeartbeatInterval, (_) {
      try {
        check();
        state.heartbeat(
          backupId: backupId,
          generation: generation,
          owner: owner,
          now: clock(),
        );
      } on CloudBackupFailure catch (failure) {
        heartbeatFailure = failure;
      } catch (_) {
        heartbeatFailure = const CloudBackupFailure(CloudFailure.corruptState);
      }
    });
    try {
      CloudRemoteObject remote;
      if (operation.stage == 'prepared') {
        var length = 0;
        final digest = await crypto.sha256
            .bind(
              files.read(operation.stagedFileRef!).map((chunk) {
                check();
                length += chunk.length;
                if (length > operation.wireBytes!) {
                  throw const CloudBackupFailure(CloudFailure.invalidData);
                }
                return chunk;
              }),
            )
            .single;
        if (length != operation.wireBytes ||
            digest.toString() != operation.sha256) {
          throw const CloudBackupFailure(CloudFailure.invalidData);
        }
        check();
        remote = await provider.upload(
          account,
          operationId: backupId,
          header: header,
          length: operation.wireBytes!,
          bytes: files.read(operation.stagedFileRef!).map((chunk) {
            check();
            return chunk;
          }),
          owner: owner,
          configGeneration: generation,
        );
        check();
        if (remote.backupId != backupId ||
            remote.collectionId != header.collectionId ||
            remote.bytes != operation.wireBytes ||
            remote.objectId.isEmpty) {
          throw const CloudBackupFailure(CloudFailure.invalidData);
        }
        await state.verifyRemoteBytes(
          backupId: backupId,
          generation: generation,
          owner: owner,
          now: clock(),
          remoteObjectId: remote.objectId,
          bytes: provider.download(account, remote).map((chunk) {
            check();
            return chunk;
          }),
        );
      } else {
        final objectId = operation.remoteObjectId;
        if (objectId == null || objectId.isEmpty) {
          throw const CloudBackupFailure(CloudFailure.corruptState);
        }
        remote = CloudRemoteObject(
          objectId: objectId,
          backupId: backupId,
          collectionId: header.collectionId,
          bytes: operation.wireBytes!,
        );
      }
      check();
      // Provider completion must be idempotent by operation/object identity.
      await provider.publishCompletion(
        account,
        remote,
        owner: owner,
        configGeneration: generation,
        backupId: backupId,
      );
      check();
      state.markCompleted(
        backupId: backupId,
        generation: generation,
        owner: owner,
        now: clock(),
      );
    } on CloudBackupFailure catch (failure) {
      await retryCoordinator?.failed(
        backupId: backupId,
        generation: generation,
        owner: owner,
        failure: failure,
        now: clock(),
      );
      rethrow;
    } finally {
      timer.cancel();
    }
    try {
      await files.delete(operation.stagedFileRef!);
      return const CloudTransferResult(cleanupPending: false);
    } catch (_) {
      // Local cleanup cannot turn an already committed backup into a failure.
      return const CloudTransferResult(cleanupPending: true);
    }
  }
}
