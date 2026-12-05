import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_settings.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_operational_state.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';

String id(int value) => cloudEncode(List.filled(16, value));

class Security implements CloudActivationSecurity {
  bool authenticated = true;
  bool locked = true;
  void Function()? duringAuthentication;
  @override
  Future<bool> authenticateActivation() async {
    duringAuthentication?.call();
    return authenticated;
  }

  @override
  Future<bool> hasSecureDeviceLock() async => locked;
}

class Secrets implements CloudSecretStore {
  bool missing = false;
  @override
  Future<Uint8List> loadForEncryption(String keyId) async {
    if (missing) throw const CloudBackupFailure(CloudFailure.keyMissing);
    return Uint8List.fromList(List.filled(32, 7));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class RandomIds implements CloudRandomSource {
  int next = 10;
  @override
  Uint8List bytes(int length) =>
      Uint8List.fromList(List.filled(length, next++));
}

class Scheduler implements CloudWorkScheduler {
  final events = <String>[];
  bool failSchedule = false;
  bool failCancel = false;
  int? generation;
  bool? unmetered;
  @override
  Future<void> cancelAll() async {
    events.add('cancel');
    if (failCancel) throw const CloudBackupFailure(CloudFailure.temporary);
  }

  @override
  Future<void> schedule({
    required int generation,
    required CloudSchedule schedule,
    required bool unmeteredOnly,
  }) async {
    events.add(schedule.name);
    this.generation = generation;
    unmetered = unmeteredOnly;
    if (failSchedule) throw const CloudBackupFailure(CloudFailure.temporary);
  }

  @override
  Future<void> enqueueNow({
    required int generation,
    required bool unmeteredOnly,
  }) async {
    events.add('now');
    this.generation = generation;
    unmetered = unmeteredOnly;
  }
}

void main() {
  late Directory directory;
  late SqliteCloudOperationalState state;
  late Security security;
  late Secrets secrets;
  late Scheduler scheduler;
  late CloudBackupSettings commands;
  bool foreground = true;
  const account = CloudAccount(CloudProvider.googleDrive, 'account');
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cloud-settings-');
    state = SqliteCloudOperationalState.open(
      file: File('${directory.path}/cloud.sqlite'),
      personalDatabase: File('${directory.path}/personal.sqlite'),
      installationId: id(1),
    );
    state.connect(account, expectedGeneration: 0);
    security = Security();
    secrets = Secrets();
    scheduler = Scheduler();
    commands = CloudBackupSettings(
      state: state,
      scheduler: scheduler,
      secrets: secrets,
      security: security,
      random: RandomIds(),
    );
    foreground = true;
  });
  tearDown(() async {
    state.close();
    await directory.delete(recursive: true);
  });
  Future<void> activate({
    CloudSchedule? schedule = CloudSchedule.weekly,
    bool acknowledged = true,
  }) => commands.activate(
    expectedGeneration: state.readConfiguration().generation,
    account: account,
    keyId: id(3),
    schedule: schedule,
    unmeteredOnly: true,
    separateStorageAcknowledged: acknowledged,
    foregroundAuthorizationValid: () => foreground,
  );

  test('connection alone does not grant consent or select a schedule', () {
    expect(state.readConfiguration().enabled, isFalse);
    expect(state.readConfiguration().schedule, isNull);
    expect(scheduler.events, isEmpty);
  });
  test('activation persists consent then schedules and queues constrained first backup', () async {
    await activate();
    expect(state.readConfiguration().enabled, isTrue);
    expect(state.readConfiguration().schedule, CloudSchedule.weekly);
    expect(scheduler.events, ['cancel', 'weekly', 'now']);
    expect(scheduler.generation, state.readConfiguration().generation);
    expect(scheduler.unmetered, isTrue);
  });
  test(
    'unselected schedule or missing acknowledgement cannot activate',
    () async {
      await expectLater(
        activate(schedule: null),
        throwsA(isA<CloudBackupFailure>()),
      );
      await expectLater(
        activate(acknowledged: false),
        throwsA(isA<CloudBackupFailure>()),
      );
      expect(state.readConfiguration().enabled, isFalse);
      expect(scheduler.events, isEmpty);
    },
  );
  test('authentication cancellation cannot activate', () async {
    security.authenticated = false;
    await expectLater(activate(), throwsA(isA<CloudBackupFailure>()));
    expect(state.readConfiguration().enabled, isFalse);
  });
  test('foreground loss invalidates authentication', () async {
    security.duringAuthentication = () => foreground = false;
    await expectLater(activate(), throwsA(isA<CloudBackupFailure>()));
    expect(scheduler.events, isEmpty);
  });
  test(
    'generation change during authentication rejects stale consent',
    () async {
      security.duringAuthentication = () =>
          state.pause(expectedGeneration: state.readConfiguration().generation);
      await expectLater(activate(), throwsA(isA<CloudBackupFailure>()));
      expect(state.readConfiguration().enabled, isFalse);
      expect(scheduler.events, isEmpty);
    },
  );
  test('missing key never creates a replacement key or consent', () async {
    secrets.missing = true;
    await expectLater(activate(), throwsA(isA<CloudBackupFailure>()));
    expect(state.readConfiguration().enabled, isFalse);
    expect(scheduler.events, isEmpty);
  });
  test('schedule failure durably pauses and cancels possible jobs', () async {
    scheduler.failSchedule = true;
    await expectLater(activate(), throwsA(isA<CloudBackupFailure>()));
    expect(state.readConfiguration().enabled, isFalse);
    expect(scheduler.events, ['cancel', 'weekly', 'cancel']);
  });
  test('failed cancellation on stop cannot reenable sending', () async {
    await activate();
    scheduler.failCancel = true;
    await expectLater(
      commands.stop(expectedGeneration: state.readConfiguration().generation),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(state.readConfiguration().enabled, isFalse);
  });
  test('resume creates a fresh independent collection', () async {
    await activate();
    final old = state.readConfiguration().collectionId;
    await commands.stop(
      expectedGeneration: state.readConfiguration().generation,
    );
    await activate();
    expect(state.readConfiguration().collectionId, isNot(old));
    expect(state.readConfiguration().keyId, id(3));
  });
  test(
    'immediate job respects network constraints and removed device lock pauses',
    () async {
      await activate();
      await commands.enqueueNow(
        expectedGeneration: state.readConfiguration().generation,
      );
      expect(scheduler.unmetered, isTrue);
      security.locked = false;
      await expectLater(
        commands.enqueueNow(
          expectedGeneration: state.readConfiguration().generation,
        ),
        throwsA(isA<CloudBackupFailure>()),
      );
      expect(state.readConfiguration().enabled, isFalse);
      expect(scheduler.events.last, 'cancel');
    },
  );
}
