import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

import 'cloud_backup_contracts.dart';
import 'cloud_backup_transfer.dart';
import 'cloud_operational_state.dart';

abstract interface class CloudPreparationFiles implements CloudStagedFiles {
  /// Returns only after the encrypted bytes have been flushed locally.
  Future<String> writeEncrypted(Uint8List wire);
}

/// The snapshot port owns the short native exclusive boundary. Encryption and
/// private staging happen afterwards, without personal database admission.
/// Caller must hold native cloud-job admission across preparation/transfer.
class CloudBackupPreparation {
  CloudBackupPreparation({
    required this.state,
    required this.snapshots,
    required this.secrets,
    required this.encryption,
    required this.files,
    required this.schemaVersion,
    required this.appVersion,
    DateTime Function()? clock,
  }) : clock = clock ?? (() => DateTime.now().toUtc());

  final CloudOperationalState state;
  final CloudSnapshotPort snapshots;
  final CloudSecretStore secrets;
  final CloudPackageEncryption encryption;
  final CloudPreparationFiles files;
  final int schemaVersion;
  final String appVersion;
  final DateTime Function() clock;

  Future<CloudOperation> prepare({
    required int generation,
    required String owner,
  }) async {
    CloudConfiguration check() {
      final current = state.readConfiguration();
      if (!current.enabled ||
          current.generation != generation ||
          current.collectionId == null ||
          current.keyId == null) {
        throw const CloudBackupFailure(CloudFailure.stale);
      }
      return current;
    }

    final configuration = check();
    Uint8List? root;
    Uint8List? plaintext;
    String? stagedReference;
    var prepared = false;
    try {
      root = await secrets.loadForEncryption(configuration.keyId!);
      check();
      plaintext = await snapshots.createValidatedRedactedSnapshot();
      if (plaintext.isEmpty || plaintext.length > snapshots.maxPayloadBytes) {
        throw const CloudBackupFailure(CloudFailure.invalidData);
      }
      check();
      final package = await encryption.encryptPackage(
        plaintext: plaintext,
        rootKey: root,
        collectionId: configuration.collectionId!,
        keyId: configuration.keyId!,
        schemaVersion: schemaVersion,
        appVersion: appVersion,
        createdAt: clock(),
      );
      check();
      state.begin(
        backupId: package.header.backupId,
        expectedGeneration: generation,
        owner: owner,
        now: clock(),
      );
      await encryption.verifyPreparedPackage(package, root, plaintext);
      await snapshots.validateCandidate(plaintext, package.header);
      check();
      stagedReference = await files.writeEncrypted(package.wire);
      check();
      state.markPrepared(
        backupId: package.header.backupId,
        generation: generation,
        owner: owner,
        now: clock(),
        wireBytes: package.wire.length,
        sha256: crypto.sha256.convert(package.wire).toString(),
        stagedFileRef: stagedReference,
      );
      prepared = true;
      return state.operation(package.header.backupId)!;
    } finally {
      // Best effort only; managed-runtime copies cannot be guaranteed erased.
      root?.fillRange(0, root.length, 0);
      plaintext?.fillRange(0, plaintext.length, 0);
      if (!prepared && stagedReference != null) {
        await files.delete(stagedReference);
      }
    }
  }
}
