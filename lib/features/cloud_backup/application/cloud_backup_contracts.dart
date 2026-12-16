import 'dart:typed_data';

import '../domain/cloud_format.dart';

enum CloudProvider { googleDrive, oneDrive }

enum CloudSchedule { daily, weekly }

enum CloudFailure {
  cancelled,
  temporary,
  rateLimited,
  quota,
  authorization,
  keyMissing,
  deviceLocked,
  incompatible,
  invalidData,
  stale,
  corruptState,
}

class CloudBackupFailure implements Exception {
  const CloudBackupFailure(this.kind, {this.retryAfter});
  final CloudFailure kind;
  final Duration? retryAfter;
  @override
  String toString() => 'CloudBackupFailure(${kind.name})';
}

/// Non-secret installation-local reference, never an OAuth token or session URL.
class CloudAccount {
  const CloudAccount(this.provider, this.accountRef);
  final CloudProvider provider;
  final String accountRef;
}

class CloudRemoteObject {
  const CloudRemoteObject({
    required this.objectId,
    required this.backupId,
    required this.collectionId,
    required this.bytes,
  });
  final String objectId, backupId, collectionId;
  final int bytes;
}

class CloudRemotePage {
  const CloudRemotePage(this.objects, this.nextPageRef);
  final List<CloudRemoteObject> objects;
  // Opaque non-secret reference to a native/secure-store paging context.
  final String? nextPageRef;
}

/// Official native SDK adapters must scope all access to the app folder and
/// personal accounts. Listing is untrusted metadata, not proof of authenticity.
abstract interface class CloudBackupProvider {
  CloudProvider get provider;
  Future<CloudAccount?> connectPersonalAccount();
  Future<void> disconnect(CloudAccount account);
  Future<CloudRemotePage> list(CloudAccount account, {String? pageRef});

  /// Retry with the same operation ID and identical staged bytes. Sensitive
  /// resumable-session URLs live only in native secure storage. Native
  /// admission re-checks the durable owner and configuration generation for
  /// every sending call, so callers must pass the exact operation identity.
  Future<CloudRemoteObject> upload(
    CloudAccount account, {
    required String operationId,
    required CloudHeader header,
    required int length,
    required Stream<List<int>> bytes,
    required String owner,
    required int configGeneration,
    String? secureSessionRef,
  });
  Stream<List<int>> download(CloudAccount account, CloudRemoteObject object);
  Future<void> publishCompletion(
    CloudAccount account,
    CloudRemoteObject object, {
    required String owner,
    required int configGeneration,
    required String backupId,
  });

  /// Called only for explicit same-collection retention candidates, never all.
  /// [backupId] is the triggering successful operation, not the deleted object.
  Future<void> deleteRetainedObject(
    CloudAccount account,
    CloudRemoteObject object, {
    required String owner,
    required int configGeneration,
    required String backupId,
  });
}

/// No deletion/rotation API in v1. Implementations require secure device lock,
/// credential-encrypted Keystore storage and availability after first unlock.
abstract interface class CloudSecretStore {
  Future<Uint8List> createRootKey({required String keyId});
  Future<Uint8List> loadForEncryption(String keyId);
  Future<Uint8List> revealWithFreshDeviceAuthentication(String keyId);
  Future<void> copyWithSeparateFreshAuthenticationAndWarning(String keyId);
}

abstract interface class CloudWorkScheduler {
  Future<void> schedule({
    required int generation,
    required CloudSchedule schedule,
    required bool unmeteredOnly,
  });
  Future<void> enqueueNow({
    required int generation,
    required bool unmeteredOnly,
  });
  Future<void> cancelAll();
}

/// Mandatory future native OS-file-lock coordinator; a Dart mutex or expired
/// operation lease is NOT an implementation. No network inside these callbacks.
abstract interface class CloudDatabaseBoundary {
  Future<T> withSharedAdmission<T>(
    Future<T> Function(int databaseGeneration) action,
  );
  Future<T> withExclusiveSnapshotBoundary<T>(
    Future<T> Function(int databaseGeneration) action,
  );
  Future<T> withForegroundRestoreBoundary<T>(
    Future<T> Function(int databaseGeneration) action,
  );
}

/// Existing strict redacted snapshot and SQLite validation must be adapted here,
/// not reimplemented by the envelope. Restore still needs explicit confirmation.
abstract interface class CloudSnapshotPort {
  int get maxPayloadBytes;
  Future<Uint8List> createValidatedRedactedSnapshot();
  Future<void> validateCandidate(Uint8List plaintext, CloudHeader header);
}

class CloudDecryptedCandidate {
  const CloudDecryptedCandidate(this.header, this.plaintext);
  final CloudHeader header;
  final Uint8List plaintext;
}

abstract interface class CloudPackageDecryption {
  Future<CloudDecryptedCandidate> decrypt(Uint8List wire, Uint8List rootKey);
}

abstract interface class CloudRestorePort {
  Future<void> replaceValidated(Uint8List plaintext);
}

class CloudEncryptedPackage {
  const CloudEncryptedPackage(this.header, this.wire);
  final CloudHeader header;
  final Uint8List wire;
}

abstract interface class CloudPackageEncryption {
  Future<CloudEncryptedPackage> encryptPackage({
    required Uint8List plaintext,
    required Uint8List rootKey,
    required String collectionId,
    required String keyId,
    required int schemaVersion,
    required String appVersion,
    required DateTime createdAt,
  });

  /// Authenticate the entire package and compare its plaintext to the snapshot.
  Future<void> verifyPreparedPackage(
    CloudEncryptedPackage package,
    Uint8List rootKey,
    Uint8List expectedPlaintext,
  );
}

abstract interface class CloudRandomSource {
  Uint8List bytes(int length);
}

/// Atomically reserve before encryption. Never release reservations after failure.
abstract interface class CloudParameterRegistry {
  Future<void> reserve(CloudHeader header);
}
