import 'package:flutter/services.dart';

import '../application/cloud_backup_contracts.dart';
import '../application/cloud_backup_settings.dart';
import '../application/foreground_cloud_backup.dart';
import '../domain/cloud_format.dart';

/// Foreground key journeys and background encryption loads over the native
/// Keystore-backed vault. Reveal and copy each perform a fresh, separate
/// native device authentication; no key text or raw key is ever logged and
/// nothing is persisted outside the vault. The raw key crosses the channel
/// only for the approved encryption path and is zeroed after use.
class AndroidCloudKeyVault
    implements CloudSecretStore, CloudActivationSecurity, CloudKeyManagement {
  AndroidCloudKeyVault({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('planact/cloud-key-vault');

  final MethodChannel _channel;

  Future<Object?> _invoke(String method, [Map<String, Object>? args]) async {
    try {
      return await _channel.invokeMethod<Object?>(method, args);
    } on MissingPluginException {
      throw const CloudBackupFailure(CloudFailure.incompatible);
    } on PlatformException catch (error) {
      throw CloudBackupFailure(switch (error.code) {
        'cancelled' => CloudFailure.cancelled,
        'deviceLocked' => CloudFailure.deviceLocked,
        'keyMissing' => CloudFailure.keyMissing,
        'stale' => CloudFailure.stale,
        'busy' => CloudFailure.temporary,
        'invalidData' => CloudFailure.invalidData,
        _ => CloudFailure.incompatible,
      });
    }
  }

  void _checkId(String keyId) {
    if (keyId.length != 22) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
  }

  Uint8List _decodeText(Object? value) {
    if (value is! Map || value.keys.any((key) => key != 'text')) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    final text = value['text'];
    if (text is! String) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    try {
      return cloudDecode(text, maxBytes: 32, exactBytes: 32);
    } on CloudFormatException {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
  }

  /// Non-secret identity of a retained root key, or null when this
  /// installation never provisioned one. Never creates or rotates a key.
  @override
  Future<String?> existingKeyId() async {
    final value = await _invoke('status');
    if (value == null) return null;
    if (value is! Map || value.keys.any((key) => key != 'keyId')) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    final keyId = value['keyId'];
    if (keyId is! String) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    _checkId(keyId);
    return keyId;
  }

  /// Canonical base64url display text without padding, never re-encoded.
  static String displayText(Uint8List key) => cloudEncode(key);
  @override
  Future<Uint8List> createRootKey({required String keyId}) async {
    _checkId(keyId);
    return _decodeText(await _invoke('create', {'keyId': keyId}));
  }

  @override
  Future<Uint8List> loadForEncryption(String keyId) async {
    _checkId(keyId);
    return _decodeText(await _invoke('load', {'keyId': keyId}));
  }

  @override
  Future<Uint8List> revealWithFreshDeviceAuthentication(String keyId) async {
    _checkId(keyId);
    return _decodeText(await _invoke('reveal', {'keyId': keyId}));
  }

  @override
  Future<void> copyWithSeparateFreshAuthenticationAndWarning(
    String keyId,
  ) async {
    _checkId(keyId);
    await _invoke('copy', {'keyId': keyId});
  }

  /// Fresh device credential confirmation used as the activation security
  /// event; cancellation is reported, never silently accepted.
  @override
  Future<bool> authenticateActivation() async {
    try {
      await _invoke('authenticate');
      return true;
    } on CloudBackupFailure catch (failure) {
      if (failure.kind == CloudFailure.cancelled) return false;
      rethrow;
    }
  }

  @override
  Future<bool> hasSecureDeviceLock() async =>
      await _invoke('deviceSecure') == true;

  /// Protects the sensitive surface from screenshots and recents while the
  /// returned guard is open; the caller must close it in a `finally`.
  @override
  Future<CloudProtectedSurface> openProtectedSurface() async {
    await _invoke('secureScreen', {'enable': true});
    return SecureKeySurface(_channel);
  }
}

/// Native FLAG_SECURE guard. Closing must never mask the primary outcome.
class SecureKeySurface implements CloudProtectedSurface {
  SecureKeySurface(this._channel);
  final MethodChannel _channel;
  bool _released = false;

  @override
  Future<void> close() async {
    if (_released) return;
    _released = true;
    try {
      await _channel.invokeMethod<Object?>('secureScreen', {'enable': false});
    } on PlatformException {
      // The vault surfaces stay closed only while this guard is open.
    }
  }
}
