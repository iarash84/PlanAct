import 'cloud_format.dart';

class CloudCompletedBackup {
  CloudCompletedBackup({
    required this.backupId,
    required this.collectionId,
    required this.createdAt,
    required this.objectId,
  }) {
    cloudId(backupId);
    cloudId(collectionId);
    if (!createdAt.isUtc || objectId.isEmpty) {
      throw const CloudFormatException();
    }
  }
  final String backupId, collectionId, objectId;
  final DateTime createdAt;
}

/// Inputs must come from verified completion records, never raw listing hints.
/// No deletion candidates before a newly completed, byte-verified backup exists.
List<CloudCompletedBackup> cloudRetentionCandidates({
  required String currentCollectionId,
  required String newlyVerifiedBackupId,
  required List<CloudCompletedBackup> completed,
}) {
  cloudId(currentCollectionId);
  cloudId(newlyVerifiedBackupId);
  final current = completed
      .where((b) => b.collectionId == currentCollectionId)
      .toList();
  final ids = current.map((b) => b.backupId).toSet();
  final objects = current.map((b) => b.objectId).toSet();
  if (ids.length != current.length ||
      objects.length != current.length ||
      !ids.contains(newlyVerifiedBackupId)) {
    throw const CloudFormatException();
  }
  current.sort((a, b) {
    final date = b.createdAt.compareTo(a.createdAt);
    return date != 0 ? date : b.backupId.compareTo(a.backupId);
  });
  // Retain the newest seven by snapshot time/ID; never delete the just-verified
  // object, even if a clock change places it among the oldest snapshots.
  return List.unmodifiable(
    current.skip(7).where((b) => b.backupId != newlyVerifiedBackupId),
  );
}
