import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_transfer.dart';
import 'package:planact/features/cloud_backup/application/cloud_retry_coordinator.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_operational_state.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';

String id(int n) => cloudEncode(List.filled(16, n));

class Staging implements CloudStagedFiles {
  List<int> bytes = [1, 2, 3];
  bool deleted = false;
  bool failDelete = false;
  @override
  Stream<List<int>> read(String reference) => Stream.value(bytes);
  @override
  Future<void> delete(String reference) async {
    if (failDelete) throw const FileSystemException('synthetic');
    deleted = true;
  }
}

class Provider implements CloudBackupProvider {
  int uploads = 0;
  int publications = 0;
  bool failPublish = false;
  bool corrupt = false;
  void Function()? duringUpload;
  List<int> uploaded = [];
  String? owner;
  int? configGeneration;
  @override
  CloudProvider get provider => CloudProvider.googleDrive;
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
    this.owner = owner;
    this.configGeneration = configGeneration;
    uploaded = await bytes.expand((chunk) => chunk).toList();
    duringUpload?.call();
    return CloudRemoteObject(
      objectId: 'remote',
      backupId: header.backupId,
      collectionId: header.collectionId,
      bytes: length,
    );
  }

  @override
  Stream<List<int>> download(CloudAccount account, CloudRemoteObject object) =>
      Stream.value(corrupt ? [9] : uploaded);
  @override
  Future<void> publishCompletion(
    CloudAccount account,
    CloudRemoteObject object, {
    required String owner,
    required int configGeneration,
    required String backupId,
  }) async {
    publications++;
    if (failPublish) throw const CloudBackupFailure(CloudFailure.temporary);
  }

  @override
  Future<CloudAccount?> connectPersonalAccount() async => null;
  @override
  Future<void> disconnect(CloudAccount account) async {}
  @override
  Future<CloudRemotePage> list(CloudAccount account, {String? pageRef}) async =>
      const CloudRemotePage([], null);
  @override
  Future<void> deleteRetainedObject(
    CloudAccount account,
    CloudRemoteObject object, {
    required String owner,
    required int configGeneration,
    required String backupId,
  }) async {}
}

class RetryScheduler implements CloudRetryScheduler {
  final queued = <CloudPendingRetry>[];
  @override
  Future<void> enqueueRetry(CloudPendingRetry retry) async => queued.add(retry);
}

void main() {
  late Directory directory;
  late SqliteCloudOperationalState state;
  late Staging files;
  late Provider provider;
  late CloudBackupTransfer transfer;
  late int generation;
  final now = DateTime.utc(2026, 12, 5);
  late DateTime currentTime;

  setUp(() async {
    currentTime = now;
    directory = Directory.systemTemp.createTempSync('cloud-transfer-');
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
    final header = CloudHeader(
      backupId: id(4),
      collectionId: id(2),
      keyId: id(3),
      salt: cloudEncode(List.filled(32, 5)),
      nonce: cloudEncode(List.filled(12, 6)),
      schemaVersion: 22,
      appVersion: 'test',
      createdAt: now,
      payloadBytes: 1,
    );
    await state.reserve(header);
    state.begin(
      backupId: id(4),
      expectedGeneration: generation,
      owner: 'worker',
      now: now,
    );
    files = Staging();
    state.markPrepared(
      backupId: id(4),
      generation: generation,
      owner: 'worker',
      now: now,
      wireBytes: 3,
      sha256: crypto.sha256.convert(files.bytes).toString(),
      stagedFileRef: 'stage',
    );
    provider = Provider();
    transfer = CloudBackupTransfer(
      state: state,
      retries: state,
      files: files,
      provider: provider,
      clock: () => currentTime,
    );
  });
  tearDown(() {
    state.close();
    directory.deleteSync(recursive: true);
  });
  Future<CloudTransferResult> send() =>
      transfer.send(backupId: id(4), generation: generation, owner: 'worker');

  test('durable provider wait blocks transfer until exact due time', () async {
    final due = now.add(const Duration(seconds: 30));
    state.saveRetry(
      backupId: id(4),
      generation: generation,
      owner: 'worker',
      expectedRetries: 0,
      now: now,
      dueAt: due,
    );
    currentTime = due.subtract(const Duration(milliseconds: 1));
    await expectLater(send(), throwsA(isA<CloudBackupFailure>()));
    expect(provider.uploads, 0);
    expect(provider.publications, 0);
    currentTime = due;
    await send();
    expect(provider.uploads, 1);
    expect(state.operation(id(4))!.stage, 'completed');
  });
  test('full verification precedes publication and durable success', () async {
    final result = await send();
    expect(provider.uploaded, [1, 2, 3]);
    expect(provider.publications, 1);
    expect(state.operation(id(4))!.stage, 'completed');
    expect(state.readConfiguration().lastSuccess, now);
    expect(files.deleted, true);
    expect(result.cleanupPending, false);
  });
  test(
    'transfer failure persists retry and reuses verified bytes at due time',
    () async {
      final scheduler = RetryScheduler();
      transfer = CloudBackupTransfer(
        state: state,
        retries: state,
        files: files,
        provider: provider,
        clock: () => currentTime,
        retryCoordinator: CloudRetryCoordinator(
          operations: state,
          retries: state,
          scheduler: scheduler,
        ),
      );
      provider.failPublish = true;
      await expectLater(send(), throwsA(isA<CloudBackupFailure>()));
      expect(state.retryCount(id(4)), 1);
      expect(
        scheduler.queued.single.dueAt,
        now.add(const Duration(seconds: 30)),
      );
      provider.failPublish = false;
      await expectLater(send(), throwsA(isA<CloudBackupFailure>()));
      expect(state.retryCount(id(4)), 1);
      currentTime = scheduler.queued.single.dueAt;
      await send();
      expect(provider.uploads, 1);
      expect(state.operation(id(4))!.stage, 'completed');
      expect(state.pendingRetry(id(4), currentTime), isNull);
    },
  );
  test('changed staging never uploads', () async {
    files.bytes = [1, 2, 4];
    await expectLater(send(), throwsA(isA<CloudBackupFailure>()));
    expect(provider.uploads, 0);
    expect(state.readConfiguration().lastSuccess, null);
  });
  test('incomplete redownload never publishes', () async {
    provider.corrupt = true;
    await expectLater(send(), throwsA(isA<CloudBackupFailure>()));
    expect(provider.publications, 0);
    expect(files.deleted, false);
  });
  test('pause during upload blocks publication', () async {
    provider.duringUpload = () => state.pause(expectedGeneration: generation);
    await expectLater(send(), throwsA(isA<CloudBackupFailure>()));
    expect(provider.publications, 0);
    expect(state.readConfiguration().lastSuccess, null);
  });
  test(
    'publication retry reuses verified remote object without uploading',
    () async {
      provider.failPublish = true;
      await expectLater(send(), throwsA(isA<CloudBackupFailure>()));
      expect(state.operation(id(4))!.stage, 'verified');
      provider.failPublish = false;
      await send();
      expect(provider.uploads, 1);
      expect(provider.publications, 2);
      expect(state.operation(id(4))!.stage, 'completed');
    },
  );
  test('cleanup error is separate from committed success', () async {
    files.failDelete = true;
    expect((await send()).cleanupPending, true);
    expect(state.operation(id(4))!.stage, 'completed');
  });
}
