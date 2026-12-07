import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/backup/domain/backup_package.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/data/cloud_envelope_codec.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_operational_state.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';
import 'package:planact/features/cloud_backup/domain/cloud_retention.dart';
import 'package:sqlite3/sqlite3.dart';

String id(int value) => cloudEncode(List.filled(16, value));
final time = DateTime.utc(2026, 12, 2, 10, 0, 0, 123);
final root = Uint8List.fromList(List.generate(32, (i) => i));
final payload = Uint8List.fromList(utf8.encode('synthetic redacted snapshot'));

class TestRandom implements CloudRandomSource {
  int next = 0;
  @override
  Uint8List bytes(int length) =>
      Uint8List.fromList(List.generate(length, (_) => next++ % 256));
}

class TestRegistry implements CloudParameterRegistry {
  final headers = <CloudHeader>[];
  @override
  Future<void> reserve(CloudHeader header) async {
    if (headers.any(
      (h) =>
          h.backupId == header.backupId ||
          h.salt == header.salt ||
          h.nonce == header.nonce,
    )) {
      throw const CloudFormatException();
    }
    headers.add(header);
  }
}

void main() {
  test(
    'retention is collection-scoped, seven successes and new proof required',
    () {
      final objects = List.generate(
        10,
        (i) => CloudCompletedBackup(
          backupId: id(i + 10),
          collectionId: id(2),
          createdAt: time.add(Duration(days: i)),
          objectId: 'object$i',
        ),
      );
      objects.add(
        CloudCompletedBackup(
          backupId: id(30),
          collectionId: id(9),
          createdAt: time,
          objectId: 'other-installation',
        ),
      );
      final candidates = cloudRetentionCandidates(
        currentCollectionId: id(2),
        newlyVerifiedBackupId: id(19),
        completed: objects,
      );
      expect(candidates.map((b) => b.backupId).toSet(), {
        id(10),
        id(11),
        id(12),
      });
      expect(
        () => cloudRetentionCandidates(
          currentCollectionId: id(2),
          newlyVerifiedBackupId: id(99),
          completed: objects,
        ),
        throwsA(isA<CloudFormatException>()),
      );
      expect(
        cloudRetentionCandidates(
          currentCollectionId: id(2),
          newlyVerifiedBackupId: id(10),
          completed: objects,
        ).any((b) => b.backupId == id(10)),
        false,
      );
    },
  );
  group('strict cloud envelope', () {
    late CloudEnvelopeCodec codec;
    late TestRegistry registry;
    Future<Uint8List> encrypt() => codec.encrypt(
      plaintext: payload,
      rootKey: root,
      collectionId: id(2),
      keyId: id(3),
      schemaVersion: 22,
      appVersion: '0.2.9+20',
      createdAt: time,
    );
    setUp(() {
      registry = TestRegistry();
      codec = CloudEnvelopeCodec(
        validatorMaxPayloadBytes: const BackupValidator(
          currentSchemaVersion: 22,
        ).maxPayloadBytes,
        registry: registry,
        random: TestRandom(),
      );
    });
    test('round trip, independent format, exact header order and random sizes', () async {
      final wire = await encrypt();
      final restored = await codec.decrypt(wire, root);
      expect(restored.plaintext, payload);
      final outer = jsonDecode(utf8.decode(wire)) as Map;
      expect(outer.keys, ['header', 'ciphertext', 'tag']);
      // Independent Node/OpenSSL hkdfSync + createCipheriv AES-256-GCM vector.
      expect(outer['ciphertext'], 'dqCkGWT7TVwvngb_TKxEpn44R_SOC49JUObs');
      expect(outer['tag'], 'sd_iDXUZ-G8bB3StKZRbqg');
      final header = cloudDecode(
        outer['header'] as String,
        maxBytes: cloudHeaderLimit,
      );
      expect(
        (jsonDecode(utf8.decode(header)) as Map).keys,
        CloudHeader.members,
      );
      expect(restored.header.createdAt, time);
      expect(codec.maxPayloadBytes, 50 * 1024 * 1024);
      expect(() => BackupPackage.decode(utf8.decode(wire)), throwsA(anything));
      expect(
        registry.headers.single.backupId,
        cloudEncode(List.generate(16, (i) => i)),
      );
      expect(
        registry.headers.single.salt,
        cloudEncode(List.generate(32, (i) => i + 16)),
      );
      expect(
        registry.headers.single.nonce,
        cloudEncode(List.generate(12, (i) => i + 48)),
      );
    });
    test(
      'wrong key and corruption of every outer component rejected',
      () async {
        final wire = await encrypt();
        await expectLater(
          codec.decrypt(wire, Uint8List(32)),
          throwsA(isA<CloudFormatException>()),
        );
        final outer = jsonDecode(utf8.decode(wire)) as Map<String, dynamic>;
        for (final field in outer.keys) {
          final changed = Map<String, dynamic>.from(outer);
          final bytes = cloudDecode(
            changed[field] as String,
            maxBytes: cloudWireLimit,
          );
          bytes[0] ^= 1;
          changed[field] = cloudEncode(bytes);
          await expectLater(
            codec.decrypt(
              Uint8List.fromList(utf8.encode(jsonEncode(changed))),
              root,
            ),
            throwsA(isA<CloudFormatException>()),
          );
        }
      },
    );
    test(
      'every header member is authenticated, even otherwise valid changes',
      () async {
        final wire = await encrypt();
        final outer = jsonDecode(utf8.decode(wire)) as Map<String, dynamic>;
        final original = jsonDecode(
          utf8.decode(
            cloudDecode(outer['header'] as String, maxBytes: cloudHeaderLimit),
          ),
        ) as Map<String, dynamic>;
        for (final field in original.keys) {
          final changed = Map<String, dynamic>.from(original);
          final value = changed[field];
          changed[field] = value is int ? value + 1 : '${value}x';
          if (['backupId', 'collectionId', 'keyId'].contains(field)) {
            changed[field] = id(8);
          }
          if (field == 'salt') changed[field] = cloudEncode(List.filled(32, 8));
          if (field == 'nonce') {
            changed[field] = cloudEncode(List.filled(12, 8));
          }
          if (field == 'createdAt') changed[field] = '2026-12-03T10:00:00.123Z';
          final envelope = Map<String, dynamic>.from(outer);
          envelope['header'] = cloudEncode(utf8.encode(jsonEncode(changed)));
          await expectLater(
            codec.decrypt(
              Uint8List.fromList(utf8.encode(jsonEncode(envelope))),
              root,
            ),
            throwsA(isA<CloudFormatException>()),
            reason: field,
          );
        }
        // A semantically identical header with different bytes must not authenticate.
        outer['header'] = cloudEncode(utf8.encode(' ${jsonEncode(original)}'));
        await expectLater(
          codec.decrypt(
            Uint8List.fromList(utf8.encode(jsonEncode(outer))),
            root,
          ),
          throwsA(isA<CloudFormatException>()),
        );
      },
    );
    test('duplicate including escaped alias, unknown, wrong type and nested rejected', () {
      for (final text in [
        '{"a":"x","a":"y"}',
        '{"a":"x","\\u0061":"y"}',
        '{"a":"x","c":"y"}',
        '{"a":"x","b":{}}',
        '{"a":"x","b":true}',
        '{"a":"x","b":1.0}',
        '{"a":"x","b":"y"} trailing',
      ]) {
        expect(
          () => cloudObject(text, {'a', 'b'}),
          throwsA(isA<CloudFormatException>()),
        );
      }
    });
    test('noncanonical encodings and key lengths rejected', () {
      for (final text in ['AA=', 'AA==', 'AB', 'A+', 'A/', 'A', ' A']) {
        expect(
          () => cloudDecode(text, maxBytes: 32),
          throwsA(isA<CloudFormatException>()),
        );
      }
      expect(
        () => cloudDecode(
          cloudEncode(List.filled(31, 0)),
          maxBytes: 32,
          exactBytes: 32,
        ),
        throwsA(isA<CloudFormatException>()),
      );
    });
    test(
      'limits enforced before encryption and broken randomness rejected',
      () async {
        codec = CloudEnvelopeCodec(
          validatorMaxPayloadBytes: 4,
          registry: registry,
          random: TestRandom(),
        );
        await expectLater(encrypt(), throwsA(isA<CloudFormatException>()));
        expect(registry.headers, isEmpty);
        codec = CloudEnvelopeCodec(
          validatorMaxPayloadBytes: 100,
          registry: registry,
          random: TestRandom(),
        );
        await encrypt();
        codec = CloudEnvelopeCodec(
          validatorMaxPayloadBytes: 100,
          registry: registry,
          random: TestRandom(),
        );
        await expectLater(encrypt(), throwsA(isA<CloudFormatException>()));
        expect(
          () => CloudHeader.decode(List.filled(cloudHeaderLimit + 1, 32)),
          throwsA(isA<CloudFormatException>()),
        );
        expect(
          () => CloudHeader(
            backupId: id(1),
            collectionId: id(2),
            keyId: id(3),
            salt: cloudEncode(List.filled(32, 1)),
            nonce: cloudEncode(List.filled(12, 1)),
            schemaVersion: 22,
            appVersion: 'a',
            createdAt: time,
            payloadBytes: cloudPlaintextLimit + 1,
          ),
          throwsA(isA<CloudFormatException>()),
        );
      },
    );
    test('secure random has correct independent output sizes', () {
      final random = SecureCloudRandom();
      final values = List.generate(64, (_) => cloudEncode(random.bytes(32)));
      expect(values.toSet().length, 64);
      expect(random.bytes(16).length, 16);
      expect(random.bytes(12).length, 12);
    });
  });

  group('separate operational SQLite', () {
    late Directory dir;
    late File file, personal;
    late SqliteCloudOperationalState store;
    late DateTime clock;
    const account = CloudAccount(
      CloudProvider.googleDrive,
      'secure_account_ref',
    );
    void activate([int collection = 2]) {
      store.activate(
        expectedGeneration: store.readConfiguration().generation,
        account: account,
        collectionId: id(collection),
        keyId: id(3),
        schedule: CloudSchedule.daily,
        unmeteredOnly: true,
        separateStorageAcknowledged: true,
        secureDeviceLock: true,
      );
    }

    Future<CloudHeader> reserve([int seed = 4]) async {
      final h = CloudHeader(
        backupId: id(seed),
        collectionId: id(2),
        keyId: id(3),
        salt: cloudEncode(List.filled(32, seed)),
        nonce: cloudEncode(List.filled(12, seed)),
        schemaVersion: 22,
        appVersion: 'test',
        createdAt: time,
        payloadBytes: payload.length,
      );
      await store.reserve(h);
      return h;
    }

    int generation() => store.readConfiguration().generation;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('planact_cloud_test_');
      file = File('${dir.path}/cloud.sqlite');
      personal = File('${dir.path}/personal.sqlite')
        ..writeAsStringSync('untouched');
      clock = time;
      store = SqliteCloudOperationalState.open(
        file: file,
        personalDatabase: personal,
        installationId: id(1),
        clock: () => clock,
      );
    });
    tearDown(() {
      store.close();
      dir.deleteSync(recursive: true);
    });
    test('disabled/unselected default, cold reopen, private state and no personal writes', () {
      expect(store.readConfiguration().enabled, false);
      expect(store.readConfiguration().schedule, null);
      expect(store.readConfiguration().unmeteredOnly, true);
      store.connect(account, expectedGeneration: 0);
      activate();
      store.close();
      store = SqliteCloudOperationalState.open(
        file: file,
        personalDatabase: personal,
        installationId: id(1),
        clock: () => clock,
      );
      expect(store.readConfiguration().enabled, true);
      expect(store.readConfiguration().schedule, CloudSchedule.daily);
      expect(store.connectedAccounts().single.accountRef, account.accountRef);
      expect(personal.readAsStringSync(), 'untouched');
    });
    test(
      'duplicate parameters persist across reopen and rollback safely',
      () async {
        store.connect(account, expectedGeneration: 0);
        activate();
        final h = await reserve();
        store.close();
        store = SqliteCloudOperationalState.open(
          file: file,
          personalDatabase: personal,
          installationId: id(1),
          clock: () => clock,
        );
        await expectLater(store.reserve(h), throwsA(isA<CloudBackupFailure>()));
        await reserve(5);
      },
    );
    test(
      'only full matching download permits completion, retry identical bytes',
      () async {
        store.connect(account, expectedGeneration: 0);
        activate();
        final h = await reserve();
        final g = generation();
        store.begin(
          backupId: h.backupId,
          expectedGeneration: g,
          owner: 'worker1',
          now: time,
        );
        store.markPrepared(
          backupId: h.backupId,
          generation: g,
          owner: 'worker1',
          now: time,
          wireBytes: payload.length,
          sha256: crypto.sha256.convert(payload).toString(),
          stagedFileRef: 'staged_1',
        );
        expect(
          () => store.markCompleted(
            backupId: h.backupId,
            generation: g,
            owner: 'worker1',
            now: time,
          ),
          throwsA(isA<CloudBackupFailure>()),
        );
        for (final bytes in [
          payload.sublist(1),
          [...payload, 0],
          List.filled(payload.length, 0),
        ]) {
          await expectLater(
            store.verifyRemoteBytes(
              backupId: h.backupId,
              generation: g,
              owner: 'worker1',
              now: time,
              remoteObjectId: 'remote1',
              bytes: Stream.value(bytes),
            ),
            throwsA(isA<CloudBackupFailure>()),
          );
          expect(store.operation(h.backupId)!.stage, 'prepared');
        }
        await store.verifyRemoteBytes(
          backupId: h.backupId,
          generation: g,
          owner: 'worker1',
          now: time,
          remoteObjectId: 'remote1',
          bytes: Stream.fromIterable([
            payload.sublist(0, 2),
            payload.sublist(2),
          ]),
        );
        store.markCompleted(
          backupId: h.backupId,
          generation: g,
          owner: 'worker1',
          now: time,
        );
        expect(store.operation(h.backupId)!.stage, 'completed');
      },
    );
    test(
      'two connections reject overlap, stale owner and expired lease',
      () async {
        store.connect(account, expectedGeneration: 0);
        activate();
        final h = await reserve();
        final h2 = await reserve(5);
        final g = generation();
        store.begin(
          backupId: h.backupId,
          expectedGeneration: g,
          owner: 'worker1',
          now: time,
        );
        final second = SqliteCloudOperationalState.open(
          file: file,
          personalDatabase: personal,
          installationId: id(1),
          clock: () => clock,
        );
        try {
          expect(
            () => second.begin(
              backupId: h2.backupId,
              expectedGeneration: g,
              owner: 'worker2',
              now: time,
            ),
            throwsA(isA<CloudBackupFailure>()),
          );
          expect(
            () => second.takeOverAfterNativeAdmission(
              backupId: h.backupId,
              generation: g,
              previousOwner: 'worker1',
              newOwner: 'worker2',
              now: time,
            ),
            throwsA(isA<CloudBackupFailure>()),
          );
          clock = time.add(const Duration(minutes: 16));
          second.takeOverAfterNativeAdmission(
            backupId: h.backupId,
            generation: g,
            previousOwner: 'worker1',
            newOwner: 'worker2',
            now: clock,
          );
          expect(
            () => store.heartbeat(
              backupId: h.backupId,
              generation: g,
              owner: 'worker1',
              now: clock,
            ),
            throwsA(isA<CloudBackupFailure>()),
          );
          second.heartbeat(
            backupId: h.backupId,
            generation: g,
            owner: 'worker2',
            now: clock,
          );
        } finally {
          second.close();
        }
      },
    );
    test(
      'restore invalidates in-flight network and needs fresh collection',
      () async {
        store.connect(account, expectedGeneration: 0);
        activate();
        final h = await reserve();
        final g = generation();
        store.begin(
          backupId: h.backupId,
          expectedGeneration: g,
          owner: 'worker1',
          now: time,
        );
        store.markPrepared(
          backupId: h.backupId,
          generation: g,
          owner: 'worker1',
          now: time,
          wireBytes: payload.length,
          sha256: crypto.sha256.convert(payload).toString(),
          stagedFileRef: 'staged_1',
        );
        final stream = StreamController<List<int>>();
        final verify = store.verifyRemoteBytes(
          backupId: h.backupId,
          generation: g,
          owner: 'worker1',
          now: time,
          remoteObjectId: 'remote',
          bytes: stream.stream,
        );
        final assertion = expectLater(
          verify,
          throwsA(isA<CloudBackupFailure>()),
        );
        store.invalidateAfterRestore(expectedGeneration: g);
        stream.add(payload);
        await stream.close();
        await assertion;
        expect(store.readConfiguration().enabled, false);
        expect(store.readConfiguration().keyId, id(3));
        expect(() => activate(), throwsA(isA<CloudBackupFailure>()));
        activate(6);
      },
    );
    test(
      'cache and status survive reopen; expiry releases stale operation',
      () async {
        store.connect(account, expectedGeneration: 0);
        activate();
        final h = await reserve();
        final g = generation();
        store.cacheObjects(
          account,
          [
            CloudRemoteObject(
              objectId: 'remote',
              backupId: h.backupId,
              collectionId: id(2),
              bytes: 42,
            ),
          ],
          expectedGeneration: g,
          observedAt: time,
        );
        store.begin(
          backupId: h.backupId,
          expectedGeneration: g,
          owner: 'worker1',
          now: time,
        );
        store.markPrepared(
          backupId: h.backupId,
          generation: g,
          owner: 'worker1',
          now: time,
          wireBytes: payload.length,
          sha256: crypto.sha256.convert(payload).toString(),
          stagedFileRef: 'staged_1',
        );
        store.close();
        store = SqliteCloudOperationalState.open(
          file: file,
          personalDatabase: personal,
          installationId: id(1),
          clock: () => clock,
        );
        expect(store.cachedObjects(account).single.objectId, 'remote');
        expect(
          store.readConfiguration().lastAttempt,
          time.subtract(Duration(microseconds: time.microsecond)),
        );
        expect(store.readConfiguration().lastSuccess, null);
        expect(
          store.expireAfterNativeAdmission(
            expectedGeneration: g,
            now: time.add(const Duration(hours: 23)),
          ),
          isEmpty,
        );
        expect(
          store.expireAfterNativeAdmission(
            expectedGeneration: g,
            now: time.add(const Duration(hours: 24)),
          ),
          ['staged_1'],
        );
        final h2 = await reserve(5);
        store.begin(
          backupId: h2.backupId,
          expectedGeneration: g,
          owner: 'worker2',
          now: time.add(const Duration(hours: 24)),
        );
        store.disconnect(account.provider, expectedGeneration: g);
        expect(store.readConfiguration().enabled, false);
        expect(store.readConfiguration().keyId, id(3));
        expect(store.operation(h2.backupId)!.stage, 'invalidated');
      },
    );
    test(
      'unknown schema, corrupt and personal DB rejected without recreation',
      () {
        expect(
          () => SqliteCloudOperationalState.open(
            file: personal,
            personalDatabase: personal,
            installationId: id(1),
          ),
          throwsA(isA<CloudBackupFailure>()),
        );
        final future = File('${dir.path}/future.sqlite');
        final db = sqlite3.open(future.path);
        db.execute('PRAGMA user_version=2');
        db.close();
        expect(
          () => SqliteCloudOperationalState.open(
            file: future,
            personalDatabase: personal,
            installationId: id(1),
          ),
          throwsA(isA<CloudBackupFailure>()),
        );
        final check = sqlite3.open(future.path);
        expect(check.select('PRAGMA user_version').single.values.single, 2);
        check.close();
        final corrupt = File('${dir.path}/corrupt.sqlite')
          ..writeAsStringSync('invalid');
        expect(
          () => SqliteCloudOperationalState.open(
            file: corrupt,
            personalDatabase: personal,
            installationId: id(1),
          ),
          throwsA(isA<CloudBackupFailure>()),
        );
        expect(corrupt.readAsStringSync(), 'invalid');
      },
    );
  });
}
