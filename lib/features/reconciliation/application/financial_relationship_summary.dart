import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/reconciliation/domain/commitment_association.dart';
import 'package:planact/features/reconciliation/domain/reconciliation.dart';

/// Separate from the detail reader so existing detail-reader adapters stay valid.
abstract interface class FinancialRelationshipSummaryReader {
  Future<FinancialRelationshipSummaries> readSummaries({
    Iterable<StableId> commitmentIds = const [],
    Iterable<StableId> transactionIds = const [],
  });
}

/// Optional occurrence-only batch contract; owner-only adapters remain valid.
abstract interface class OccurrenceFinancialRelationshipSummaryReader {
  Future<FinancialRelationshipSummaries> readOccurrenceSummaries({
    required Iterable<StableId> occurrenceIds,
    Iterable<StableId> commitmentIds = const [],
    Iterable<StableId> transactionIds = const [],
  });
}

extension OccurrenceRelationshipSummaryRead
    on FinancialRelationshipSummaryReader {
  Future<FinancialRelationshipSummaries> readScopedSummaries({
    Iterable<StableId> occurrenceIds = const [],
    Iterable<StableId> commitmentIds = const [],
    Iterable<StableId> transactionIds = const [],
  }) => this is OccurrenceFinancialRelationshipSummaryReader
      ? (this as OccurrenceFinancialRelationshipSummaryReader)
            .readOccurrenceSummaries(
              occurrenceIds: occurrenceIds,
              commitmentIds: commitmentIds,
              transactionIds: transactionIds,
            )
      : readSummaries(
          commitmentIds: commitmentIds,
          transactionIds: transactionIds,
        );
}

class OccurrenceFinancialRelationshipSummary {
  const OccurrenceFinancialRelationshipSummary({
    required this.activeTransactionCount,
    required this.hasHistory,
  });
  final int activeTransactionCount;
  final bool hasHistory;
  bool get hasRelationships => activeTransactionCount > 0 || hasHistory;
  TransactionFinancialRelationshipSummary get badgeSummary =>
      TransactionFinancialRelationshipSummary(
        activeTransactionCount > 0
            ? FinancialRelationshipKind.allocation
            : hasHistory
            ? FinancialRelationshipKind.history
            : FinancialRelationshipKind.none,
      );
}

enum FinancialRelationshipKind { none, descriptive, allocation, both, history }

class TransactionFinancialRelationshipSummary {
  const TransactionFinancialRelationshipSummary(this.kind);
  final FinancialRelationshipKind kind;
}

class CommitmentFinancialRelationshipSummary {
  const CommitmentFinancialRelationshipSummary({
    required this.activeTransactionCount,
    required this.hasHistory,
  });
  final int activeTransactionCount;
  final bool hasHistory;
  bool get isHistoryOnly => activeTransactionCount == 0 && hasHistory;
}

class FinancialRelationshipSummaries {
  FinancialRelationshipSummaries({
    required Map<StableId, TransactionFinancialRelationshipSummary>
    transactions,
    required Map<StableId, CommitmentFinancialRelationshipSummary> commitments,
    Map<StableId, OccurrenceFinancialRelationshipSummary> occurrences =
        const {},
  }) : transactions = Map.unmodifiable(transactions),
       commitments = Map.unmodifiable(commitments),
       occurrences = Map.unmodifiable(occurrences);

  final Map<StableId, OccurrenceFinancialRelationshipSummary> occurrences;

  /// Contains every requested ID, including IDs with no retained relationship.
  final Map<StableId, TransactionFinancialRelationshipSummary> transactions;
  final Map<StableId, CommitmentFinancialRelationshipSummary> commitments;
}

/// Minimal durable facts; unresolved allocation destinations remain null.
class FinancialRelationshipAllocationFact {
  const FinancialRelationshipAllocationFact({
    required this.commitmentId,
    required this.status,
    this.occurrenceId,
  });
  final StableId? occurrenceId;
  final StableId? commitmentId;
  final MatchStatus status;
}

class FinancialRelationshipFact {
  FinancialRelationshipFact({
    required this.transactionId,
    required this.isReversed,
    required this.association,
    Iterable<StableId> historicalAssociationOwners = const [],
    Iterable<FinancialRelationshipAllocationFact> allocations = const [],
  }) : historicalAssociationOwners = Set.unmodifiable(
         historicalAssociationOwners,
       ),
       allocations = List.unmodifiable(allocations);
  final StableId transactionId;
  final bool isReversed;
  final CommitmentAssociation association;
  final Set<StableId> historicalAssociationOwners;
  final List<FinancialRelationshipAllocationFact> allocations;
}

/// Relationship presence only: never payment, independent review or entitlement.
FinancialRelationshipSummaries projectFinancialRelationshipSummaries({
  required Iterable<FinancialRelationshipFact> facts,
  Iterable<StableId> commitmentIds = const [],
  Iterable<StableId> transactionIds = const [],
  Iterable<StableId> occurrenceIds = const [],
}) {
  final transactions = {
    for (final id in transactionIds)
      id: const TransactionFinancialRelationshipSummary(
        FinancialRelationshipKind.none,
      ),
  };
  final active = {for (final id in commitmentIds) id: <StableId>{}};
  final history = <StableId>{};
  final occurrenceActive = {for (final id in occurrenceIds) id: <StableId>{}};
  final occurrenceHistory = <StableId>{};
  for (final fact in facts) {
    for (final allocation in fact.allocations) {
      final id = allocation.occurrenceId;
      if (id == null || !occurrenceActive.containsKey(id)) continue;
      if (!fact.isReversed && allocation.status == MatchStatus.active) {
        occurrenceActive[id]!.add(fact.transactionId);
      } else {
        occurrenceHistory.add(id);
      }
    }
    final associatedOwner = fact.association.commitmentId;
    final descriptive = !fact.isReversed && associatedOwner != null;
    // Identical activity rule to RelatedFinancialAllocation.isActive.
    final allocated =
        !fact.isReversed &&
        fact.allocations.any((a) => a.status == MatchStatus.active);
    final retained =
        associatedOwner != null ||
        fact.historicalAssociationOwners.isNotEmpty ||
        fact.allocations.isNotEmpty;
    if (transactions.containsKey(fact.transactionId)) {
      transactions[fact.transactionId] =
          TransactionFinancialRelationshipSummary(
            descriptive && allocated
                ? FinancialRelationshipKind.both
                : descriptive
                ? FinancialRelationshipKind.descriptive
                : allocated
                ? FinancialRelationshipKind.allocation
                : retained
                ? FinancialRelationshipKind.history
                : FinancialRelationshipKind.none,
          );
    }
    final owners = <StableId>{
      ...fact.historicalAssociationOwners,
      ?associatedOwner,
      for (final allocation in fact.allocations)
        if (allocation.commitmentId != null) allocation.commitmentId!,
    };
    for (final owner in owners) {
      if (!active.containsKey(owner)) continue;
      final ownerActive =
          !fact.isReversed &&
          (associatedOwner == owner ||
              fact.allocations.any(
                (a) =>
                    a.commitmentId == owner && a.status == MatchStatus.active,
              ));
      if (ownerActive) {
        active[owner]!.add(fact.transactionId);
      }
      if (fact.isReversed ||
          fact.historicalAssociationOwners.contains(owner) ||
          fact.allocations.any(
            (a) => a.commitmentId == owner && a.status != MatchStatus.active,
          )) {
        history.add(owner);
      }
    }
  }
  return FinancialRelationshipSummaries(
    transactions: transactions,
    occurrences: {
      for (final entry in occurrenceActive.entries)
        entry.key: OccurrenceFinancialRelationshipSummary(
          activeTransactionCount: entry.value.length,
          hasHistory: occurrenceHistory.contains(entry.key),
        ),
    },
    commitments: {
      for (final entry in active.entries)
        entry.key: CommitmentFinancialRelationshipSummary(
          activeTransactionCount: entry.value.length,
          hasHistory: history.contains(entry.key),
        ),
    },
  );
}
