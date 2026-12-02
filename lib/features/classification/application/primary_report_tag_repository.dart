import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/domain/finance.dart';

/// Optional authoring capability exposed by the existing classification adapter.
abstract interface class PrimaryReportTagProvider {
  PrimaryReportTagRepository get primaryReportTags;
}

abstract interface class PrimaryTaggedFinanceCreation {
  Future<void> createTaggedEntryWithPrimary(
    AccountEntry entry,
    Set<String> tags, {
    required StableId? primaryReportTagId,
  });
}

/// Absence is explicit: legacy transactions start at revision zero, with no tag.
class PrimaryReportTagState {
  const PrimaryReportTagState({
    required this.transactionId,
    this.tagId,
    this.revision = 0,
  });
  final StableId transactionId;
  final StableId? tagId;
  final int revision;
}

class PrimaryReportTagConflict extends ValidationError {
  const PrimaryReportTagConflict()
    : super('Primary report tag changed; reload before retrying');
}

abstract interface class PrimaryReportTagRepository {
  /// Implementations may be invoked inside the caller's coherent read snapshot.
  /// Includes revision-zero states for requested IDs without a designation.
  Future<Map<String, PrimaryReportTagState>> loadMany(
    Iterable<String> transactionIds,
  );

  /// Select exactly one existing direct membership, or explicitly clear it.
  /// Does not attach, detach, infer or create tags.
  Future<PrimaryReportTagState> setPrimary({
    required PrimaryReportTagState expected,
    required StableId? tagId,
  });
}
