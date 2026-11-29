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
  }) : transactions = Map.unmodifiable(transactions),
       commitments = Map.unmodifiable(commitments);

  /// Contains every requested ID, including IDs with no retained relationship.
  final Map<StableId, TransactionFinancialRelationshipSummary> transactions;
  final Map<StableId, CommitmentFinancialRelationshipSummary> commitments;
}

/// Minimal durable facts; unresolved allocation destinations remain null.
class FinancialRelationshipAllocationFact {
  const FinancialRelationshipAllocationFact({
    required this.commitmentId,
    required this.status,
  });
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
}) {
  final transactions = {
    for (final id in transactionIds)
      id: const TransactionFinancialRelationshipSummary(
        FinancialRelationshipKind.none,
      ),
  };
  final active = {for (final id in commitmentIds) id: <StableId>{}};
  final history = <StableId>{};
  for (final fact in facts) {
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
    commitments: {
      for (final entry in active.entries)
        entry.key: CommitmentFinancialRelationshipSummary(
          activeTransactionCount: entry.value.length,
          hasHistory: history.contains(entry.key),
        ),
    },
  );
}
