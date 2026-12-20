import '../domain/cloud_format.dart';
import '../domain/cloud_retention.dart';
import 'cloud_backup_contracts.dart';
import 'cloud_operational_state.dart';

/// Durable verified completions only; remote listing/cache is never authority.
abstract interface class CloudRetentionState {
  List<CloudOperation> completedOperations({
    required int generation,
    required CloudAccount account,
    required String collectionId,
  });
}

class CloudRetentionResult {
  const CloudRetentionResult({this.warning, this.stopped = false});
  final CloudFailure? warning;
  final bool stopped;
}

/// Run only after durable completion, under the caller's native job admission.
/// No personal DB lock is held during remote deletion.
class CloudRetentionCoordinator {
  const CloudRetentionCoordinator({
    required this.state,
    required this.completions,
    required this.provider,
  });
  final CloudOperationalState state;
  final CloudRetentionState completions;
  final CloudBackupProvider provider;

  Future<CloudRetentionResult> afterCompletion({
    required String backupId,
    required int generation,
    required String owner,
    required CloudAccount account,
    required String collectionId,
    bool Function()? isCancelled,
  }) async {
    CloudFailure? warning;
    void check() {
      if (isCancelled?.call() ?? false) {
        throw const CloudBackupFailure(CloudFailure.cancelled);
      }
      final current = state.readConfiguration();
      if (!current.enabled ||
          current.generation != generation ||
          current.provider != account.provider ||
          provider.provider != account.provider ||
          current.accountRef != account.accountRef ||
          current.collectionId != collectionId) {
        throw const CloudBackupFailure(CloudFailure.stale);
      }
    }

    try {
      check();
      final operations = completions.completedOperations(
        generation: generation,
        account: account,
        collectionId: collectionId,
      );
      final completed = operations.map((op) {
        final header = CloudHeader.decode(op.header);
        return CloudCompletedBackup(
          backupId: op.backupId,
          collectionId: header.collectionId,
          createdAt: header.createdAt,
          objectId: op.remoteObjectId!,
        );
      }).toList();
      final candidates = cloudRetentionCandidates(
        currentCollectionId: collectionId,
        newlyVerifiedBackupId: backupId,
        completed: completed,
      );
      for (final candidate in candidates) {
        check();
        final op = operations.singleWhere(
          (op) => op.backupId == candidate.backupId,
        );
        try {
          await provider.deleteRetainedObject(
            account,
            CloudRemoteObject(
              objectId: candidate.objectId,
              backupId: candidate.backupId,
              collectionId: candidate.collectionId,
              bytes: op.wireBytes!,
            ),
            owner: owner,
            configGeneration: generation,
            // Native admission binds deletion to the triggering successful
            // operation, never to the retired candidate being removed.
            backupId: backupId,
          );
        } on CloudBackupFailure catch (failure) {
          check();
          if (failure.kind == CloudFailure.cancelled ||
              failure.kind == CloudFailure.stale) {
            rethrow;
          }
          warning = failure.kind;
        } catch (_) {
          check();
          warning = CloudFailure.temporary;
        }
        check();
      }
      return CloudRetentionResult(warning: warning);
    } on CloudBackupFailure catch (failure) {
      return CloudRetentionResult(warning: failure.kind, stopped: true);
    } catch (_) {
      return const CloudRetentionResult(
        warning: CloudFailure.corruptState,
        stopped: true,
      );
    }
  }
}
