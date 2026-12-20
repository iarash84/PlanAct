import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/features/settings/presentation/settings_page.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_settings.dart';
import 'package:planact/features/cloud_backup/application/foreground_cloud_backup.dart';
import 'package:planact/features/cloud_backup/data/cloud_envelope_codec.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_operational_state.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';
import 'package:planact/features/cloud_backup/presentation/cloud_backup_page.dart';

import 'cloud_backup_restore_test.dart' show RestoreSnapshot, RestoreTarget;

class FixtureRegistry implements CloudParameterRegistry {
  @override
  Future<void> reserve(CloudHeader header) async {}
}

class FakeScheduler implements CloudWorkScheduler {
  int schedules = 0;
  int enqueues = 0;
  int cancellations = 0;
  CloudSchedule? scheduled;
  bool failSchedule = false;
  @override
  Future<void> cancelAll() async => cancellations++;
  @override
  Future<void> enqueueNow({
    required int generation,
    required bool unmeteredOnly,
  }) async {
    if (failSchedule) throw const CloudBackupFailure(CloudFailure.temporary);
    enqueues++;
  }

  @override
  Future<void> schedule({
    required int generation,
    required CloudSchedule schedule,
    required bool unmeteredOnly,
  }) async {
    if (failSchedule) throw const CloudBackupFailure(CloudFailure.temporary);
    schedules++;
    scheduled = schedule;
  }
}

class FakeKeys implements CloudKeyManagement {
  String? retained;
  final created = <String>[];
  int reveals = 0;
  int copies = 0;
  bool failCreate = false;
  @override
  Future<String?> existingKeyId() async => retained;
  @override
  Future<Uint8List> createRootKey({required String keyId}) async {
    if (failCreate) {
      throw const CloudBackupFailure(CloudFailure.incompatible);
    }
    created.add(keyId);
    retained = keyId;
    return Uint8List.fromList(List.filled(32, 9));
  }

  @override
  Future<Uint8List> loadForEncryption(String keyId) async =>
      Uint8List.fromList(List.filled(32, 9));
  @override
  Future<Uint8List> revealWithFreshDeviceAuthentication(String keyId) async {
    reveals++;
    if (retained != keyId) {
      throw const CloudBackupFailure(CloudFailure.keyMissing);
    }
    return Uint8List.fromList(List.filled(32, 9));
  }

  @override
  Future<void> copyWithSeparateFreshAuthenticationAndWarning(String keyId) =>
      Future<void>.sync(() => copies++);
  @override
  Future<CloudProtectedSurface> openProtectedSurface() async =>
      _RecordingSurface();
}

class _RecordingSurface implements CloudProtectedSurface {
  bool closed = false;
  @override
  Future<void> close() async => closed = true;
}

class FakeSecurity implements CloudActivationSecurity {
  bool authenticated = false;
  bool secure = true;
  int authentications = 0;
  @override
  Future<bool> authenticateActivation() async {
    authentications++;
    return authenticated;
  }

  @override
  Future<bool> hasSecureDeviceLock() async => secure;
}

class FixedRandom implements CloudRandomSource {
  FixedRandom(this.value);
  final List<int> value;
  @override
  Uint8List bytes(int length) => Uint8List.fromList(value);
}

class Provider implements CloudBackupProvider {
  Future<bool> Function()? attest;
  Completer<void>? wait;
  int connects = 0;
  Uint8List? wire;
  CloudRemoteObject? object;
  bool exclusive = false;
  void Function()? revoked;
  @override
  CloudProvider get provider => CloudProvider.googleDrive;
  @override
  Future<CloudAccount?> connectPersonalAccount() async {
    if (!await attest!()) return null;
    connects++;
    await wait?.future;
    return const CloudAccount(CloudProvider.googleDrive, 'opaque-account');
  }

  @override
  Future<void> disconnect(CloudAccount account) async => revoked?.call();
  @override
  Future<CloudRemotePage> list(CloudAccount account, {String? pageRef}) async =>
      CloudRemotePage(object == null ? [] : [object!], null);
  @override
  Stream<List<int>> download(
    CloudAccount account,
    CloudRemoteObject object,
  ) async* {
    expect(exclusive, isFalse);
    yield wire!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class Boundary implements CloudDatabaseBoundary {
  Boundary(this.provider);
  final Provider provider;
  FutureOr<void> Function()? retireRoute;
  int generation = 3;
  int replacements = 0;
  @override
  Future<T> withSharedAdmission<T>(Future<T> Function(int) action) =>
      action(generation);
  @override
  Future<T> withForegroundRestoreBoundary<T>(
    Future<T> Function(int) action,
  ) async {
    replacements++;
    await retireRoute?.call();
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

void main() {
  late Directory directory;
  late SqliteCloudOperationalState state;
  late ForegroundCloudBackup runtime;
  late Provider provider;
  late Boundary boundary;
  late RestoreTarget target;
  late CloudEnvelopeCodec codec;
  late CloudForegroundConsent consent;
  late FakeScheduler scheduler;
  late FakeKeys keys;
  late FakeSecurity security;
  late File file;
  late File personal;

  Future<Uint8List> prepareRestore() async {
    await runtime.connect(consent, () async => true);
    final key = Uint8List.fromList(List.filled(32, 7));
    final package = await codec.encryptPackage(
      plaintext: Uint8List.fromList([1, 2, 3]),
      rootKey: key,
      collectionId: cloudEncode(List.filled(16, 2)),
      keyId: cloudEncode(List.filled(16, 3)),
      schemaVersion: 22,
      appVersion: 'test',
      createdAt: DateTime.utc(2026),
    );
    provider.wire = package.wire;
    provider.object = CloudRemoteObject(
      objectId: 'remote',
      backupId: package.header.backupId,
      collectionId: package.header.collectionId,
      bytes: package.wire.length,
    );
    return key;
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('foreground-cloud-');
    file = File('${directory.path}/cloud.sqlite');
    personal = File('${directory.path}/personal.sqlite');
    state = SqliteCloudOperationalState.open(
      file: file,
      personalDatabase: personal,
    );
    provider = Provider();
    boundary = Boundary(provider);
    target = RestoreTarget();
    codec = CloudEnvelopeCodec(
      validatorMaxPayloadBytes: 1024,
      registry: FixtureRegistry(),
    );
    scheduler = FakeScheduler();
    keys = FakeKeys();
    security = FakeSecurity();
    runtime = ForegroundCloudBackup(
      state: state,
      provider: (attest) {
        provider.attest = attest;
        return provider;
      },
      decryption: codec,
      snapshots: RestoreSnapshot(),
      restore: target,
      boundary: boundary,
      scheduler: scheduler,
      keys: keys,
      security: security,
      random: FixedRandom(List.filled(16, 5)),
    );
    consent = CloudForegroundConsent();
  });
  tearDown(() async {
    state.close();
    await directory.delete(recursive: true);
  });

  test('cancel writes nothing; connected opaque account survives cold reopen without enabling', () async {
    expect(await runtime.connect(consent, () async => false), isFalse);
    expect(state.connectedAccounts(), isEmpty);
    expect(await runtime.connect(consent, () async => true), isTrue);
    final installation = state.readConfiguration().installationId;
    state.close();
    state = SqliteCloudOperationalState.open(
      file: file,
      personalDatabase: personal,
    );
    expect(state.readConfiguration().installationId, installation);
    expect(state.connectedAccounts().single.accountRef, 'opaque-account');
    expect(state.readConfiguration().enabled, isFalse);
    expect(state.readConfiguration().schedule, isNull);
  });

  test('late native success remains tracked after route retirement without continuing', () async {
    provider.wait = Completer<void>();
    final first = runtime.connect(consent, () async => true);
    await Future<void>.delayed(Duration.zero);
    await expectLater(
      runtime.connect(consent, () async => true),
      throwsA(isA<CloudBackupFailure>()),
    );
    consent.retire();
    provider.wait!.complete();
    await expectLater(first, throwsA(isA<CloudBackupFailure>()));
    expect(state.connectedAccounts().single.accountRef, 'opaque-account');
    state.close();
    state = SqliteCloudOperationalState.open(
      file: file,
      personalDatabase: personal,
    );
    expect(state.connectedAccounts().single.accountRef, 'opaque-account');
    expect(state.readConfiguration().enabled, isFalse);
    expect(state.readConfiguration().schedule, isNull);
  });

  test('connect, browse, decrypt and cancel leaves generation and personal data unchanged', () async {
    await runtime.connect(consent, () async => true);
    final key = Uint8List.fromList(List.filled(32, 7));
    final package = await codec.encryptPackage(
      plaintext: Uint8List.fromList([1, 2, 3]),
      rootKey: key,
      collectionId: cloudEncode(List.filled(16, 2)),
      keyId: cloudEncode(List.filled(16, 3)),
      schemaVersion: 22,
      appVersion: 'test',
      createdAt: DateTime.utc(2026),
    );
    provider.wire = package.wire;
    provider.object = CloudRemoteObject(
      objectId: 'remote',
      backupId: package.header.backupId,
      collectionId: package.header.collectionId,
      bytes: package.wire.length,
    );
    final objects = await runtime.refresh(consent);
    final generation = state.readConfiguration().generation;
    expect(
      await runtime.restoreSelected(
        consent: consent,
        object: objects.single,
        recoveryKey: key,
        confirmReplacement: (_) async => false,
      ),
      isFalse,
    );
    expect(boundary.replacements, 0);
    expect(state.readConfiguration().generation, generation);
    expect(target.received, isNull);

    boundary.retireRoute = () {
      consent.retire();
      consent.foreground = () => false;
    };
    await expectLater(
      runtime.restoreSelected(
        consent: consent,
        object: objects.single,
        recoveryKey: key,
        confirmReplacement: (_) async => true,
      ),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(target.received, isNull);
    expect(state.readConfiguration().generation, generation);
    consent = CloudForegroundConsent();
    boundary.retireRoute = consent.retire;
    expect(
      await runtime.restoreSelected(
        consent: consent,
        object: objects.single,
        recoveryKey: key,
        confirmReplacement: (_) async => true,
      ),
      isTrue,
    );
    expect(target.received, [1, 2, 3]);
    expect(state.readConfiguration().enabled, isFalse);
    expect(state.readConfiguration().generation, generation + 1);
    expect(consent.valid, isFalse);
  });

  test(
    'activated configuration keeps browsing available and stop cancels work',
    () async {
      await runtime.connect(consent, () async => true);
      state.activate(
        expectedGeneration: state.readConfiguration().generation,
        account: runtime.account!,
        collectionId: cloudEncode(List.filled(16, 2)),
        keyId: cloudEncode(List.filled(16, 3)),
        schedule: CloudSchedule.daily,
        unmeteredOnly: true,
        separateStorageAcknowledged: true,
        secureDeviceLock: true,
      );
      expect(await runtime.refresh(consent), isEmpty);
      final generation = state.readConfiguration().generation;
      await runtime.stop(consent);
      expect(scheduler.cancellations, 1);
      expect(state.readConfiguration().enabled, isFalse);
      expect(state.readConfiguration().generation, greaterThan(generation));
      expect(state.readConfiguration().schedule, isNull);
    },
  );

  test('prepareKey creates one random root key, then reveals the retained identity', () async {
    await runtime.connect(consent, () async => true);
    final setup = await runtime.prepareKey(consent);
    expect(keys.created, hasLength(1));
    expect(setup.created, isTrue);
    expect(setup.keyId, keys.retained);
    expect(setup.text, cloudEncode(Uint8List.fromList(List.filled(32, 9))));
    final again = await runtime.prepareKey(consent);
    expect(again.created, isFalse);
    expect(again.keyId, setup.keyId);
    expect(keys.created, hasLength(1));
    expect(keys.reveals, 1);
  });

  test('backgrounded route cannot run the key or sending journeys', () async {
    await runtime.connect(consent, () async => true);
    runtime.foreground = false;
    runtime.foregroundEpoch++;
    await expectLater(
      runtime.prepareKey(consent),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(keys.created, isEmpty);
  });

  test(
    'activate requires fresh authentication and secure lock, then schedules',
    () async {
      await runtime.connect(consent, () async => true);
      final setup = await runtime.prepareKey(consent);
      security.authenticated = false;
      await expectLater(
        runtime.activate(
          consent,
          keyId: setup.keyId,
          schedule: CloudSchedule.daily,
          unmeteredOnly: true,
          separateStorageAcknowledged: true,
        ),
        throwsA(isA<CloudBackupFailure>()),
      );
      expect(state.readConfiguration().enabled, isFalse);
      expect(scheduler.schedules, 0);
      security.authenticated = true;
      security.secure = false;
      await expectLater(
        runtime.activate(
          consent,
          keyId: setup.keyId,
          schedule: CloudSchedule.daily,
          unmeteredOnly: true,
          separateStorageAcknowledged: true,
        ),
        throwsA(isA<CloudBackupFailure>()),
      );
      security.secure = true;
      await runtime.activate(
        consent,
        keyId: setup.keyId,
        schedule: CloudSchedule.weekly,
        unmeteredOnly: false,
        separateStorageAcknowledged: true,
      );
      final configuration = state.readConfiguration();
      expect(configuration.enabled, isTrue);
      expect(configuration.schedule, CloudSchedule.weekly);
      expect(configuration.unmeteredOnly, isFalse);
      expect(configuration.keyId, setup.keyId);
      expect(scheduler.schedules, 1);
      expect(scheduler.enqueues, 1);
    },
  );

  test(
    'scheduler failure after durable activation pauses the same generation',
    () async {
      await runtime.connect(consent, () async => true);
      final setup = await runtime.prepareKey(consent);
      security.authenticated = true;
      scheduler.failSchedule = true;
      await expectLater(
        runtime.activate(
          consent,
          keyId: setup.keyId,
          schedule: CloudSchedule.daily,
          unmeteredOnly: true,
          separateStorageAcknowledged: true,
        ),
        throwsA(isA<CloudBackupFailure>()),
      );
      expect(state.readConfiguration().enabled, isFalse);
      expect(scheduler.cancellations, 2);
    },
  );

  test('runNow requires an enabled configuration', () async {
    await runtime.connect(consent, () async => true);
    await expectLater(
      runtime.runNow(consent),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(scheduler.enqueues, 0);
    final setup = await runtime.prepareKey(consent);
    security.authenticated = true;
    await runtime.activate(
      consent,
      keyId: setup.keyId,
      schedule: CloudSchedule.daily,
      unmeteredOnly: true,
      separateStorageAcknowledged: true,
    );
    await runtime.runNow(consent);
    expect(scheduler.enqueues, 2);
  });

  test(
    'disconnect persists after native revocation even when route retires',
    () async {
      await runtime.connect(consent, () async => true);
      provider.revoked = consent.retire;
      await runtime.disconnect(consent);
      state.close();
      state = SqliteCloudOperationalState.open(
        file: file,
        personalDatabase: personal,
      );
      expect(state.connectedAccounts(), isEmpty);
      expect(state.readConfiguration().enabled, isFalse);
    },
  );

  test(
    'host disposal waits for pending stale checks before closing storage',
    () async {
      provider.wait = Completer<void>();
      final pending = runtime.connect(consent, () async => true);
      await Future<void>.delayed(Duration.zero);
      var closed = false;
      consent.foreground = () => runtime.foreground;
      runtime.dispose(() => closed = true);
      expect(closed, isFalse);
      provider.wait!.complete();
      await expectLater(pending, throwsA(isA<CloudBackupFailure>()));
      expect(closed, isTrue);
      expect(state.connectedAccounts().single.accountRef, 'opaque-account');
    },
  );

  for (final interruption in [
    'background',
    'background-resume',
    'generation',
  ]) {
    test('restore rejects $interruption during root handoff', () async {
      final key = await prepareRestore();
      final generation = state.readConfiguration().generation;
      boundary.retireRoute = () {
        consent.retire();
        if (interruption == 'generation') {
          boundary.generation++;
        } else {
          runtime.foreground = false;
          runtime.foregroundEpoch++;
          if (interruption == 'background-resume') runtime.foreground = true;
        }
      };
      await expectLater(
        runtime.restoreSelected(
          consent: consent,
          object: provider.object!,
          recoveryKey: key,
          confirmReplacement: (_) async => true,
        ),
        throwsA(
          isA<CloudBackupFailure>().having(
            (failure) => failure.kind,
            'kind',
            CloudFailure.stale,
          ),
        ),
      );
      expect(target.received, isNull);
      expect(state.readConfiguration().generation, generation);
      expect(consent.replacing, isFalse);
      expect(consent.valid, isFalse);
    });
  }

  test(
    'retired route before handoff cannot use replacement exemption',
    () async {
      final key = await prepareRestore();
      await expectLater(
        runtime.restoreSelected(
          consent: consent,
          object: provider.object!,
          recoveryKey: key,
          confirmReplacement: (_) async {
            consent.retire();
            return true;
          },
        ),
        throwsA(isA<CloudBackupFailure>()),
      );
      expect(boundary.replacements, 0);
      expect(target.received, isNull);
      expect(consent.replacing, isFalse);
    },
  );

  test(
    'late connect cannot overwrite a newer operational generation',
    () async {
      provider.wait = Completer<void>();
      final pending = runtime.connect(consent, () async => true);
      await Future<void>.delayed(Duration.zero);
      state.pause(expectedGeneration: state.readConfiguration().generation);
      provider.wait!.complete();
      await expectLater(pending, throwsA(isA<CloudBackupFailure>()));
      expect(state.connectedAccounts(), isEmpty);
    },
  );

  test('background runtime rejects even an otherwise valid consent', () async {
    runtime.foreground = false;
    await expectLater(
      runtime.connect(consent, () async => true),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(provider.connects, 0);
  });

  testWidgets(
    'root Settings entry restores successfully across real route disposal',
    (tester) async {
      final key = (await tester.runAsync(prepareRestore))!;
      final generation = state.readConfiguration().generation;
      var replacing = false;
      late StateSetter updateRoot;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, update) {
            updateRoot = update;
            return replacing
                ? const MaterialApp(home: Text('replacement host'))
                : PlanActApp(cloudBackup: runtime);
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, 'بیشتر'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('تنظیمات'));
      await tester.tap(find.text('تنظیمات'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
      final open = find.text(
        planActL10n(tester.element(find.byType(SettingsPage)))
            .cloudForegroundOpen,
      );
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.byType(CloudBackupPage), findsOneWidget);
      expect(
        tester.widget<CloudBackupPage>(find.byType(CloudBackupPage)).runtime,
        same(runtime),
      );
      final l = planActL10n(tester.element(find.byType(CloudBackupPage)));
      final browse = find.widgetWithText(
        OutlinedButton,
        l.cloudForegroundBrowse,
      );
      final verticalScroll = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      await tester.scrollUntilVisible(browse, 300, scrollable: verticalScroll);
      await tester.drag(verticalScroll, const Offset(0, -120));
      await tester.pumpAndSettle();
      await tester.tap(browse);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), cloudEncode(key));
      final restore = find.widgetWithText(
        OutlinedButton,
        l.cloudForegroundRestore,
      );
      await tester.scrollUntilVisible(restore, 200, scrollable: verticalScroll);
      await tester.ensureVisible(restore);
      await tester.pumpAndSettle();
      boundary.retireRoute = () async {
        updateRoot(() => replacing = true);
        await WidgetsBinding.instance.endOfFrame;
        expect(find.byType(CloudBackupPage), findsNothing);
        // Host remains alive and continues tracking lifecycle during replacement.
        expect(runtime.foreground, isTrue);
      };
      await tester.tap(restore);
      await tester.runAsync(() async {
        for (
          var i = 0;
          i < 50 && find.byType(AlertDialog).evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      });
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text(l.cloudForegroundReplace));
      await tester.pumpAndSettle();
      expect(find.text('replacement host'), findsOneWidget);
      expect(target.received, [1, 2, 3]);
      expect(state.readConfiguration().generation, generation + 1);
      expect(state.readConfiguration().enabled, isFalse);
      expect(state.readConfiguration().schedule, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  test('failed root handoff retires exemption and fresh consent can retry', () async {
    final key = await prepareRestore();
    final generation = state.readConfiguration().generation;
    boundary.retireRoute = () {
      consent.retire();
      throw const CloudBackupFailure(CloudFailure.temporary);
    };
    await expectLater(
      runtime.restoreSelected(
        consent: consent,
        object: provider.object!,
        recoveryKey: key,
        confirmReplacement: (_) async => true,
      ),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(consent.replacing, isFalse);
    expect(consent.valid, isFalse);
    expect(target.received, isNull);
    expect(state.readConfiguration().generation, generation);
    consent = CloudForegroundConsent();
    boundary.retireRoute = consent.retire;
    expect(
      await runtime.restoreSelected(
        consent: consent,
        object: provider.object!,
        recoveryKey: key,
        confirmReplacement: (_) async => true,
      ),
      isTrue,
    );
    expect(target.received, [1, 2, 3]);
    expect(state.readConfiguration().generation, generation + 1);
    // Native credentials retain the old DB generation: explicit disconnect is
    // still available before a new connection, never automatic renewal/repair.
    var disconnected = false;
    provider.revoked = () => disconnected = true;
    await runtime.disconnect(CloudForegroundConsent());
    expect(disconnected, isTrue);
    expect(runtime.account, isNull);
    expect(
      await runtime.connect(CloudForegroundConsent(), () async => true),
      isTrue,
    );
    expect(await runtime.refresh(CloudForegroundConsent()), hasLength(1));
    expect(state.readConfiguration().enabled, isFalse);
    expect(state.readConfiguration().schedule, isNull);
  });

  test(
    'late native success after background is tracked but cannot continue',
    () async {
      provider.wait = Completer<void>();
      final pending = runtime.connect(consent, () async => true);
      await Future<void>.delayed(Duration.zero);
      runtime.foreground = false;
      runtime.foregroundEpoch++;
      provider.wait!.complete();
      await expectLater(pending, throwsA(isA<CloudBackupFailure>()));
      expect(runtime.account, isNotNull);
      runtime.foreground = true;
      await runtime.disconnect(CloudForegroundConsent());
      expect(runtime.account, isNull);
      expect(
        await runtime.connect(CloudForegroundConsent(), () async => true),
        isTrue,
      );
      expect(state.readConfiguration().enabled, isFalse);
    },
  );

  testWidgets('recovery key clears on background', (tester) async {
    await runtime.connect(consent, () async => true);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CloudBackupPage(runtime: runtime),
      ),
    );
    await tester.scrollUntilVisible(
      find.byType(TextField),
      300,
      scrollable: find.byType(Scrollable),
    );
    await tester.enterText(find.byType(TextField), 'private-key-draft');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets(
    'disconnected page previews cloud capabilities but keeps them disabled',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CloudBackupPage(runtime: runtime),
        ),
      );
      final page = find.byType(CloudBackupPage);
      final l = planActL10n(tester.element(page));

      expect(find.byType(Card), findsWidgets);
      expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
      expect(find.byIcon(Icons.schedule_outlined), findsOneWidget);
      expect(
        tester.getSize(find.byType(Card).first).width,
        lessThanOrEqualTo(840),
      );
      expect(find.text(l.cloudForegroundBackupSection), findsOneWidget);
      expect(find.text(l.cloudForegroundRequiresConnection), findsOneWidget);
      expect(
        find.textContaining('multipart', findRichText: true),
        findsNothing,
      );

      final connect = find.widgetWithText(
        FilledButton,
        l.cloudForegroundConnect,
      );
      expect(tester.widget<FilledButton>(connect).onPressed, isNotNull);
      final activate = find.widgetWithText(
        FilledButton,
        l.cloudForegroundActivate,
      );
      expect(tester.widget<FilledButton>(activate).onPressed, isNull);
      final runNow = find.widgetWithText(
        OutlinedButton,
        l.cloudForegroundRunNow,
      );
      expect(tester.widget<OutlinedButton>(runNow).onPressed, isNull);
      await tester.scrollUntilVisible(
        find.text(l.cloudForegroundKeySection),
        250,
        scrollable: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      expect(find.text(l.cloudForegroundKeySection), findsOneWidget);
      expect(find.byIcon(Icons.key_outlined), findsOneWidget);
      final showKey = find.widgetWithText(
        OutlinedButton,
        l.cloudForegroundShowKey,
      );
      expect(tester.widget<OutlinedButton>(showKey).onPressed, isNull);
      await tester.scrollUntilVisible(
        find.text(l.cloudForegroundVersionsSection),
        250,
        scrollable: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      expect(find.text(l.cloudForegroundVersionsSection), findsOneWidget);
      expect(find.byIcon(Icons.restore_outlined), findsOneWidget);
      final browse = find.widgetWithText(
        OutlinedButton,
        l.cloudForegroundBrowse,
      );
      expect(tester.widget<OutlinedButton>(browse).onPressed, isNull);
      await tester.scrollUntilVisible(
        find.byType(TextField),
        250,
        scrollable: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      expect(find.text(l.cloudForegroundDisconnect), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'attestation starts unchecked; cancellation does not connect; explicit check connects',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CloudBackupPage(runtime: runtime),
        ),
      );
      await tester.tap(find.text('اتصال حساب شخصی'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isFalse,
      );
      final confirm = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(FilledButton),
      );
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.tap(find.text('انصراف'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(provider.connects, 0);
      expect(state.connectedAccounts(), isEmpty);
      await tester.tap(find.text('اتصال حساب شخصی'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(confirm);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(provider.connects, 1);
      expect(runtime.account, isNotNull);
      final l = planActL10n(tester.element(find.byType(CloudBackupPage)));
      await tester.scrollUntilVisible(
        find.text(l.cloudForegroundBrowse),
        300,
        scrollable: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      final browse = find.widgetWithText(
        OutlinedButton,
        l.cloudForegroundBrowse,
      );
      expect(browse, findsOneWidget);
      expect(tester.widget<OutlinedButton>(browse).onPressed, isNotNull);
      await tester.scrollUntilVisible(
        find.byType(TextField),
        200,
        scrollable: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
      final disconnect = find.widgetWithText(
        TextButton,
        l.cloudForegroundDisconnect,
      );
      await tester.scrollUntilVisible(
        disconnect,
        200,
        scrollable: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      expect(disconnect, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'sending activation journey starts unchecked, cancels without writes and activates explicitly',
    (tester) async {
      await runtime.connect(consent, () async => true);
      security.authenticated = true;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CloudBackupPage(runtime: runtime),
        ),
      );
      final activate = find.text('فعال‌سازی پشتیبان زمان‌بندی‌شده');
      await tester.ensureVisible(activate);
      await tester.tap(activate);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // Schedule starts unselected and the storage acknowledgement unchecked.
      expect(
        tester
            .widget<RadioGroup<CloudSchedule>>(
              find.byType(RadioGroup<CloudSchedule>),
            )
            .groupValue,
        isNull,
      );
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isFalse,
      );
      final proceed = find.widgetWithText(FilledButton, 'ادامه');
      expect(tester.widget<FilledButton>(proceed).onPressed, isNull);
      await tester.tap(find.text('انصراف'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(state.readConfiguration().enabled, isFalse);
      expect(keys.created, isEmpty);
      expect(scheduler.schedules, 0);

      await tester.tap(activate);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('هفتگی'));
      await tester.pump();
      await tester.ensureVisible(find.byType(SwitchListTile));
      await tester.pump();
      await tester.tap(find.byType(SwitchListTile));
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.ensureVisible(proceed);
      await tester.pump();
      await tester.tap(proceed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // Protected key surface shows the created root key exactly once.
      expect(find.byType(SelectableText), findsOneWidget);
      expect(find.text('کپی کلید'), findsOneWidget);
      await tester.tap(find.text('ذخیره کردم'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(keys.created, hasLength(1));
      final configuration = state.readConfiguration();
      expect(configuration.enabled, isTrue);
      expect(configuration.schedule, CloudSchedule.weekly);
      expect(configuration.unmeteredOnly, isFalse);
      expect(configuration.keyId, keys.retained);
      expect(scheduler.schedules, 1);
      expect(scheduler.enqueues, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
