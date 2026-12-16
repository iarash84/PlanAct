import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/data/android_cloud_key_vault.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('planact/cloud-key-vault');
  const keyId = 'AAAAAAAAAAAAAAAAAAAAAA';
  final calls = <MethodCall>[];
  late Future<Object?> Function(MethodCall) respond;
  late AndroidCloudKeyVault vault;
  setUp(() {
    calls.clear();
    vault = AndroidCloudKeyVault(channel: channel);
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
  final invalid = isA<CloudBackupFailure>().having(
    (failure) => failure.kind,
    'kind',
    CloudFailure.invalidData,
  );

  test('status returns only the non-secret retained identity', () async {
    respond = (_) async => {'keyId': keyId};
    expect(await vault.existingKeyId(), keyId);
    expect(calls.single.method, 'status');
    respond = (_) async => null;
    expect(await vault.existingKeyId(), isNull);
    respond = (_) async => {'keyId': 'short'};
    await expectLater(vault.existingKeyId(), throwsA(invalid));
    respond = (_) async => {'keyId': keyId, 'text': 'forbidden'};
    await expectLater(vault.existingKeyId(), throwsA(invalid));
  });

  test('create and load decode canonical 32-byte keys only', () async {
    respond = (_) async => {'text': cloudEncode(List.filled(32, 1))};
    final created = await vault.createRootKey(keyId: keyId);
    expect(created, Uint8List.fromList(List.filled(32, 1)));
    expect(calls.single.arguments, {'keyId': keyId});
    final loaded = await vault.loadForEncryption(keyId);
    expect(loaded, created);
    respond = (_) async => {'text': cloudEncode(List.filled(16, 1))};
    await expectLater(vault.loadForEncryption(keyId), throwsA(invalid));
    respond = (_) async => {'text': cloudEncode(List.filled(32, 1))};
    await expectLater(vault.createRootKey(keyId: 'short'), throwsA(invalid));
    expect(calls.where((call) => call.method == 'create'), hasLength(1));
  });

  test('reveal and copy map to their own fresh native journeys', () async {
    respond = (_) async => {'text': cloudEncode(List.filled(32, 2))};
    final revealed = await vault.revealWithFreshDeviceAuthentication(keyId);
    expect(revealed, Uint8List.fromList(List.filled(32, 2)));
    respond = (_) async => throw PlatformException(code: 'cancelled');
    await expectLater(
      vault.revealWithFreshDeviceAuthentication(keyId),
      throwsA(
        isA<CloudBackupFailure>().having(
          (failure) => failure.kind,
          'kind',
          CloudFailure.cancelled,
        ),
      ),
    );
    respond = (_) async => null;
    await vault.copyWithSeparateFreshAuthenticationAndWarning(keyId);
    expect(calls.last.method, 'copy');
    expect(calls.last.arguments, {'keyId': keyId});
  });

  test('device security gates and protected surface toggle', () async {
    respond = (_) async => true;
    expect(await vault.hasSecureDeviceLock(), isTrue);
    respond = (_) async => null;
    expect(await vault.authenticateActivation(), isTrue);
    respond = (_) async => throw PlatformException(code: 'cancelled');
    expect(await vault.authenticateActivation(), isFalse);
    respond = (_) async => null;
    final surface = await vault.openProtectedSurface();
    expect(calls.last.arguments, {'enable': true});
    await surface.close();
    expect(calls.last.arguments, {'enable': false});
    await surface.close();
    expect(calls.where((call) => call.method == 'secureScreen'), hasLength(2));
  });

  test('display text is canonical base64url without padding', () {
    final text = AndroidCloudKeyVault.displayText(
      Uint8List.fromList(List.filled(32, 7)),
    );
    expect(text, cloudEncode(List.filled(32, 7)));
    expect(text.contains('='), isFalse);
    expect(cloudDecode(text, maxBytes: 32, exactBytes: 32).length, 32);
  });
}
