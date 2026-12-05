import 'dart:typed_data';

import '../../backup/application/backup_service.dart';
import '../application/cloud_backup_contracts.dart';
import '../domain/cloud_format.dart';

/// Reuses the manual adapter's strict SQLite validator and safe replacement.
/// The snapshot callback must return an owned redacted SQLite snapshot; only
/// snapshot creation holds the native exclusive boundary, never encryption or
/// provider transfer. Construction does not grant native admission.
class SqliteCloudSnapshot implements CloudSnapshotPort, CloudRestorePort {
  const SqliteCloudSnapshot({
    required this.boundary,
    required this.validation,
    required this.service,
    required this.redactedSnapshot,
  });

  final CloudDatabaseBoundary boundary;
  final BackupPayloadValidation validation;
  final BackupService service;
  final Future<Uint8List> Function() redactedSnapshot;

  @override
  int get maxPayloadBytes => service.validator.maxPayloadBytes;

  @override
  Future<Uint8List> createValidatedRedactedSnapshot() =>
      boundary.withExclusiveSnapshotBoundary((_) async {
        final payload = await redactedSnapshot();
        try {
          _checkLength(payload);
          await validation.validatePayload(payload);
          return payload;
        } catch (_) {
          payload.fillRange(0, payload.length, 0);
          rethrow;
        }
      });

  void _checkLength(Uint8List payload) {
    if (payload.isEmpty ||
        payload.length > maxPayloadBytes ||
        payload.length > cloudPlaintextLimit) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
  }

  @override
  Future<void> validateCandidate(
    Uint8List plaintext,
    CloudHeader header,
  ) async {
    _checkLength(plaintext);
    if (header.payloadBytes != plaintext.length ||
        header.schemaVersion <= 0 ||
        header.schemaVersion > service.validator.currentSchemaVersion) {
      throw const CloudBackupFailure(CloudFailure.incompatible);
    }
    await validation.validatePayload(plaintext);
  }

  /// Caller owns the foreground exclusive boundary and has invalidated jobs.
  /// BackupService validates again before safety snapshot or live replacement.
  @override
  Future<void> replaceValidated(Uint8List plaintext) =>
      service.restoreValidatedPayload(plaintext);
}
