import 'cloud_backup_contracts.dart';

const cloudLeaseDuration = Duration(minutes: 15);
const cloudHeartbeatInterval = Duration(seconds: 60);
const cloudOperationLifetime = Duration(hours: 24);
const cloudLockTimeout = Duration(seconds: 30);

class CloudConfiguration {
  const CloudConfiguration({
    required this.generation,
    required this.installationId,
    required this.enabled,
    required this.unmeteredOnly,
    this.schedule,
    this.provider,
    this.accountRef,
    this.collectionId,
    this.keyId,
    this.lastAttempt,
    this.lastSuccess,
  });
  final int generation;
  final String installationId;
  final bool enabled, unmeteredOnly;
  final CloudSchedule? schedule;
  final CloudProvider? provider;
  final String? accountRef, collectionId, keyId;
  final DateTime? lastAttempt, lastSuccess;
}

class CloudOperation {
  const CloudOperation({
    required this.backupId,
    required this.generation,
    required this.owner,
    required this.leaseUntil,
    required this.startedAt,
    required this.header,
    required this.stage,
    this.wireBytes,
    this.sha256,
    this.stagedFileRef,
    this.remoteObjectId,
  });
  final String backupId, owner, stage;
  final int generation;
  final DateTime leaseUntil, startedAt;
  final List<int> header;
  final int? wireBytes;
  final String? sha256, stagedFileRef, remoteObjectId;
}

/// Generation + owner is required at every publication boundary. Lease expiry
/// alone never grants admission; takeover also needs native OS coordination.
abstract interface class CloudOperationalState
    implements CloudParameterRegistry {
  CloudConfiguration readConfiguration();
  List<CloudAccount> connectedAccounts();

  /// At most one unresolved operation exists at any time. Read-only lookup
  /// for reconciliation; the operation row itself stays authoritative.
  String? activeBackupId();

  /// Untrusted browsing cache only, never a successful-backup authority.
  List<CloudRemoteObject> cachedObjects(CloudAccount account);

  /// Atomically replace this account's complete cache, including empty results.
  /// Callers must finish pagination first; failures preserve the previous list.
  void cacheObjects(
    CloudAccount account,
    List<CloudRemoteObject> objects, {
    required int expectedGeneration,
    required DateTime observedAt,
  });
  void connect(CloudAccount account, {required int expectedGeneration});
  void disconnect(CloudProvider provider, {required int expectedGeneration});
  void activate({
    required int expectedGeneration,
    required CloudAccount account,
    required String collectionId,
    required String keyId,
    required CloudSchedule schedule,
    required bool unmeteredOnly,
    required bool separateStorageAcknowledged,
    required bool secureDeviceLock,
  });
  void pause({required int expectedGeneration});
  void invalidateAfterRestore({required int expectedGeneration});
  CloudOperation begin({
    required String backupId,
    required int expectedGeneration,
    required String owner,
    required DateTime now,
  });
  CloudOperation? operation(String backupId);
  void heartbeat({
    required String backupId,
    required int generation,
    required String owner,
    required DateTime now,
  });
  void takeOverAfterNativeAdmission({
    required String backupId,
    required int generation,
    required String previousOwner,
    required String newOwner,
    required DateTime now,
  });
  void markPrepared({
    required String backupId,
    required int generation,
    required String owner,
    required DateTime now,
    required int wireBytes,
    required String sha256,
    required String stagedFileRef,
  });
  Future<void> verifyRemoteBytes({
    required String backupId,
    required int generation,
    required String owner,
    required DateTime now,
    required String remoteObjectId,
    required Stream<List<int>> bytes,
  });

  /// Returns private staged-file references for caller cleanup outside the DB
  /// transaction. Native admission is mandatory, including after clock changes.
  List<String> expireAfterNativeAdmission({
    required int expectedGeneration,
    required DateTime now,
  });
  void markCompleted({
    required String backupId,
    required int generation,
    required String owner,
    required DateTime now,
  });
}
