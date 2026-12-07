import '../domain/cloud_format.dart';
import 'cloud_backup_contracts.dart';
import 'cloud_operational_state.dart';

/// Listing is only untrusted restore navigation, never retention authority.
class CloudBackupBrowser {
  const CloudBackupBrowser({required this.state, required this.provider});

  final CloudOperationalState state;
  final CloudBackupProvider provider;
  static const maxPages = 100;
  static const maxObjects = 10000;

  Future<List<CloudRemoteObject>> refresh({
    required CloudAccount account,
    required int expectedGeneration,
    required bool Function() foregroundAuthorizationValid,
    required DateTime Function() now,
  }) async {
    void check() {
      if (!foregroundAuthorizationValid() ||
          state.readConfiguration().generation != expectedGeneration ||
          account.provider != provider.provider ||
          !state.connectedAccounts().any(
            (connected) =>
                connected.provider == account.provider &&
                connected.accountRef == account.accountRef,
          )) {
        throw const CloudBackupFailure(CloudFailure.stale);
      }
    }

    final objects = <CloudRemoteObject>[];
    final objectIds = <String>{};
    final backupIds = <String>{};
    final pageRefs = <String>{};
    String? next;
    var pages = 0;
    do {
      check();
      if (++pages > maxPages) {
        throw const CloudBackupFailure(CloudFailure.invalidData);
      }
      final page = await provider.list(account, pageRef: next);
      check();
      for (final object in page.objects) {
        try {
          cloudDecode(object.backupId, maxBytes: 16, exactBytes: 16);
          cloudDecode(object.collectionId, maxBytes: 16, exactBytes: 16);
        } on CloudFormatException {
          throw const CloudBackupFailure(CloudFailure.invalidData);
        }
        if (object.objectId.isEmpty ||
            object.objectId.length > 1024 ||
            object.bytes <= 0 ||
            object.bytes > cloudWireLimit ||
            !objectIds.add(object.objectId) ||
            !backupIds.add(object.backupId) ||
            objects.length >= maxObjects) {
          throw const CloudBackupFailure(CloudFailure.invalidData);
        }
        objects.add(object);
      }
      next = page.nextPageRef;
      if (next != null &&
          (next.isEmpty || next.length > 1024 || !pageRefs.add(next))) {
        throw const CloudBackupFailure(CloudFailure.invalidData);
      }
    } while (next != null);
    check();
    final observedAt = now();
    check();
    state.cacheObjects(
      account,
      objects,
      expectedGeneration: expectedGeneration,
      observedAt: observedAt,
    );
    return List.unmodifiable(objects);
  }
}
