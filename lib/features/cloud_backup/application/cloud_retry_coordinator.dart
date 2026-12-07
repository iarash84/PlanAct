import 'cloud_backup_contracts.dart';
import 'cloud_operational_state.dart';
import 'cloud_retry_policy.dart';

class CloudPendingRetry {
  const CloudPendingRetry({
    required this.backupId,
    required this.generation,
    required this.attempt,
    required this.dueAt,
    required this.unmeteredOnly,
  });
  final String backupId;
  final int generation, attempt;
  final DateTime dueAt;
  final bool unmeteredOnly;
}

abstract interface class CloudRetryState {
  int retryCount(String backupId);
  CloudPendingRetry? pendingRetry(String backupId, DateTime now);
  void saveRetry({
    required String backupId,
    required int generation,
    required String owner,
    required int expectedRetries,
    required DateTime now,
    required DateTime dueAt,
  });
}

abstract interface class CloudRetryScheduler {
  /// Implementations use unique work identified by backup + attempt, and must
  /// recheck durable admission before executing. No secrets belong in work data.
  Future<void> enqueueRetry(CloudPendingRetry retry);
}

/// The caller holds native cloud-job admission. Durable intent precedes OS work;
/// enqueue failure leaves intent available for reconciliation after restart.
class CloudRetryCoordinator {
  const CloudRetryCoordinator({
    required this.operations,
    required this.retries,
    required this.scheduler,
    this.policy = const CloudRetryPolicy(),
  });
  final CloudOperationalState operations;
  final CloudRetryState retries;
  final CloudRetryScheduler scheduler;
  final CloudRetryPolicy policy;

  Future<CloudRetryDecision> failed({
    required String backupId,
    required int generation,
    required String owner,
    required CloudBackupFailure failure,
    required DateTime now,
  }) async {
    final operation = operations.operation(backupId);
    if (operation == null ||
        operation.generation != generation ||
        operation.owner != owner) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
    final count = retries.retryCount(backupId);
    final decision = policy.decide(
      failure: failure,
      previousRetries: count,
      startedAt: operation.startedAt,
      now: now,
    );
    if (decision.delay == null) return decision;
    retries.saveRetry(
      backupId: backupId,
      generation: generation,
      owner: owner,
      expectedRetries: count,
      now: now,
      dueAt: now.add(decision.delay!),
    );
    await reconcile(backupId: backupId, now: now);
    return decision;
  }

  Future<void> reconcile({
    required String backupId,
    required DateTime now,
  }) async {
    final pending = retries.pendingRetry(backupId, now);
    if (pending != null) await scheduler.enqueueRetry(pending);
  }
}
