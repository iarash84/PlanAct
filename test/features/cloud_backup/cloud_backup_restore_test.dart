import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_restore.dart';
import 'package:planact/features/cloud_backup/data/cloud_envelope_codec.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_operational_state.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';

String id(int value) => cloudEncode(List.filled(16, value));

class RestoreProvider implements CloudBackupProvider {
  late Uint8List wire;
  bool exclusive = false;
  @override
  CloudProvider get provider => CloudProvider.googleDrive;
  @override
  Stream<List<int>> download(
    CloudAccount account,
    CloudRemoteObject object,
  ) async* {
    expect(exclusive, isFalse);
    yield wire;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class RestoreBoundary implements CloudDatabaseBoundary {
  RestoreBoundary(this.provider);
  final RestoreProvider provider;
  int generation = 10;
  int exclusiveCalls = 0;
  @override
  Future<T> withSharedAdmission<T>(Future<T> Function(int) action) =>
      action(generation);
  @override
  Future<T> withForegroundRestoreBoundary<T>(
    Future<T> Function(int) action,
  ) async {
    exclusiveCalls++;
    provider.exclusive = true;
    try {
      return await action(generation);
    } finally {
      provider.exclusive = false;
    }
  }

  @override
  Future<T> withExclusiveSnapshotBoundary<T>(Future<T> Function(int) action) =>
      throw UnimplementedError();
}

class RestoreSnapshot implements CloudSnapshotPort {
  bool reject = false;
  int validations = 0;
  @override
  int get maxPayloadBytes => 1024;
  @override
  Future<Uint8List> createValidatedRedactedSnapshot() =>
      throw UnimplementedError();
  @override
  Future<void> validateCandidate(
    Uint8List plaintext,
    CloudHeader header,
  ) async {
    validations++;
    if (reject) throw const CloudBackupFailure(CloudFailure.invalidData);
  }
}

class RestoreTarget implements CloudRestorePort {
  Uint8List? received;
  void Function()? beforeReplace;
  @override
  Future<void> replaceValidated(Uint8List plaintext) async {
    beforeReplace?.call();
    received = Uint8List.fromList(plaintext);
  }
}

class RestoreScheduler implements CloudWorkScheduler {
  int cancellations = 0;
  bool fail = false;
  void Function()? duringCancellation;
  @override
  Future<void> cancelAll() async {
    cancellations++;
    duringCancellation?.call();
    if (fail) throw const CloudBackupFailure(CloudFailure.temporary);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory directory;
  late SqliteCloudOperationalState state;
  late RestoreProvider provider;
  late RestoreBoundary boundary;
  late RestoreSnapshot snapshot;
  late RestoreTarget target;
  late RestoreScheduler scheduler;
  late CloudBackupRestore restore;
  late CloudRemoteObject object;
  late Uint8List key;
  late int generation;
  bool foreground = true;
  const account = CloudAccount(CloudProvider.googleDrive, 'account');

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cloud-restore-');
    state = SqliteCloudOperationalState.open(
      file: File('${directory.path}/cloud.sqlite'),
      personalDatabase: File('${directory.path}/personal.sqlite'),
      installationId: id(1),
    );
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
    provider = RestoreProvider();
    boundary = RestoreBoundary(provider);
    snapshot = RestoreSnapshot();
    target = RestoreTarget();
    scheduler = RestoreScheduler();
    key = Uint8List.fromList(List.filled(32, 7));
    final codec = CloudEnvelopeCodec(
      validatorMaxPayloadBytes: 1024,
      registry: state,
    );
    final package = await codec.encryptPackage(
      plaintext: Uint8List.fromList([1, 2, 3]),
      rootKey: key,
      collectionId: id(2),
      keyId: id(3),
      schemaVersion: 22,
      appVersion: '0.3.1',
      createdAt: DateTime.utc(2026, 12, 5),
    );
    provider.wire = package.wire;
    object = CloudRemoteObject(
      objectId: 'remote',
      backupId: package.header.backupId,
      collectionId: package.header.collectionId,
      bytes: package.wire.length,
    );
    restore = CloudBackupRestore(
      state: state,
      provider: provider,
      decryption: codec,
      snapshots: snapshot,
      boundary: boundary,
      restore: target,
      scheduler: scheduler,
    );
    foreground = true;
  });

  tearDown(() async {
    state.close();
    await directory.delete(recursive: true);
  });

  Future<bool> run(Future<bool> Function(CloudHeader) confirm) =>
      restore.restoreSelected(
        account: account,
        object: object,
        recoveryKey: key,
        confirmReplacement: confirm,
        foregroundAuthorizationValid: () => foreground,
      );

  test(
    'validates before confirmation, then pauses and replaces exclusively',
    () async {
      target.beforeReplace = () {
        expect(provider.exclusive, isTrue);
        expect(state.readConfiguration().enabled, isFalse);
        expect(scheduler.cancellations, 1);
      };
      expect(
        await run((header) async {
          expect(snapshot.validations, 1);
          expect(provider.exclusive, isFalse);
          expect(target.received, isNull);
          return true;
        }),
        isTrue,
      );
      expect(target.received, [1, 2, 3]);
      expect(state.readConfiguration().generation, generation + 1);
      expect(key, List.filled(32, 7));
    },
  );

  test('cancellation preserves consent and never enters replacement', () async {
    expect(await run((_) async => false), isFalse);
    expect(boundary.exclusiveCalls, 0);
    expect(scheduler.cancellations, 0);
    expect(state.readConfiguration().enabled, isTrue);
    expect(target.received, isNull);
  });

  test('invalid SQLite candidate never reaches confirmation', () async {
    snapshot.reject = true;
    await expectLater(
      run((_) async => fail('must not confirm')),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(boundary.exclusiveCalls, 0);
    expect(state.readConfiguration().enabled, isTrue);
  });

  test('wrong key never reaches validation or replacement', () async {
    key[0] ^= 1;
    await expectLater(
      run((_) async => fail('must not confirm')),
      throwsA(anything),
    );
    expect(snapshot.validations, 0);
    expect(target.received, isNull);
  });

  test('truncated download is rejected before decryption', () async {
    provider.wire = Uint8List.sublistView(provider.wire, 1);
    await expectLater(
      run((_) async => fail('must not confirm')),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(snapshot.validations, 0);
  });

  test('untrusted object identity must match authenticated header', () async {
    object = CloudRemoteObject(
      objectId: 'remote',
      backupId: id(9),
      collectionId: id(2),
      bytes: provider.wire.length,
    );
    await expectLater(
      run((_) async => fail('must not confirm')),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(snapshot.validations, 0);
  });

  test('foreground loss during confirmation rejects replacement', () async {
    await expectLater(
      run((_) async {
        foreground = false;
        return true;
      }),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(target.received, isNull);
    expect(state.readConfiguration().enabled, isTrue);
  });

  test(
    'personal database generation change requires fresh confirmation',
    () async {
      await expectLater(
        run((_) async {
          boundary.generation++;
          return true;
        }),
        throwsA(isA<CloudBackupFailure>()),
      );
      expect(target.received, isNull);
      expect(state.readConfiguration().enabled, isTrue);
    },
  );

  test('cloud generation change invalidates confirmation', () async {
    await expectLater(
      run((_) async {
        state.pause(expectedGeneration: generation);
        return true;
      }),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(target.received, isNull);
    expect(scheduler.cancellations, 0);
  });

  test(
    'foreground loss during native cancellation prevents replacement',
    () async {
      scheduler.duringCancellation = () => foreground = false;
      await expectLater(
        run((_) async => true),
        throwsA(isA<CloudBackupFailure>()),
      );
      expect(state.readConfiguration().enabled, isFalse);
      expect(target.received, isNull);
    },
  );

  test(
    'scheduler failure leaves sending paused without replacing data',
    () async {
      scheduler.fail = true;
      await expectLater(
        run((_) async => true),
        throwsA(isA<CloudBackupFailure>()),
      );
      expect(state.readConfiguration().enabled, isFalse);
      expect(target.received, isNull);
    },
  );
}
