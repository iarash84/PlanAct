import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/application/cloud_retry_coordinator.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_operational_state.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';

String id(int value) => cloudEncode(List.filled(16, value));

class Scheduler implements CloudRetryScheduler {
  bool fail = false;
  final queued = <CloudPendingRetry>[];
  @override
  Future<void> enqueueRetry(CloudPendingRetry retry) async {
    if (fail) throw StateError('scheduler unavailable');
    queued.add(retry);
  }
}

void main() {
  late Directory dir;
  late SqliteCloudOperationalState state;
  late Scheduler scheduler;
  late int generation;
  final now = DateTime.utc(2026, 12, 5);
  SqliteCloudOperationalState open() => SqliteCloudOperationalState.open(
    file: File('${dir.path}/cloud.sqlite'),
    personalDatabase: File('${dir.path}/personal.sqlite'),
    installationId: id(1),
    clock: () => now,
  );
  CloudRetryCoordinator coordinator() => CloudRetryCoordinator(
    operations: state,
    retries: state,
    scheduler: scheduler,
  );
  Future<void> failed() => coordinator().failed(
    backupId: id(4),
    generation: generation,
    owner: 'worker',
    failure: const CloudBackupFailure(CloudFailure.temporary),
    now: now,
  );
  setUp(() async {
    dir = Directory.systemTemp.createTempSync('cloud-retry-');
    state = open();
    scheduler = Scheduler();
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
    await state.reserve(
      CloudHeader(
        backupId: id(4),
        collectionId: id(2),
        keyId: id(3),
        salt: cloudEncode(List.filled(32, 5)),
        nonce: cloudEncode(List.filled(12, 6)),
        schemaVersion: 22,
        appVersion: 'test',
        createdAt: now,
        payloadBytes: 1,
      ),
    );
    state.begin(
      backupId: id(4),
      expectedGeneration: generation,
      owner: 'worker',
      now: now,
    );
    state.markPrepared(
      backupId: id(4),
      generation: generation,
      owner: 'worker',
      now: now,
      wireBytes: 3,
      sha256: 'a' * 64,
      stagedFileRef: 'stage',
    );
  });
  tearDown(() {
    state.close();
    dir.deleteSync(recursive: true);
  });

  test(
    'scheduler failure preserves intent across cold reopen and repair',
    () async {
      scheduler.fail = true;
      await expectLater(failed(), throwsStateError);
      state.close();
      state = open();
      expect(state.retryCount(id(4)), 1);
      scheduler.fail = false;
      await coordinator().reconcile(backupId: id(4), now: now);
      expect(
        scheduler.queued.single.dueAt,
        now.add(const Duration(seconds: 30)),
      );
      expect(scheduler.queued.single.unmeteredOnly, isTrue);
      expect(state.retryCount(id(4)), 1);
    },
  );
  test('duplicate failure before due preserves attempt and deadline', () async {
    await failed();
    final pending = state.pendingRetry(id(4), now)!;
    await expectLater(failed(), throwsA(isA<CloudBackupFailure>()));
    expect(state.retryCount(id(4)), 1);
    expect(state.pendingRetry(id(4), now)!.dueAt, pending.dueAt);
    expect(scheduler.queued, hasLength(1));
  });
  test('next admitted failure advances backoff at the due boundary', () async {
    await failed();
    final due = now.add(const Duration(seconds: 30));
    await coordinator().failed(
      backupId: id(4),
      generation: generation,
      owner: 'worker',
      failure: const CloudBackupFailure(CloudFailure.temporary),
      now: due,
    );
    expect(state.retryCount(id(4)), 2);
    expect(
      state.pendingRetry(id(4), due)!.dueAt,
      due.add(const Duration(seconds: 60)),
    );
  });
  test('stale counter cannot overwrite durable retry', () async {
    await failed();
    expect(
      () => state.saveRetry(
        backupId: id(4),
        generation: generation,
        owner: 'worker',
        expectedRetries: 0,
        now: now,
        dueAt: now.add(const Duration(minutes: 1)),
      ),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(state.retryCount(id(4)), 1);
  });
  test('pause invalidates pending work and rejects new publication', () async {
    await failed();
    state.pause(expectedGeneration: generation);
    expect(state.pendingRetry(id(4), now), isNull);
    await expectLater(failed(), throwsA(isA<CloudBackupFailure>()));
  });
  test('expiry and reversed clock suppress repaired work', () async {
    await failed();
    expect(
      state.pendingRetry(id(4), now.subtract(const Duration(seconds: 1))),
      isNull,
    );
    expect(
      state.pendingRetry(id(4), now.add(const Duration(hours: 24))),
      isNull,
    );
  });
  test('private schema one migrates without losing operation or consent', () {
    state.close();
    final db = sqlite3.open('${dir.path}/cloud.sqlite');
    db.execute('DROP TABLE retries');
    db.execute('PRAGMA user_version=1');
    db.close();
    state = open();
    expect(state.operation(id(4))!.stagedFileRef, 'stage');
    expect(state.readConfiguration().enabled, isTrue);
    expect(state.retryCount(id(4)), 0);
    final check = sqlite3.open('${dir.path}/cloud.sqlite');
    expect(check.select('PRAGMA user_version').single.values.single, 2);
    check.close();
  });
}
