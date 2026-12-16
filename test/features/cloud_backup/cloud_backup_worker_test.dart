import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_transfer.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_worker.dart';
import 'package:planact/features/cloud_backup/application/cloud_retention_coordinator.dart';
import 'package:planact/features/cloud_backup/application/cloud_retry_coordinator.dart';
import 'package:planact/features/cloud_backup/data/cloud_envelope_codec.dart';
import 'package:planact/features/cloud_backup/data/private_cloud_staged_files.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_operational_state.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';

class Secrets implements CloudSecretStore {
  @override
  Future<Uint8List> createRootKey({required String keyId}) =>
      Future.value(Uint8List.fromList(List.filled(32, 7)));
  @override
  Future<Uint8List> loadForEncryption(String keyId) =>
      Future.value(Uint8List.fromList(List.filled(32, 7)));
  @override
  Future<Uint8List> revealWithFreshDeviceAuthentication(String keyId) =>
      Future.value(Uint8List.fromList(List.filled(32, 7)));
  @override
  Future<void> copyWithSeparateFreshAuthenticationAndWarning(String keyId) =>
      Future.value();
}

class RetentionDeletion {
  const RetentionDeletion({
    required this.account,
    required this.object,
    required this.owner,
    required this.configGeneration,
    required this.authorizingBackupId,
  });

  final CloudAccount account;
  final CloudRemoteObject object;
  final String owner;
  final int configGeneration;
  final String authorizingBackupId;
}

class WorkerProvider implements CloudBackupProvider {
  int uploads = 0;
  int publications = 0;
  final deleted = <CloudRemoteObject>[];
  final retentionDeletions = <RetentionDeletion>[];
  List<int> uploaded = [];
  CloudFailure? uploadFailure;
  @override
  CloudProvider get provider => CloudProvider.googleDrive;
  @override
  Future<CloudAccount?> connectPersonalAccount() async => null;
  @override
  Future<void> disconnect(CloudAccount account) async {}
  @override
  Future<CloudRemotePage> list(CloudAccount account, {String? pageRef}) async =>
      const CloudRemotePage([], null);
  @override
  Future<CloudRemoteObject> upload(
    CloudAccount account, {
    required String operationId,
    required CloudHeader header,
    required int length,
    required Stream<List<int>> bytes,
    required String owner,
    required int configGeneration,
    String? secureSessionRef,
  }) async {
    uploads++;
    if (uploadFailure != null) {
      throw CloudBackupFailure(uploadFailure!);
    }
    uploaded = await bytes.expand((chunk) => chunk).toList();
    return CloudRemoteObject(
      objectId: 'remote-$operationId',
      backupId: operationId,
      collectionId: header.collectionId,
      bytes: length,
    );
  }

  @override
  Stream<List<int>> download(CloudAccount account, CloudRemoteObject object) =>
      Stream.value(uploaded);
  @override
  Future<void> publishCompletion(
    CloudAccount account,
    CloudRemoteObject object, {
    required String owner,
    required int configGeneration,
    required String backupId,
  }) async => publications++;
  @override
  Future<void> deleteRetainedObject(
    CloudAccount account,
    CloudRemoteObject object, {
    required String owner,
    required int configGeneration,
    required String backupId,
  }) async {
    deleted.add(object);
    retentionDeletions.add(
      RetentionDeletion(
        account: account,
        object: object,
        owner: owner,
        configGeneration: configGeneration,
        authorizingBackupId: backupId,
      ),
    );
  }
}

class WorkerBoundary implements CloudDatabaseBoundary {
  bool busy = false;
  int generation = 5;
  @override
  Future<T> withSharedAdmission<T>(Future<T> Function(int) action) =>
      action(generation);
  @override
  Future<T> withExclusiveSnapshotBoundary<T>(
    Future<T> Function(int) action,
  ) async {
    if (busy) throw const CloudBackupFailure(CloudFailure.temporary);
    return action(generation);
  }

  @override
  Future<T> withForegroundRestoreBoundary<T>(Future<T> Function(int) action) =>
      throw const CloudBackupFailure(CloudFailure.incompatible);
}

class WorkerRetryScheduler implements CloudRetryScheduler {
  final queued = <CloudPendingRetry>[];
  @override
  Future<void> enqueueRetry(CloudPendingRetry retry) async => queued.add(retry);
}

class _FixedRandom implements CloudRandomSource {
  @override
  Uint8List bytes(int length) => Uint8List.fromList(List.filled(length, 8));
}

final preparedBackupId = cloudEncode(List.filled(16, 9));
final preparedAt = DateTime.utc(2026, 12, 5);

Future<void> prepareOperation(
  SqliteCloudOperationalState state,
  int generation,
  PrivateCloudStagedFiles files,
) async {
  final header = CloudHeader(
    backupId: preparedBackupId,
    collectionId: cloudEncode(List.filled(16, 2)),
    keyId: cloudEncode(List.filled(16, 3)),
    salt: cloudEncode(List.filled(32, 5)),
    nonce: cloudEncode(List.filled(12, 6)),
    schemaVersion: 22,
    appVersion: 'test',
    createdAt: preparedAt,
    payloadBytes: 3,
  );
  await state.reserve(header);
  state.begin(
    backupId: preparedBackupId,
    expectedGeneration: generation,
    owner: 'worker',
    now: preparedAt,
  );
  final bytes = Uint8List.fromList([7, 8, 9]);
  final reference = await files.writeEncrypted(bytes);
  state.markPrepared(
    backupId: preparedBackupId,
    generation: generation,
    owner: 'worker',
    now: preparedAt,
    wireBytes: bytes.length,
    sha256: crypto.sha256.convert(bytes).toString(),
    stagedFileRef: reference,
  );
}

Future<String> completeHistoricalOperation({
  required SqliteCloudOperationalState state,
  required int generation,
  required PrivateCloudStagedFiles files,
  required WorkerProvider provider,
  required int sequence,
  required DateTime now,
}) async {
  final backupId = cloudEncode(List.filled(16, sequence));
  final bytes = Uint8List.fromList([sequence]);
  final header = CloudHeader(
    backupId: backupId,
    collectionId: cloudEncode(List.filled(16, 2)),
    keyId: cloudEncode(List.filled(16, 3)),
    salt: cloudEncode(List.filled(32, sequence)),
    nonce: cloudEncode(List.filled(12, sequence)),
    schemaVersion: 22,
    appVersion: 'test',
    createdAt: now.subtract(Duration(days: 20 - sequence)),
    payloadBytes: bytes.length,
  );
  await state.reserve(header);
  state.begin(
    backupId: backupId,
    expectedGeneration: generation,
    owner: 'historical-worker',
    now: now,
  );
  final reference = await files.writeEncrypted(bytes);
  state.markPrepared(
    backupId: backupId,
    generation: generation,
    owner: 'historical-worker',
    now: now,
    wireBytes: bytes.length,
    sha256: crypto.sha256.convert(bytes).toString(),
    stagedFileRef: reference,
  );
  await CloudBackupTransfer(
    state: state,
    retries: state,
    files: files,
    provider: provider,
    clock: () => now,
  ).send(
    backupId: backupId,
    generation: generation,
    owner: 'historical-worker',
  );
  return backupId;
}

void main() {
  late Directory directory;
  late SqliteCloudOperationalState state;
  late WorkerBoundary boundary;
  late WorkerProvider provider;
  late PrivateCloudStagedFiles files;
  late WorkerRetryScheduler retryScheduler;
  late CloudBackupWorkerRun run;
  final now = DateTime.utc(2026, 12, 5);
  late DateTime currentTime;
  const account = CloudAccount(CloudProvider.googleDrive, 'account');

  setUp(() async {
    currentTime = now;
    directory = Directory.systemTemp.createTempSync('cloud-worker-');
    state = SqliteCloudOperationalState.open(
      file: File('${directory.path}/cloud.sqlite'),
      personalDatabase: File('${directory.path}/personal.sqlite'),
      installationId: cloudEncode(List.filled(16, 1)),
      clock: () => currentTime,
    );
    state.connect(account, expectedGeneration: 0);
    state.activate(
      expectedGeneration: state.readConfiguration().generation,
      account: account,
      collectionId: cloudEncode(List.filled(16, 2)),
      keyId: cloudEncode(List.filled(16, 3)),
      schedule: CloudSchedule.daily,
      unmeteredOnly: true,
      separateStorageAcknowledged: true,
      secureDeviceLock: true,
    );
    boundary = WorkerBoundary();
    provider = WorkerProvider();
    files = PrivateCloudStagedFiles(
      await Directory('${directory.path}/staging').create(recursive: true),
    );
    retryScheduler = WorkerRetryScheduler();
    run = CloudBackupWorkerRun(
      state: state,
      boundary: boundary,
      files: files,
      provider: provider,
      secrets: Secrets(),
      encryption: CloudEnvelopeCodec(
        validatorMaxPayloadBytes: 1024,
        registry: state,
      ),
      retries: state,
      retryScheduler: retryScheduler,
      clock: () => currentTime,
      random: _FixedRandom(),
      schemaVersion: 22,
      appVersion: 'test',
      maxPayloadBytes: 1024,
      createSnapshot: () async => Uint8List.fromList([1, 2, 3]),
      isCancelled: () => false,
      retention: CloudRetentionCoordinator(
        state: state,
        completions: state,
        provider: provider,
      ),
    );
  });
  tearDown(() {
    state.close();
    directory.deleteSync(recursive: true);
  });

  test('paused configuration completes without any work', () async {
    state.pause(expectedGeneration: state.readConfiguration().generation);
    expect(await run.run(), isFalse);
    expect(provider.uploads, 0);
    expect(state.activeBackupId(), isNull);
  });

  test(
    'fresh run prepares, transfers, verifies, completes and cleans up',
    () async {
      expect(await run.run(), isFalse);
      final generation = state.readConfiguration().generation;
      final completed = state.completedOperations(
        generation: generation,
        account: account,
        collectionId: cloudEncode(List.filled(16, 2)),
      );
      expect(completed, hasLength(1));
      final operation = state.operation(completed.single.backupId)!;
      expect(operation.stage, 'completed');
      expect(operation.owner, startsWith('worker'));
      expect(provider.uploads, 1);
      expect(provider.publications, 1);
      expect(provider.uploaded, isNotEmpty);
      expect(state.readConfiguration().lastSuccess, currentTime);
      expect(
        Directory('${directory.path}/staging').listSync(recursive: true),
        isEmpty,
      );
    },
  );

  test(
    'exclusive boundary denial defers the run without any operation',
    () async {
      boundary.busy = true;
      expect(await run.run(), isTrue);
      expect(state.activeBackupId(), isNull);
      expect(provider.uploads, 0);
    },
  );

  test(
    'due retry resumes the prepared operation from its recorded bytes',
    () async {
      final generation = state.readConfiguration().generation;
      await prepareOperation(state, generation, files);
      currentTime = now.add(const Duration(seconds: 30));
      expect(await run.run(), isFalse);
      expect(provider.uploads, 1);
      expect(state.operation(preparedBackupId)!.stage, 'completed');
    },
  );

  test(
    'resumed completion retains seven and authorizes deletion with itself',
    () async {
      final generation = state.readConfiguration().generation;
      final historicalBackupIds = <String>[];
      for (var sequence = 11; sequence <= 17; sequence++) {
        historicalBackupIds.add(
          await completeHistoricalOperation(
            state: state,
            generation: generation,
            files: files,
            provider: provider,
            sequence: sequence,
            now: now,
          ),
        );
      }
      await prepareOperation(state, generation, files);

      currentTime = now.add(const Duration(seconds: 30));
      expect(await run.run(), isFalse);

      expect(state.operation(preparedBackupId)!.stage, 'completed');
      expect(provider.retentionDeletions, hasLength(1));
      final deletion = provider.retentionDeletions.single;
      expect(deletion.account.provider, account.provider);
      expect(deletion.account.accountRef, account.accountRef);
      expect(deletion.object.backupId, historicalBackupIds.first);
      expect(deletion.object.objectId, 'remote-${historicalBackupIds.first}');
      expect(deletion.owner, 'worker');
      expect(deletion.configGeneration, generation);
      expect(deletion.authorizingBackupId, preparedBackupId);
    },
  );

  test(
    'pending retry before its due time never duplicates the transfer',
    () async {
      final generation = state.readConfiguration().generation;
      await prepareOperation(state, generation, files);
      state.saveRetry(
        backupId: state.activeBackupId()!,
        generation: generation,
        owner: 'worker',
        expectedRetries: 0,
        now: currentTime,
        dueAt: now.add(const Duration(hours: 1)),
      );
      expect(await run.run(), isFalse);
      expect(provider.uploads, 0);
    },
  );

  test('expired lease requires native takeover before resuming', () async {
    final generation = state.readConfiguration().generation;
    await prepareOperation(state, generation, files);
    currentTime = now.add(const Duration(minutes: 20));
    expect(await run.run(), isFalse);
    final operation = state.operation(preparedBackupId)!;
    expect(operation.owner, isNot('worker'));
    expect(operation.owner, startsWith('worker'));
    expect(provider.uploads, 1);
    expect(operation.stage, 'completed');
  });

  test(
    'operation beyond its lifetime is invalidated and replaced freshly',
    () async {
      final generation = state.readConfiguration().generation;
      await prepareOperation(state, generation, files);
      currentTime = now.add(const Duration(hours: 25));
      expect(await run.run(), isFalse);
      expect(state.operation(preparedBackupId)!.stage, 'invalidated');
      final completed = state.completedOperations(
        generation: generation,
        account: account,
        collectionId: cloudEncode(List.filled(16, 2)),
      );
      expect(completed, hasLength(1));
      expect(completed.single.backupId, isNot(preparedBackupId));
      expect(state.operation(completed.single.backupId)!.stage, 'completed');
    },
  );

  test(
    'temporary upload failure keeps durable retry intent without deferral',
    () async {
      provider.uploadFailure = CloudFailure.temporary;
      expect(await run.run(), isFalse);
      final id = state.activeBackupId()!;
      expect(state.operation(id)!.stage, 'prepared');
      expect(state.pendingRetry(id, currentTime), isNotNull);
      expect(retryScheduler.queued, hasLength(1));
    },
  );

  test('generation invalidation stops resuming foreign operations', () async {
    final generation = state.readConfiguration().generation;
    await prepareOperation(state, generation, files);
    state.pause(expectedGeneration: generation);
    expect(await run.run(), isFalse);
    expect(provider.uploads, 0);
    expect(state.activeBackupId(), isNull);
  });

  test('first success never deletes remote versions', () async {
    expect(await run.run(), isFalse);
    expect(provider.deleted, isEmpty);
  });

  test(
    'worker snapshot port and boundary keep restore out of the worker',
    () async {
      final port = WorkerSnapshotPort(
        boundary: boundary,
        createSnapshot: () async => Uint8List.fromList([1]),
        maxPayloadBytes: 1024,
        schemaVersion: 22,
      );
      expect(await port.createValidatedRedactedSnapshot(), [1]);
      await expectLater(
        port.validateCandidate(
          Uint8List.fromList([1, 2]),
          CloudHeader(
            backupId: cloudEncode(List.filled(16, 1)),
            collectionId: cloudEncode(List.filled(16, 2)),
            keyId: cloudEncode(List.filled(16, 3)),
            salt: cloudEncode(List.filled(32, 4)),
            nonce: cloudEncode(List.filled(12, 5)),
            schemaVersion: 23,
            appVersion: 'test',
            createdAt: now,
            payloadBytes: 2,
          ),
        ),
        throwsA(isA<CloudBackupFailure>()),
      );
      await expectLater(
        () => boundary.withForegroundRestoreBoundary((_) async => true),
        throwsA(isA<CloudBackupFailure>()),
      );
    },
  );
}
