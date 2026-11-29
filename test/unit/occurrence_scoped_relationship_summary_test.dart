import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/domain/commitment_association.dart';
import 'package:planact/features/reconciliation/domain/reconciliation.dart';

void main() {
  test(
    'occurrence allocations never inherit owner association or sibling shares',
    () {
      final owner = StableId.generate();
      final first = StableId.generate();
      final sibling = StableId.generate();
      final empty = StableId.generate();
      final tx = StableId.generate();
      final descriptive = StableId.generate();
      FinancialRelationshipAllocationFact share(
        StableId id,
        MatchStatus status,
      ) => FinancialRelationshipAllocationFact(
        commitmentId: owner,
        occurrenceId: id,
        status: status,
      );
      final result = projectFinancialRelationshipSummaries(
        commitmentIds: [owner],
        occurrenceIds: [first, sibling, empty],
        facts: [
          FinancialRelationshipFact(
            transactionId: tx,
            isReversed: false,
            association: CommitmentAssociation(
              transactionId: tx,
              commitmentId: owner,
            ),
            allocations: [
              share(first, MatchStatus.active),
              share(first, MatchStatus.active),
              share(sibling, MatchStatus.reversed),
            ],
          ),
          FinancialRelationshipFact(
            transactionId: descriptive,
            isReversed: false,
            association: CommitmentAssociation(
              transactionId: descriptive,
              commitmentId: owner,
            ),
          ),
        ],
      );
      expect(result.commitments[owner]!.activeTransactionCount, 2);
      expect(result.occurrences[first]!.activeTransactionCount, 1);
      expect(
        result.occurrences[first]!.badgeSummary.kind,
        FinancialRelationshipKind.allocation,
      );
      expect(result.occurrences[sibling]!.activeTransactionCount, 0);
      expect(
        result.occurrences[sibling]!.badgeSummary.kind,
        FinancialRelationshipKind.history,
      );
      expect(result.occurrences[empty]!.hasRelationships, false);
      expect(() => result.occurrences.clear(), throwsUnsupportedError);
    },
  );

  test('reversed transactions retain only occurrence history for every match status', () {
    final occurrence = StableId.generate();
    final tx = StableId.generate();
    for (final status in MatchStatus.values) {
      final result = projectFinancialRelationshipSummaries(
        occurrenceIds: [occurrence],
        facts: [
          FinancialRelationshipFact(
            transactionId: tx,
            isReversed: true,
            association: CommitmentAssociation(transactionId: tx),
            allocations: [
              FinancialRelationshipAllocationFact(
                commitmentId: null,
                occurrenceId: occurrence,
                status: status,
              ),
            ],
          ),
        ],
      );
      expect(result.occurrences[occurrence]!.activeTransactionCount, 0);
      expect(result.occurrences[occurrence]!.hasHistory, true);
    }
  });
}
