import 'dart:typed_data';

import '../domain/cloud_format.dart';

import 'cloud_backup_browser.dart';
import 'cloud_backup_contracts.dart';
import 'cloud_backup_restore.dart';
import 'cloud_backup_settings.dart';
import 'cloud_operational_state.dart';

/// One route's consent is retired on navigation/background, not renewed on resume.
class CloudForegroundConsent {
  bool active = true;
  bool replacing = false;
  bool Function() foreground = () => true;
  bool get valid => foreground() && (active || replacing);
  void retire() => active = false;
}

/// Guard for a native protected key surface (screenshots/recents blocked).
/// The caller must close it in a `finally`; backgrounding invalidates the
/// journey before the surface closes.
abstract interface class CloudProtectedSurface {
  Future<void> close();
}

/// Key journeys over the native vault. Display/copy each carry their own
/// fresh device authentication; no key text or raw key is ever logged and
/// nothing is persisted outside the vault. Encryption loads come from the
/// inherited [CloudSecretStore] contract.
abstract interface class CloudKeyManagement implements CloudSecretStore {
  Future<String?> existingKeyId();
  Future<CloudProtectedSurface> openProtectedSurface();
}

/// Result of the protected key journey: the canonical display text and whether
/// this journey created the installation's root key.
class CloudKeySetup {
  const CloudKeySetup({
    required this.keyId,
    required this.text,
    required this.created,
  });
  final String keyId;
  final String text;
  final bool created;
}

/// Connected foreground browsing/recovery plus the approved sending setup.
/// Connection alone never enables sending.
class ForegroundCloudBackup {
  ForegroundCloudBackup({
    required this.state,
    required this.provider,
    required this.decryption,
    required this.snapshots,
    required this.restore,
    required this.boundary,
    required this.scheduler,
    required this.keys,
    required this.security,
    required this.random,
  }) : settings = CloudBackupSettings(
         state: state,
         scheduler: scheduler,
         secrets: keys,
         security: security,
         random: random,
       );

  final CloudOperationalState state;
  final CloudBackupProvider Function(Future<bool> Function()) provider;
  final CloudPackageDecryption decryption;
  final CloudSnapshotPort snapshots;
  final CloudRestorePort restore;
  final CloudDatabaseBoundary boundary;
  final CloudWorkScheduler scheduler;
  final CloudKeyManagement keys;
  final CloudActivationSecurity security;
  final CloudRandomSource random;
  final CloudBackupSettings settings;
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

  /// Read-only projection of the durable configuration for status display.
  CloudConfiguration get configuration => state.readConfiguration();

  Future<T> _admit<T>(
    CloudForegroundConsent consent,
    Future<T> Function() action,
  ) async {
    if (_pending || !foreground || !consent.valid) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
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

  /// Protected key journey: reuses the installation's retained root key or
  /// creates the one random root key. Cancellation before acknowledgement
  /// writes nothing; the returned text must only be shown on a protected
  /// surface and never stored or logged.
  Future<CloudKeySetup> prepareKey(CloudForegroundConsent consent) =>
      _admit(consent, () async {
        final existing = await keys.existingKeyId();
        if (existing != null) {
          final key = await keys.revealWithFreshDeviceAuthentication(existing);
          try {
            return CloudKeySetup(
              keyId: existing,
              text: AndroidCloudKeyDisplay.text(key),
              created: false,
            );
          } finally {
            key.fillRange(0, key.length, 0);
          }
        }
        final keyId = cloudEncode(random.bytes(16));
        final key = await keys.createRootKey(keyId: keyId);
        try {
          return CloudKeySetup(
            keyId: keyId,
            text: AndroidCloudKeyDisplay.text(key),
            created: true,
          );
        } finally {
          key.fillRange(0, key.length, 0);
        }
      });

  /// Copy is its own fresh authentication after an explicit warning; the
  /// native bridge never returns the key text for this command.
  Future<void> copyKey(CloudForegroundConsent consent, String keyId) =>
      _admit(consent, () async {
        if (state.readConfiguration().generation < 0) {
          throw const CloudBackupFailure(CloudFailure.invalidData);
        }
        await keys.copyWithSeparateFreshAuthenticationAndWarning(keyId);
      });

  /// Durable activation: explicit schedule, acknowledged separate storage,
  /// fresh device authentication, secure device lock and the existing cloud
  /// key. Scheduler failure pauses the same generation and cancels its work.
  Future<void> activate(
    CloudForegroundConsent consent, {
    required String keyId,
    required CloudSchedule schedule,
    required bool unmeteredOnly,
    required bool separateStorageAcknowledged,
  }) => _admit(consent, () async {
    final account = this.account;
    if (account == null) {
      throw const CloudBackupFailure(CloudFailure.authorization);
    }
    await settings.activate(
      expectedGeneration: state.readConfiguration().generation,
      account: account,
      keyId: keyId,
      schedule: schedule,
      unmeteredOnly: unmeteredOnly,
      separateStorageAcknowledged: separateStorageAcknowledged,
      foregroundAuthorizationValid: () => foreground && consent.valid,
    );
  });

  /// Stop first invalidates the durable generation, then cancels native work.
  /// Cloud key and remote versions are never deleted.
  Future<void> stop(CloudForegroundConsent consent) =>
      _admit(consent, () async {
        await settings.stop(
          expectedGeneration: state.readConfiguration().generation,
        );
      });

  /// Immediate run under the same constraints; only an enabled configuration.
  Future<void> runNow(CloudForegroundConsent consent) =>
      _admit(consent, () async {
        await settings.enqueueNow(
          expectedGeneration: state.readConfiguration().generation,
        );
      });
}

/// Canonical display encoding shared by the journey and the adapter.
class AndroidCloudKeyDisplay {
  const AndroidCloudKeyDisplay._();

  static String text(Uint8List key) => cloudEncode(key);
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
