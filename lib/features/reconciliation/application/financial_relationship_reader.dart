import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reconciliation/application/contextual_reconciliation.dart';
import 'package:planact/features/reconciliation/domain/commitment_association.dart';
import 'package:planact/features/reconciliation/domain/reconciliation.dart';

abstract interface class FinancialRelationshipReader {
  Future<List<RelatedFinancialTransaction>> byCommitment(StableId commitmentId);

  Future<RelatedFinancialTransaction?> byTransaction(StableId transactionId);
}

/// One durable transaction, never one row per relationship. Totals remain on
/// [transaction]; allocations are individual shares, not copies of that total.
class RelatedFinancialTransaction {
  RelatedFinancialTransaction({
    required this.transaction,
    required this.account,
    required this.association,
    required this.associatedCommitment,
    required Iterable<AccountEntry> reversals,
    required Iterable<RelatedFinancialAllocation> allocations,
    Iterable<Commitment> historicalAssociatedCommitments = const [],
  }) : reversals = List.unmodifiable(reversals),
       allocations = List.unmodifiable(allocations),
       historicalAssociatedCommitments = List.unmodifiable(
         historicalAssociatedCommitments,
       );

  final AccountEntry transaction;
  final FinancialAccount? account;
  final CommitmentAssociation association;
  final Commitment? associatedCommitment;
  final List<Commitment> historicalAssociatedCommitments;
  final List<AccountEntry> reversals;

  /// Includes every owner and every retained match status, even after reversal.
  final List<RelatedFinancialAllocation> allocations;
  bool get isReversed => reversals.isNotEmpty;

  bool isDescriptivelyAssociatedWith(StableId ownerId) =>
      association.commitmentId == ownerId;

  Iterable<RelatedFinancialAllocation> allocationsFor(StableId ownerId) =>
      allocations.where((a) => a.target?.commitment.id == ownerId);
}

class RelatedFinancialAllocation {
  const RelatedFinancialAllocation({
    required this.match,
    required this.allocation,
    required this.target,
    required this.transactionIsReversed,
  });

  final TransactionMatch match;
  final MatchAllocation allocation;

  /// Null means unresolved legacy destination, never an invented owner.
  final RelationshipTarget? target;
  final bool transactionIsReversed;

  /// Relationship activity only; not evidence of occurrence completion, debt,
  /// available credit, or permission to allocate again.
  bool get isActive =>
      match.status == MatchStatus.active && !transactionIsReversed;
}
