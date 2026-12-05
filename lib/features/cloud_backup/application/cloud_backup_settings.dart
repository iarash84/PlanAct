import 'cloud_backup_contracts.dart';
import 'cloud_operational_state.dart';
import '../domain/cloud_format.dart';

/// Must require a fresh device authentication and reject lifecycle changes.
abstract interface class CloudActivationSecurity {
  Future<bool> authenticateActivation();
  Future<bool> hasSecureDeviceLock();
}

/// Consent commands; caller serializes mutations through native job admission.
/// Provider connection alone never calls activate. No key is created here:
/// initial key delivery/acknowledgement belongs to the protected setup journey.
class CloudBackupSettings {
  const CloudBackupSettings({
    required this.state,
    required this.scheduler,
    required this.secrets,
    required this.security,
    required this.random,
  });

  final CloudOperationalState state;
  final CloudWorkScheduler scheduler;
  final CloudSecretStore secrets;
  final CloudActivationSecurity security;
  final CloudRandomSource random;

  void _generation(int expected) {
    if (state.readConfiguration().generation != expected) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
  }

  Future<void> activate({
    required int expectedGeneration,
    required CloudAccount account,
    required String keyId,
    required CloudSchedule? schedule,
    required bool unmeteredOnly,
    required bool separateStorageAcknowledged,
    required bool Function() foregroundAuthorizationValid,
  }) async {
    _generation(expectedGeneration);
    if (schedule == null || !separateStorageAcknowledged) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    void check() {
      _generation(expectedGeneration);
      if (!foregroundAuthorizationValid()) {
        throw const CloudBackupFailure(CloudFailure.stale);
      }
    }

    check();
    if (!await security.authenticateActivation()) {
      throw const CloudBackupFailure(CloudFailure.cancelled);
    }
    check();
    if (!await security.hasSecureDeviceLock()) {
      throw const CloudBackupFailure(CloudFailure.deviceLocked);
    }
    check();
    final key = await secrets.loadForEncryption(keyId);
    try {
      check();
      if (key.length != 32) {
        throw const CloudBackupFailure(CloudFailure.keyMissing);
      }
    } finally {
      key.fillRange(0, key.length, 0);
    }
    final collection = random.bytes(16);
    if (collection.length != 16) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    state.activate(
      expectedGeneration: expectedGeneration,
      account: account,
      collectionId: cloudEncode(collection),
      keyId: keyId,
      schedule: schedule,
      unmeteredOnly: unmeteredOnly,
      separateStorageAcknowledged: true,
      secureDeviceLock: true,
    );
    final generation = state.readConfiguration().generation;
    try {
      await scheduler.cancelAll();
      _generation(generation);
      await scheduler.schedule(
        generation: generation,
        schedule: schedule,
        unmeteredOnly: unmeteredOnly,
      );
      _generation(generation);
      await scheduler.enqueueNow(
        generation: generation,
        unmeteredOnly: unmeteredOnly,
      );
      _generation(generation);
    } catch (_) {
      // Do not pause a newer command's consent or cancel its jobs. Native
      // scheduling uses generation-specific ownership and shared admission.
      if (state.readConfiguration().generation == generation) {
        state.pause(expectedGeneration: generation);
        try {
          await scheduler.cancelAll();
        } catch (_) {
          // Durable generation invalidation already rejects surviving workers.
        }
      }
      rethrow;
    }
  }

  Future<void> stop({required int expectedGeneration}) async {
    state.pause(expectedGeneration: expectedGeneration);
    await scheduler.cancelAll();
  }

  Future<void> enqueueNow({required int expectedGeneration}) async {
    _generation(expectedGeneration);
    final configuration = state.readConfiguration();
    if (!configuration.enabled) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
    if (!await security.hasSecureDeviceLock()) {
      _generation(expectedGeneration);
      state.pause(expectedGeneration: expectedGeneration);
      await scheduler.cancelAll();
      throw const CloudBackupFailure(CloudFailure.deviceLocked);
    }
    _generation(expectedGeneration);
    await scheduler.enqueueNow(
      generation: expectedGeneration,
      unmeteredOnly: configuration.unmeteredOnly,
    );
    _generation(expectedGeneration);
  }
}
