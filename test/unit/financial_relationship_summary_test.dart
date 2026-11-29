import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/domain/commitment_association.dart';
import 'package:planact/features/reconciliation/domain/reconciliation.dart';

void main() {
  final owner = StableId.generate();
  final other = StableId.generate();
  final tx = StableId.generate();
  FinancialRelationshipFact fact({
    StableId? association,
    bool reversed = false,
    List<MatchStatus> statuses = const [],
    List<StableId> history = const [],
  }) => FinancialRelationshipFact(
    transactionId: tx,
    isReversed: reversed,
    association: CommitmentAssociation(
      transactionId: tx,
      commitmentId: association,
    ),
    historicalAssociationOwners: history,
    allocations: [
      for (final status in statuses)
        FinancialRelationshipAllocationFact(
          commitmentId: owner,
          status: status,
        ),
    ],
  );

  test(
    'transaction presence truth table, including changed/unlinked history',
    () {
      final cases = <(FinancialRelationshipFact, FinancialRelationshipKind)>[
        (fact(), FinancialRelationshipKind.none),
        (fact(association: owner), FinancialRelationshipKind.history),
        (
          fact(statuses: [MatchStatus.active]),
          FinancialRelationshipKind.allocation,
        ),
        (
          fact(association: owner, statuses: [MatchStatus.active]),
          FinancialRelationshipKind.allocation,
        ),
        (fact(history: [owner]), FinancialRelationshipKind.history),
        (
          fact(association: other, history: [owner]),
          FinancialRelationshipKind.history,
        ),
        (
          fact(association: owner, reversed: true),
          FinancialRelationshipKind.history,
        ),
        (
          fact(
            association: owner,
            reversed: true,
            statuses: [MatchStatus.active],
          ),
          FinancialRelationshipKind.history,
        ),
        for (final status in MatchStatus.values.where(
          (s) => s != MatchStatus.active,
        ))
          (fact(statuses: [status]), FinancialRelationshipKind.history),
      ];
      for (final (input, expected) in cases) {
        final result = projectFinancialRelationshipSummaries(
          facts: [input],
          transactionIds: [tx],
        );
        expect(result.transactions[tx]!.kind, expected);
      }
    },
  );

  test(
    'unique owner transaction IDs across shares, matches and associations',
    () {
      final another = StableId.generate();
      final result = projectFinancialRelationshipSummaries(
        facts: [
          fact(
            association: owner,
            statuses: [MatchStatus.active, MatchStatus.active],
          ),
          fact(association: owner, statuses: [MatchStatus.active]),
          FinancialRelationshipFact(
            transactionId: another,
            isReversed: false,
            association: CommitmentAssociation(
              transactionId: another,
              commitmentId: owner,
            ),
          ),
        ],
        commitmentIds: [owner, other, owner],
      );
      expect(result.commitments[owner]!.activeTransactionCount, 1);
      expect(result.commitments[owner]!.isHistoryOnly, false);
      expect(result.commitments[other]!.activeTransactionCount, 0);
      expect(result.commitments[other]!.isHistoryOnly, false);
    },
  );

  test('original owner retains history; current owner is also historical', () {
    final result = projectFinancialRelationshipSummaries(
      facts: [
        fact(association: other, history: [owner]),
      ],
      commitmentIds: [owner, other],
    );
    expect(result.commitments[owner]!.isHistoryOnly, true);
    expect(result.commitments[other]!.activeTransactionCount, 0);
  });

  test(
    'reversal suppresses all activity; inactive allocations retain history',
    () {
      for (final status in MatchStatus.values) {
        final result = projectFinancialRelationshipSummaries(
          facts: [
            fact(association: owner, reversed: true, statuses: [status]),
          ],
          commitmentIds: [owner],
        );
        expect(result.commitments[owner]!.activeTransactionCount, 0);
        expect(result.commitments[owner]!.isHistoryOnly, true);
      }
    },
  );

  test(
    'unresolved legacy allocation has tx presence but no invented owner',
    () {
      final result = projectFinancialRelationshipSummaries(
        facts: [
          FinancialRelationshipFact(
            transactionId: tx,
            isReversed: false,
            association: CommitmentAssociation(transactionId: tx),
            allocations: const [
              FinancialRelationshipAllocationFact(
                commitmentId: null,
                status: MatchStatus.active,
              ),
            ],
          ),
        ],
        commitmentIds: [owner],
        transactionIds: [tx],
      );
      expect(
        result.transactions[tx]!.kind,
        FinancialRelationshipKind.allocation,
      );
      expect(result.commitments[owner]!.activeTransactionCount, 0);
      expect(result.commitments[owner]!.hasHistory, false);
      expect(() => result.transactions.clear(), throwsUnsupportedError);
      expect(() => result.commitments.clear(), throwsUnsupportedError);
    },
  );
}
