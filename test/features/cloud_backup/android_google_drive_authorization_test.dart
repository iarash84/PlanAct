import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/data/android_google_drive_authorization.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('planact/cloud-google-authorization');
  const bridge = AndroidGoogleDriveAuthorization();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'requests no identifiers, tokens, client IDs or configurable scopes',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'requestAppDataAuthorization');
        expect(call.arguments, isNull);
        return 'authorizedNotConnected';
      });
      expect(await bridge.requestAppDataAuthorization(), isTrue);
    },
  );

  test('cancel does not produce an authorized or connected result', () async {
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    expect(await bridge.requestAppDataAuthorization(), isFalse);
  });

  for (final value in <Object>[
    true,
    'connected',
    {'accessToken': 'synthetic'},
  ]) {
    test('rejects unexpected native response $value', () async {
      messenger.setMockMethodCallHandler(channel, (_) async => value);
      await expectLater(
        bridge.requestAppDataAuthorization(),
        throwsA(
          isA<CloudBackupFailure>().having(
            (e) => e.kind,
            'kind',
            CloudFailure.invalidData,
          ),
        ),
      );
    });
  }

  for (final kind in <CloudFailure>[
    CloudFailure.cancelled,
    CloudFailure.temporary,
    CloudFailure.deviceLocked,
    CloudFailure.stale,
    CloudFailure.incompatible,
    CloudFailure.invalidData,
    CloudFailure.authorization,
  ]) {
    test('maps ${kind.name} without leaking native details', () async {
      messenger.setMockMethodCallHandler(channel, (_) async {
        throw PlatformException(
          code: kind.name,
          message: 'private native detail',
        );
      });
      await expectLater(
        bridge.requestAppDataAuthorization(),
        throwsA(
          isA<CloudBackupFailure>()
              .having((e) => e.kind, 'kind', kind)
              .having(
                (e) => e.toString(),
                'safe message',
                isNot(contains('private')),
              ),
        ),
      );
    });
  }

  test('unsupported platform fails closed', () async {
    await expectLater(
      bridge.requestAppDataAuthorization(),
      throwsA(
        isA<CloudBackupFailure>().having(
          (e) => e.kind,
          'kind',
          CloudFailure.incompatible,
        ),
      ),
    );
  });
}
