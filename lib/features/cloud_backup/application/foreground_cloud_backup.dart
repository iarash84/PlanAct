import 'dart:typed_data';

import '../domain/cloud_format.dart';

import 'cloud_backup_browser.dart';
import 'cloud_backup_contracts.dart';
import 'cloud_backup_restore.dart';
import 'cloud_operational_state.dart';

/// One route's consent is retired on navigation/background, not renewed on resume.
class CloudForegroundConsent {
  bool active = true;
  bool replacing = false;
  bool Function() foreground = () => true;
  bool get valid => foreground() && (active || replacing);
  void retire() => active = false;
}

/// Connected foreground browsing/recovery only; connection never enables sending.
class ForegroundCloudBackup {
  ForegroundCloudBackup({
    required this.state,
    required this.provider,
    required this.decryption,
    required this.snapshots,
    required this.restore,
    required this.boundary,
    required this.scheduler,
    required this.requireUnscheduledStore,
  });

  final CloudOperationalState state;
  final CloudBackupProvider Function(Future<bool> Function()) provider;
  final CloudPackageDecryption decryption;
  final CloudSnapshotPort snapshots;
  final CloudRestorePort restore;
  final CloudDatabaseBoundary boundary;
  final CloudWorkScheduler scheduler;
  final void Function() requireUnscheduledStore;
  bool foreground = true;
  int foregroundEpoch = 0;
  bool _pending = false;
  void Function()? _closeWhenIdle;

  void dispose(void Function() close) {
    foreground = false;
    foregroundEpoch++;
    if (_pending) {
      _closeWhenIdle = close;
    } else {
      close();
    }
  }

  CloudAccount? get account {
    final accounts = state.connectedAccounts().where(
      (a) => a.provider == CloudProvider.googleDrive,
    );
    return accounts.isEmpty ? null : accounts.single;
  }

  Future<T> _admit<T>(
    CloudForegroundConsent consent,
    Future<T> Function() action,
  ) async {
    if (_pending || !foreground || !consent.valid) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
    requireUnscheduledStore();
    _pending = true;
    try {
      return await action();
    } finally {
      _pending = false;
      _closeWhenIdle?.call();
      _closeWhenIdle = null;
    }
  }

  Future<bool> connect(
    CloudForegroundConsent consent,
    Future<bool> Function() attest,
  ) => _admit(consent, () async {
    final generation = state.readConfiguration().generation;
    final connected = await provider(attest).connectPersonalAccount();
    if (connected == null) return false;
    if (state.readConfiguration().generation != generation ||
        connected.provider != CloudProvider.googleDrive) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
    // Native success already committed the vault identity. Retain its opaque
    // reference even after route retirement so disconnect/recovery stays possible.
    state.connect(connected, expectedGeneration: generation);
    if (!foreground || !consent.valid) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
    return true;
  });

  Future<void> disconnect(
    CloudForegroundConsent consent,
  ) => _admit(consent, () async {
    final current = account;
    if (current == null) return;
    final generation = state.readConfiguration().generation;
    await provider(() async => false).disconnect(current);
    // Native revocation already happened: persist it even if the route closed.
    state.disconnect(current.provider, expectedGeneration: generation);
  });

  Future<List<CloudRemoteObject>> refresh(CloudForegroundConsent consent) =>
      _admit(consent, () async {
        final epoch = foregroundEpoch;
        final current = account;
        if (current == null) {
          throw const CloudBackupFailure(CloudFailure.authorization);
        }
        return CloudBackupBrowser(
          state: state,
          provider: provider(() async => false),
        ).refresh(
          account: current,
          expectedGeneration: state.readConfiguration().generation,
          foregroundAuthorizationValid: () =>
              foreground && foregroundEpoch == epoch && consent.valid,
          now: () => DateTime.now().toUtc(),
        );
      });

  Future<bool> restoreSelected({
    required CloudForegroundConsent consent,
    required CloudRemoteObject object,
    required Uint8List recoveryKey,
    required Future<bool> Function(CloudHeader) confirmReplacement,
  }) => _admit(consent, () async {
    final epoch = foregroundEpoch;
    final current = account;
    if (current == null) {
      throw const CloudBackupFailure(CloudFailure.authorization);
    }
    return CloudBackupRestore(
      state: state,
      provider: provider(() async => false),
      decryption: decryption,
      snapshots: snapshots,
      restore: restore,
      boundary: _ForegroundRestoreBoundary(boundary, consent),
      scheduler: scheduler,
    ).restoreSelected(
      account: current,
      object: object,
      recoveryKey: recoveryKey,
      confirmReplacement: confirmReplacement,
      foregroundAuthorizationValid: () =>
          foreground && foregroundEpoch == epoch && consent.valid,
    );
  });
}

/// The root intentionally retires the route while replacing its database.
/// Only that admitted handoff survives route teardown; background still revokes it.
class _ForegroundRestoreBoundary implements CloudDatabaseBoundary {
  const _ForegroundRestoreBoundary(this.delegate, this.consent);
  final CloudDatabaseBoundary delegate;
  final CloudForegroundConsent consent;
  @override
  Future<T> withSharedAdmission<T>(Future<T> Function(int) action) =>
      delegate.withSharedAdmission(action);
  @override
  Future<T> withExclusiveSnapshotBoundary<T>(Future<T> Function(int) action) =>
      delegate.withExclusiveSnapshotBoundary(action);
  @override
  Future<T> withForegroundRestoreBoundary<T>(
    Future<T> Function(int) action,
  ) async {
    if (!consent.valid) throw const CloudBackupFailure(CloudFailure.stale);
    consent.replacing = true;
    try {
      return await delegate.withForegroundRestoreBoundary(action);
    } finally {
      consent.replacing = false;
      consent.retire();
    }
  }
}

/// There is no native scheduler bridge yet. Cancellation succeeds only for a
/// store proven never configured for sending, not by pretending to cancel jobs.
class UnscheduledCloudWork implements CloudWorkScheduler {
  const UnscheduledCloudWork(this.requireUnscheduledStore);
  final void Function() requireUnscheduledStore;
  @override
  Future<void> cancelAll() async => requireUnscheduledStore();
  @override
  Future<void> enqueueNow({
    required int generation,
    required bool unmeteredOnly,
  }) async => throw const CloudBackupFailure(CloudFailure.incompatible);
  @override
  Future<void> schedule({
    required int generation,
    required CloudSchedule schedule,
    required bool unmeteredOnly,
  }) async => throw const CloudBackupFailure(CloudFailure.incompatible);
}
