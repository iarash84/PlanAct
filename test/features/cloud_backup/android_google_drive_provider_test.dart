import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/data/android_google_drive_provider.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('planact/cloud-google-drive');
  const reference = '01234567-89ab-cdef-0123-456789abcdef';
  const account = CloudAccount(CloudProvider.googleDrive, reference);
  final header = CloudHeader(
    backupId: cloudEncode(List.filled(16, 1)),
    collectionId: cloudEncode(List.filled(16, 2)),
    keyId: cloudEncode(List.filled(16, 3)),
    salt: cloudEncode(List.filled(32, 4)),
    nonce: cloudEncode(List.filled(12, 5)),
    schemaVersion: 22,
    appVersion: 'test',
    createdAt: DateTime.utc(2026, 12, 15),
    payloadBytes: 1,
  );
  final calls = <MethodCall>[];
  late Future<Object?> Function(MethodCall) respond;
  late AndroidGoogleDriveProvider provider;
  setUp(() {
    calls.clear();
    provider = AndroidGoogleDriveProvider(
      channel: channel,
      attestPersonalAccount: () async => true,
      existingAccountRef: () => reference,
    );
    respond = (_) async => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) {
          calls.add(call);
          return respond(call);
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
  Map<String, Object> remote(int length) => {
    'objectId': 'remote',
    'backupId': header.backupId,
    'collectionId': header.collectionId,
    'bytes': length,
  };
  CloudRemoteObject object(int length) => CloudRemoteObject(
    objectId: 'remote',
    backupId: header.backupId,
    collectionId: header.collectionId,
    bytes: length,
  );
  final invalid = isA<CloudBackupFailure>().having(
    (failure) => failure.kind,
    'kind',
    CloudFailure.invalidData,
  );

  test('no native call without explicit personal attestation', () async {
    final declined = AndroidGoogleDriveProvider(
      attestPersonalAccount: () async => false,
    );
    expect(await declined.connectPersonalAccount(), isNull);
    expect(calls, isEmpty);
  });
  test(
    'reconnect sends only attestation and opaque retained reference',
    () async {
      respond = (_) async => {'accountRef': reference};
      expect((await provider.connectPersonalAccount())!.accountRef, reference);
      expect(calls.single.arguments, {
        'personalAccountAttested': true,
        'accountRef': reference,
      });
    },
  );
  test('cancelled connect is not a connection', () async {
    respond = (_) async => throw PlatformException(code: 'cancelled');
    expect(await provider.connectPersonalAccount(), isNull);
  });
  test('rejects unexpected native identity/token fields', () async {
    respond = (_) async => {
      'accountRef': reference,
      'accessToken': 'forbidden',
    };
    await expectLater(provider.connectPersonalAccount(), throwsA(invalid));
  });
  test('rejects switched account and malformed remote metadata', () async {
    respond = (_) async => {
      'accountRef': '11234567-89ab-cdef-0123-456789abcdef',
    };
    await expectLater(provider.connectPersonalAccount(), throwsA(invalid));
    respond = (_) async => {
      'objects': [remote(0)],
    };
    await expectLater(provider.list(account), throwsA(invalid));
  });
  test('maps authorization failure without leaking native details', () async {
    respond = (_) async => throw PlatformException(
      code: 'authorization',
      message: 'private native details',
    );
    await expectLater(
      provider.list(account),
      throwsA(
        isA<CloudBackupFailure>().having(
          (f) => f.toString(),
          'public error',
          'CloudBackupFailure(authorization)',
        ),
      ),
    );
  });
  test(
    'upload chunks exact bytes with offsets and SHA, deletes staging',
    () async {
      final wire = Uint8List.fromList(List.generate(70000, (i) => i % 256));
      respond = (call) async => switch (call.method) {
        'stageCreate' => {'stagedRef': reference},
        'upload' => remote(wire.length),
        _ => null,
      };
      final result = await provider.upload(
        account,
        operationId: 'operation',
        header: header,
        length: wire.length,
        bytes: Stream.value(wire),
        owner: 'worker',
        configGeneration: 7,
      );
      expect(result.bytes, wire.length);
      final append = calls.where((c) => c.method == 'stageAppend').toList();
      expect((append[0].arguments as Map)['offset'], 0);
      expect((append[1].arguments as Map)['offset'], 65536);
      expect((append[0].arguments as Map)['bytes'], wire.sublist(0, 65536));
      expect((append[1].arguments as Map)['bytes'], wire.sublist(65536));
      final upload =
          calls.singleWhere((c) => c.method == 'upload').arguments as Map;
      expect(upload['sha256'], crypto.sha256.convert(wire).toString());
      expect(upload['owner'], 'worker');
      expect(upload['configGeneration'], 7);
      expect(upload['backupId'], header.backupId);
      expect(upload.containsKey('path'), isFalse);
      expect(calls.last.method, 'stageDelete');
    },
  );
  test(
    'short or oversized upload never reaches network and cleans up',
    () async {
      respond = (call) async =>
          call.method == 'stageCreate' ? {'stagedRef': reference} : null;
      for (final bytes in [
        [1],
        [1, 2, 3],
      ]) {
        await expectLater(
          provider.upload(
            account,
            operationId: 'operation',
            header: header,
            length: 2,
            bytes: Stream.value(bytes),
            owner: 'worker',
            configGeneration: 7,
          ),
          throwsA(invalid),
        );
        expect(calls.last.method, 'stageDelete');
      }
      expect(calls.any((call) => call.method == 'upload'), isFalse);
    },
  );
  test(
    'full download is bound to publication and verified again natively',
    () async {
      final wire = Uint8List.fromList([1, 2, 3]);
      respond = (call) async => switch (call.method) {
        'download' => {'stagedRef': reference},
        'stageRead' =>
          (call.arguments as Map)['offset'] == 0 ? wire : Uint8List(0),
        'publish' => remote(3),
        _ => null,
      };
      await expectLater(
        provider.publishCompletion(
          account,
          object(3),
          owner: 'worker',
          configGeneration: 7,
          backupId: header.backupId,
        ),
        throwsA(invalid),
      );
      expect(
        await provider.download(account, object(3)).expand((b) => b).toList(),
        wire,
      );
      expect(calls.last.method, 'stageDelete');
      await provider.publishCompletion(
        account,
        object(3),
        owner: 'worker',
        configGeneration: 7,
        backupId: header.backupId,
      );
      expect(
        (calls.last.arguments as Map)['sha256'],
        crypto.sha256.convert(wire).toString(),
      );
      expect((calls.last.arguments as Map)['owner'], 'worker');
      expect((calls.last.arguments as Map)['configGeneration'], 7);
      expect((calls.last.arguments as Map)['backupId'], header.backupId);
      await expectLater(
        provider.publishCompletion(
          account,
          object(3),
          owner: 'worker',
          configGeneration: 7,
          backupId: header.backupId,
        ),
        throwsA(invalid),
      );
    },
  );
  test(
    'truncated download cannot publish and always deletes staging',
    () async {
      respond = (call) async => switch (call.method) {
        'download' => {'stagedRef': reference},
        'stageRead' => Uint8List(0),
        _ => null,
      };
      await expectLater(
        provider.download(account, object(3)).drain<void>(),
        throwsA(invalid),
      );
      expect(calls.last.method, 'stageDelete');
      await expectLater(
        provider.publishCompletion(
          account,
          object(3),
          owner: 'worker',
          configGeneration: 7,
          backupId: header.backupId,
        ),
        throwsA(invalid),
      );
    },
  );
  test('oversized native chunk fails closed', () async {
    respond = (call) async => switch (call.method) {
      'download' => {'stagedRef': reference},
      'stageRead' => Uint8List(65537),
      _ => null,
    };
    await expectLater(
      provider.download(account, object(70000)).drain<void>(),
      throwsA(invalid),
    );
    expect(calls.last.method, 'stageDelete');
  });
}
