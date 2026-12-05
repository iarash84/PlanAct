import 'dart:typed_data';

import '../domain/cloud_format.dart';
import 'cloud_backup_contracts.dart';
import 'cloud_operational_state.dart';

/// Download/authentication/confirmation never hold personal DB admission.
/// The foreground host must invalidate confirmation on background/navigation.
class CloudBackupRestore {
  const CloudBackupRestore({
    required this.state,
    required this.provider,
    required this.decryption,
    required this.snapshots,
    required this.boundary,
    required this.restore,
    required this.scheduler,
  });

  final CloudOperationalState state;
  final CloudBackupProvider provider;
  final CloudPackageDecryption decryption;
  final CloudSnapshotPort snapshots;
  final CloudDatabaseBoundary boundary;
  final CloudRestorePort restore;
  final CloudWorkScheduler scheduler;

  Future<bool> restoreSelected({
    required CloudAccount account,
    required CloudRemoteObject object,
    required Uint8List recoveryKey,
    required Future<bool> Function(CloudHeader header) confirmReplacement,
    required bool Function() foregroundAuthorizationValid,
  }) async {
    final generation = state.readConfiguration().generation;
    void check() {
      if (!foregroundAuthorizationValid() ||
          state.readConfiguration().generation != generation ||
          provider.provider != account.provider ||
          !state.connectedAccounts().any(
            (connected) =>
                connected.provider == account.provider &&
                connected.accountRef == account.accountRef,
          )) {
        throw const CloudBackupFailure(CloudFailure.stale);
      }
    }

    check();
    if (recoveryKey.length != 32 ||
        object.bytes <= 0 ||
        object.bytes > cloudWireLimit) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    // Compare the personal generation captured before network/confirmation with
    // admission after confirmation: another restore must require a fresh review.
    final databaseGeneration = await boundary.withSharedAdmission(
      (value) async => value,
    );
    final key = Uint8List.fromList(recoveryKey);
    CloudDecryptedCandidate? candidate;
    try {
      final builder = BytesBuilder(copy: false);
      var length = 0;
      await for (final chunk in provider.download(account, object)) {
        check();
        length += chunk.length;
        if (length > object.bytes || length > cloudWireLimit) {
          throw const CloudBackupFailure(CloudFailure.invalidData);
        }
        builder.add(chunk);
      }
      if (length != object.bytes) {
        throw const CloudBackupFailure(CloudFailure.invalidData);
      }
      candidate = await decryption.decrypt(builder.takeBytes(), key);
      check();
      final header = candidate.header;
      if (header.backupId != object.backupId ||
          header.collectionId != object.collectionId ||
          candidate.plaintext.length != header.payloadBytes ||
          candidate.plaintext.length > snapshots.maxPayloadBytes) {
        throw const CloudBackupFailure(CloudFailure.invalidData);
      }
      await snapshots.validateCandidate(candidate.plaintext, header);
      check();
      if (!await confirmReplacement(header)) return false;
      check();
      final validated = candidate.plaintext;
      await boundary.withForegroundRestoreBoundary((currentGeneration) async {
        check();
        if (currentGeneration != databaseGeneration) {
          throw const CloudBackupFailure(CloudFailure.stale);
        }
        // Durable invalidation precedes replacement. A failed restore remains
        // paused; resumed sending requires explicit consent/new collection.
        state.invalidateAfterRestore(expectedGeneration: generation);
        final pausedGeneration = state.readConfiguration().generation;
        await scheduler.cancelAll();
        // Cancellation is asynchronous: foreground authorization or consent
        // may change while native work is being cancelled. Never use the
        // earlier confirmation after that boundary without checking again.
        final paused = state.readConfiguration();
        if (!foregroundAuthorizationValid() ||
            paused.generation != pausedGeneration ||
            paused.enabled) {
          throw const CloudBackupFailure(CloudFailure.stale);
        }
        await restore.replaceValidated(validated);
      });
      return true;
    } finally {
      key.fillRange(0, key.length, 0);
      candidate?.plaintext.fillRange(0, candidate.plaintext.length, 0);
    }
  }
}
