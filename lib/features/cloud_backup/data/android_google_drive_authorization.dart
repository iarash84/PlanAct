import 'package:flutter/services.dart';

import '../application/cloud_backup_contracts.dart';

/// Isolated Android debug foundation, not a connected CloudBackupProvider.
/// No token, account identity, consent or scheduling state crosses this bridge.
class AndroidGoogleDriveAuthorization {
  const AndroidGoogleDriveAuthorization();

  static const _channel = MethodChannel('planact/cloud-google-authorization');

  /// True means app-data authorization only; false means user cancellation.
  /// Neither result establishes personal-account eligibility or a connection.
  Future<bool> requestAppDataAuthorization() async {
    try {
      final result = await _channel.invokeMethod<Object?>(
        'requestAppDataAuthorization',
      );
      if (result == null) return false;
      if (result != 'authorizedNotConnected') {
        throw const CloudBackupFailure(CloudFailure.invalidData);
      }
      return true;
    } on MissingPluginException {
      throw const CloudBackupFailure(CloudFailure.incompatible);
    } on PlatformException catch (error) {
      final kind = switch (error.code) {
        'cancelled' => CloudFailure.cancelled,
        'temporary' => CloudFailure.temporary,
        'deviceLocked' => CloudFailure.deviceLocked,
        'stale' => CloudFailure.stale,
        'incompatible' => CloudFailure.incompatible,
        'invalidData' => CloudFailure.invalidData,
        _ => CloudFailure.authorization,
      };
      throw CloudBackupFailure(kind);
    }
  }
}
