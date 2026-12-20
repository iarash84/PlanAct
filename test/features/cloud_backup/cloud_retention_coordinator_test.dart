import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_transfer.dart';
import 'package:planact/features/cloud_backup/application/cloud_retention_coordinator.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_operational_state.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';
import 'package:sqlite3/sqlite3.dart';

import 'cloud_backup_transfer_test.dart' show Provider, Staging, id;

class RetentionProvider extends Provider {
  final deleted = <CloudRemoteObject>[];
  final accounts = <CloudAccount>[];
  void Function()? duringDelete;
  CloudFailure? deletionFailure;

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
    await super.upload(
      account,
      operationId: operationId,
      header: header,
      length: length,
      bytes: bytes,
      owner: owner,
      configGeneration: configGeneration,
    );
    return CloudRemoteObject(
      objectId: 'remote-$operationId',
      backupId: operationId,
      collectionId: header.collectionId,
      bytes: length,
    );
  }

  @override
  Future<void> deleteRetainedObject(
    CloudAccount account,
    CloudRemoteObject object, {
    required String owner,
    required int configGeneration,
    required String backupId,
  }) async {
    accounts.add(account);
    deleted.add(object);
    duringDelete?.call();
    if (deletionFailure != null) throw CloudBackupFailure(deletionFailure!);
  }

  @override
  Future<CloudRemotePage> list(CloudAccount account, {String? pageRef}) =>
      throw StateError('Retention must never list');
}

void main() {
  late Directory directory;
  late SqliteCloudOperationalState state;
  late RetentionProvider provider;
  final now = DateTime.utc(2026, 12, 5);
  const account = CloudAccount(CloudProvider.googleDrive, 'account');

  SqliteCloudOperationalState open() => SqliteCloudOperationalState.open(
    file: File('${directory.path}/cloud.sqlite'),
    personalDatabase: File('${directory.path}/personal.sqlite'),
    installationId: id(1),
    clock: () => now,
  );

  void activate(int collection, {CloudAccount destination = account}) {
    state.connect(
      destination,
      expectedGeneration: state.readConfiguration().generation,
    );
    state.activate(
      expectedGeneration: state.readConfiguration().generation,
      account: destination,
      collectionId: id(collection),
      keyId: id(3),
      schedule: CloudSchedule.daily,
      unmeteredOnly: true,
      separateStorageAcknowledged: true,
      secureDeviceLock: true,
    );
  }

  Future<void> backup(
    int n, {
    bool complete = true,
    bool verified = false,
  }) async {
    final config = state.readConfiguration();
    await state.reserve(
      CloudHeader(
        backupId: id(n),
        collectionId: config.collectionId!,
        keyId: id(3),
        salt: cloudEncode(List.filled(32, n)),
        nonce: cloudEncode(List.filled(12, n)),
        schemaVersion: 22,
        appVersion: 'test',
        createdAt: now.add(Duration(seconds: n)),
        payloadBytes: 1,
      ),
    );
    state.begin(
      backupId: id(n),
      expectedGeneration: config.generation,
      owner: 'worker',
      now: now,
    );
    final files = Staging();
    state.markPrepared(
      backupId: id(n),
      generation: config.generation,
      owner: 'worker',
      now: now,
      wireBytes: 3,
      sha256: crypto.sha256.convert(files.bytes).toString(),
      stagedFileRef: 'stage',
    );
    if (complete) {
      await CloudBackupTransfer(
        state: state,
        retries: state,
        files: files,
        provider: provider,
        clock: () => now,
      ).send(backupId: id(n), generation: config.generation, owner: 'worker');
    } else if (verified) {
      await state.verifyRemoteBytes(
        backupId: id(n),
        generation: config.generation,
        owner: 'worker',
        now: now,
        remoteObjectId: 'unpublished',
        bytes: Stream.value(files.bytes),
      );
    }
  }

  Future<CloudRetentionResult> retain({
    int newest = 19,
    bool Function()? cancelled,
  }) {
    final config = state.readConfiguration();
    return CloudRetentionCoordinator(
      state: state,
      completions: state,
      provider: provider,
    ).afterCompletion(
      backupId: id(newest),
      generation: config.generation,
      owner: 'worker',
      account: account,
      collectionId: config.collectionId!,
      isCancelled: cancelled,
    );
  }

  setUp(() {
    directory = Directory.systemTemp.createTempSync('cloud-retention-');
    state = open();
    provider = RetentionProvider();
    activate(2);
  });
  tearDown(() {
    state.close();
    directory.deleteSync(recursive: true);
  });

  test(
    'real transfer completions survive reopen; keep seven, ignore cache',
    () async {
      for (var n = 10; n < 20; n++) {
        await backup(n);
      }
      state.cacheObjects(
        account,
        [
          CloudRemoteObject(
            objectId: 'foreign',
            backupId: id(50),
            collectionId: id(2),
            bytes: 3,
          ),
        ],
        expectedGeneration: state.readConfiguration().generation,
        observedAt: now,
      );
      state.close();
      state = open();
      final result = await retain();
      expect(result.warning, isNull);
      expect(provider.deleted.map((o) => o.backupId).toSet(), {
        id(10),
        id(11),
        id(12),
      });
      expect(
        provider.deleted.every(
          (o) =>
              o.collectionId == id(2) &&
              o.bytes == 3 &&
              o.objectId == 'remote-${o.backupId}',
        ),
        true,
      );
      expect(
        provider.accounts.every(
          (a) =>
              a.accountRef == account.accountRef &&
              a.provider == account.provider,
        ),
        true,
      );
      expect(state.operation(id(19))!.stage, 'completed');
    },
  );

  test(
    'prepared or verified-but-unpublished backup cannot authorize deletion',
    () async {
      for (var n = 10; n < 19; n++) {
        await backup(n);
      }
      await backup(19, complete: false);
      expect((await retain()).stopped, true);
      await state.verifyRemoteBytes(
        backupId: id(19),
        generation: state.readConfiguration().generation,
        owner: 'worker',
        now: now,
        remoteObjectId: 'unpublished',
        bytes: Stream.value([1, 2, 3]),
      );
      expect((await retain()).stopped, true);
      expect(provider.deleted, isEmpty);
    },
  );

  test(
    'old generation, destination, collection and foreign cache are excluded',
    () async {
      for (var n = 10; n < 20; n++) {
        await backup(n);
      }
      final oldGeneration = state.readConfiguration().generation;
      activate(
        4,
        destination: const CloudAccount(
          CloudProvider.googleDrive,
          'new-account',
        ),
      );
      expect(
        () => state.completedOperations(
          generation: oldGeneration,
          account: account,
          collectionId: id(2),
        ),
        throwsA(isA<CloudBackupFailure>()),
      );
      final config = state.readConfiguration();
      expect(
        state.completedOperations(
          generation: config.generation,
          account: const CloudAccount(CloudProvider.googleDrive, 'new-account'),
          collectionId: id(4),
        ),
        isEmpty,
      );
      expect((await retain()).warning, CloudFailure.stale);
      expect(provider.deleted, isEmpty);
    },
  );

  test('seven completions need no deletion', () async {
    for (var n = 13; n < 20; n++) {
      await backup(n);
    }
    expect((await retain()).warning, isNull);
    expect(provider.deleted, isEmpty);
  });

  test(
    'account replacement during failed deletion stops further calls',
    () async {
      for (var n = 10; n < 20; n++) {
        await backup(n);
      }
      provider.deletionFailure = CloudFailure.temporary;
      provider.duringDelete = () => state.connect(
        const CloudAccount(CloudProvider.googleDrive, 'replacement'),
        expectedGeneration: state.readConfiguration().generation,
      );
      final result = await retain();
      expect(result.warning, CloudFailure.stale);
      expect(result.stopped, true);
      expect(provider.deleted, hasLength(1));
      expect(state.operation(id(19))!.stage, 'completed');
    },
  );

  test('pause during delete stops after the in-flight call', () async {
    for (var n = 10; n < 20; n++) {
      await backup(n);
    }
    provider.duringDelete = () =>
        state.pause(expectedGeneration: state.readConfiguration().generation);
    final result = await retain();
    expect(result.warning, CloudFailure.stale);
    expect(result.stopped, true);
    expect(provider.deleted, hasLength(1));
  });

  test('cancellation before and during deletion stops further calls', () async {
    for (var n = 10; n < 20; n++) {
      await backup(n);
    }
    var cancelled = true;
    expect(
      (await retain(cancelled: () => cancelled)).warning,
      CloudFailure.cancelled,
    );
    expect(provider.deleted, isEmpty);
    cancelled = false;
    provider.duringDelete = () => cancelled = true;
    expect(
      (await retain(cancelled: () => cancelled)).warning,
      CloudFailure.cancelled,
    );
    expect(provider.deleted, hasLength(1));
  });

  test('deletion failure warns without changing successful backup', () async {
    for (var n = 10; n < 20; n++) {
      await backup(n);
    }
    provider.deletionFailure = CloudFailure.temporary;
    final result = await retain();
    expect(result.warning, CloudFailure.temporary);
    expect(result.stopped, false);
    expect(provider.deleted, hasLength(3));
    expect(state.operation(id(19))!.stage, 'completed');
    expect(state.readConfiguration().lastSuccess, now);
  });

  test(
    'provider cancellation stops; malformed completion fails closed',
    () async {
      for (var n = 10; n < 20; n++) {
        await backup(n);
      }
      provider.deletionFailure = CloudFailure.cancelled;
      expect((await retain()).stopped, true);
      expect(provider.deleted, hasLength(1));
      provider.deleted.clear();
      final db = sqlite3.open('${directory.path}/cloud.sqlite');
      db.execute(
        'UPDATE operations SET remote_object_id=NULL WHERE backup_id=?',
        [id(10)],
      );
      db.close();
      expect((await retain()).warning, CloudFailure.corruptState);
      expect(provider.deleted, isEmpty);
    },
  );
}
