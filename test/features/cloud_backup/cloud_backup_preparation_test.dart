import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_preparation.dart';
import 'package:planact/features/cloud_backup/data/cloud_envelope_codec.dart';
import 'package:planact/features/cloud_backup/data/private_cloud_staged_files.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_operational_state.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';

String id(int n) => cloudEncode(List.filled(16, n));

class Secrets implements CloudSecretStore {
  @override
  Future<Uint8List> loadForEncryption(String keyId) async =>
      Uint8List.fromList(List.filled(32, 7));
  @override
  Future<Uint8List> createRootKey({required String keyId}) =>
      throw UnimplementedError();
  @override
  Future<Uint8List> revealWithFreshDeviceAuthentication(String keyId) =>
      throw UnimplementedError();
  @override
  Future<void> copyWithSeparateFreshAuthenticationAndWarning(String keyId) =>
      throw UnimplementedError();
}

class Snapshot implements CloudSnapshotPort {
  void Function()? duringSnapshot;
  bool reject = false;
  int validations = 0;
  @override
  int get maxPayloadBytes => 1024;
  @override
  Future<Uint8List> createValidatedRedactedSnapshot() async {
    duringSnapshot?.call();
    return Uint8List.fromList([1, 2, 3]);
  }

  @override
  Future<void> validateCandidate(
    Uint8List plaintext,
    CloudHeader header,
  ) async {
    validations++;
    if (reject) throw const CloudBackupFailure(CloudFailure.invalidData);
  }
}

void main() {
  late Directory directory;
  late Directory staging;
  late SqliteCloudOperationalState state;
  late PrivateCloudStagedFiles files;
  late CloudEnvelopeCodec codec;
  late Snapshot snapshot;
  late CloudBackupPreparation preparation;
  late int generation;
  final now = DateTime.utc(2026, 12, 5);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cloud-preparation-');
    staging = await Directory('${directory.path}/staging').create();
    state = SqliteCloudOperationalState.open(
      file: File('${directory.path}/cloud.sqlite'),
      personalDatabase: File('${directory.path}/personal.sqlite'),
      installationId: id(1),
      clock: () => now,
    );
    const account = CloudAccount(CloudProvider.googleDrive, 'account');
    state.connect(account, expectedGeneration: 0);
    state.activate(
      expectedGeneration: state.readConfiguration().generation,
      account: account,
      collectionId: id(2),
      keyId: id(3),
      schedule: CloudSchedule.daily,
      unmeteredOnly: true,
      separateStorageAcknowledged: true,
      secureDeviceLock: true,
    );
    generation = state.readConfiguration().generation;
    files = PrivateCloudStagedFiles(staging);
    codec = CloudEnvelopeCodec(validatorMaxPayloadBytes: 1024, registry: state);
    snapshot = Snapshot();
    preparation = CloudBackupPreparation(
      state: state,
      snapshots: snapshot,
      secrets: Secrets(),
      encryption: codec,
      files: files,
      schemaVersion: 22,
      appVersion: '0.3.1',
      clock: () => now,
    );
  });

  tearDown(() async {
    state.close();
    await directory.delete(recursive: true);
  });

  test(
    'prepared ciphertext survives reopen with exact metadata and payload',
    () async {
      final operation = await preparation.prepare(
        generation: generation,
        owner: 'worker',
      );
      expect(operation.stage, 'prepared');
      expect(snapshot.validations, 1);
      final reopened = PrivateCloudStagedFiles(Directory(staging.path));
      final wire = Uint8List.fromList(
        await reopened.read(operation.stagedFileRef!).expand((c) => c).toList(),
      );
      expect(wire.length, operation.wireBytes);
      expect(crypto.sha256.convert(wire).toString(), operation.sha256);
      final candidate = await codec.decrypt(
        wire,
        await Secrets().loadForEncryption(id(3)),
      );
      expect(candidate.plaintext, [1, 2, 3]);
      expect(candidate.header.backupId, operation.backupId);
      await reopened.delete(operation.stagedFileRef!);
      expect(await staging.list().toList(), isEmpty);
    },
  );

  test('browsing another provider does not pause the active destination', () {
    const other = CloudAccount(CloudProvider.oneDrive, 'browsing');
    state.connect(other, expectedGeneration: generation);
    expect(state.readConfiguration().enabled, isTrue);
    expect(state.readConfiguration().generation, generation);
    state.disconnect(CloudProvider.oneDrive, expectedGeneration: generation);
    expect(state.readConfiguration().enabled, isTrue);
    expect(state.readConfiguration().generation, generation);
  });

  test('replacing the active provider account invalidates sending', () {
    state.connect(
      const CloudAccount(CloudProvider.googleDrive, 'replacement'),
      expectedGeneration: generation,
    );
    expect(state.readConfiguration().enabled, isFalse);
    expect(state.readConfiguration().generation, generation + 1);
  });

  test('pause during snapshot prevents any staged file', () async {
    snapshot.duringSnapshot = () => state.pause(expectedGeneration: generation);
    await expectLater(
      preparation.prepare(generation: generation, owner: 'worker'),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(await staging.list().toList(), isEmpty);
  });

  test('strict candidate rejection never creates staged ciphertext', () async {
    snapshot.reject = true;
    await expectLater(
      preparation.prepare(generation: generation, owner: 'worker'),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(await staging.list().toList(), isEmpty);
  });

  test(
    'staged references reject traversal and preserve unrelated files',
    () async {
      final unrelated = File('${directory.path}/keep');
      await unrelated.writeAsString('keep');
      await expectLater(
        files.delete('../keep'),
        throwsA(isA<CloudBackupFailure>()),
      );
      await expectLater(
        files.read('../keep').drain<void>(),
        throwsA(isA<CloudBackupFailure>()),
      );
      expect(await unrelated.readAsString(), 'keep');
    },
  );

  test(
    'independent writes never overwrite an existing staged package',
    () async {
      final first = await files.writeEncrypted(Uint8List.fromList([1]));
      final second = await files.writeEncrypted(Uint8List.fromList([2]));
      expect(first, isNot(second));
      expect(await files.read(first).expand((c) => c).toList(), [1]);
      expect(await files.read(second).expand((c) => c).toList(), [2]);
    },
  );

  test(
    'self-check rejects an authenticated package with wrong expected payload',
    () async {
      final package = await codec.encryptPackage(
        plaintext: Uint8List.fromList([1]),
        rootKey: await Secrets().loadForEncryption(id(3)),
        collectionId: id(2),
        keyId: id(3),
        schemaVersion: 22,
        appVersion: '0.3.1',
        createdAt: now,
      );
      await expectLater(
        codec.verifyPreparedPackage(
          package,
          await Secrets().loadForEncryption(id(3)),
          Uint8List.fromList([2]),
        ),
        throwsA(isA<CloudFormatException>()),
      );
    },
  );
}
