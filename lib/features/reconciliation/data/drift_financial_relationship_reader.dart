import 'package:planact/core/application/command_gate.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reconciliation/application/contextual_reconciliation.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_reader.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/data/drift_financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/data/drift_commitment_association_repository.dart';
import 'package:planact/features/reconciliation/data/drift_relationship_target_reader.dart';
import 'package:planact/features/reconciliation/data/drift_transaction_match_reader.dart';
import 'package:planact/features/reconciliation/domain/commitment_association.dart';

final class DriftFinancialRelationshipReader
    implements
        FinancialRelationshipReader,
        FinancialRelationshipSummaryReader,
        CommandGateProvider {
  const DriftFinancialRelationshipReader(this.database);
  final AppDatabase database;

  @override
  CommandGate? get commandGate => CommandGate.forOwner(database);

  @override
  Future<FinancialRelationshipSummaries> readSummaries({
    Iterable<StableId> commitmentIds = const [],
    Iterable<StableId> transactionIds = const [],
  }) {
    final owners = commitmentIds.toSet();
    final transactions = transactionIds.toSet();
    return CommandGate.runFor(
      this,
      () => database.transaction(
        () => readFinancialRelationshipSummaries(
          database,
          commitmentIds: owners,
          transactionIds: transactions,
        ),
      ),
    );
  }

  @override
  Future<List<RelatedFinancialTransaction>> byCommitment(
    StableId commitmentId,
  ) => _read(commitmentId: commitmentId);

  @override
  Future<RelatedFinancialTransaction?> byTransaction(
    StableId transactionId,
  ) async => (await _read(transactionId: transactionId)).firstOrNull;

  Future<List<RelatedFinancialTransaction>> _read({
    StableId? commitmentId,
    StableId? transactionId,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final finance = DriftFinanceRepository(database);
      final entries = await finance.listEntries();
      final accounts = {for (final a in await finance.listAccounts()) a.id: a};
      final matches = await readTransactionMatches(database);
      final associations = {
        for (final a in await DriftCommitmentAssociationRepository(
          database,
        ).listAssociations())
          a.transactionId: a,
      };
      final owners = {
        for (final c in await DriftCommitmentRepository(database).list())
          c.id: c,
      };
      final entryIds = {for (final entry in entries) entry.id.value: entry.id};
      final reversals = <StableId, List<AccountEntry>>{};
      for (final entry in entries) {
        final originalId = entryIds[entry.referenceId];
        if (entry.type == AccountEntryType.reversal && originalId != null) {
          (reversals[originalId] ??= []).add(entry);
        }
      }
      final targets = <String, Map<StableId, RelationshipTarget>>{};
      for (final currency
          in matches.map((m) => m.transactionAmount.currency).toSet()) {
        targets[currency] = {
          for (final t in await DriftRelationshipTargetReader(database).byIds(
            matches
                .where((m) => m.transactionAmount.currency == currency)
                .expand((m) => m.allocations.map((a) => a.occurrenceId)),
            currency,
          ))
            t.occurrence.id: t,
        };
      }
      final result = <RelatedFinancialTransaction>[];
      for (final entry in entries) {
        if (entry.type != AccountEntryType.income &&
            entry.type != AccountEntryType.expense) {
          continue;
        }
        if (transactionId != null && entry.id != transactionId) continue;
        final association =
            associations[entry.id] ??
            CommitmentAssociation(transactionId: entry.id);
        final allocations = [
          for (final match in matches.where((m) => m.transactionId == entry.id))
            for (final allocation in match.allocations)
              RelatedFinancialAllocation(
                match: match,
                allocation: allocation,
                target:
                    targets[match.transactionAmount.currency]?[allocation
                        .occurrenceId],
                transactionIsReversed: reversals.containsKey(entry.id),
              ),
        ];
        if (commitmentId != null &&
            association.commitmentId != commitmentId &&
            !allocations.any((a) => a.target?.commitment.id == commitmentId)) {
          continue;
        }
        allocations.sort((a, b) {
          final time = a.match.createdAt.compareTo(b.match.createdAt);
          if (time != 0) return time;
          final match = a.match.id.value.compareTo(b.match.id.value);
          return match != 0
              ? match
              : a.allocation.id.value.compareTo(b.allocation.id.value);
        });
        final retainedReversals = reversals[entry.id] ?? <AccountEntry>[];
        retainedReversals.sort((a, b) => a.id.value.compareTo(b.id.value));
        result.add(
          RelatedFinancialTransaction(
            transaction: entry,
            account: accounts[entry.accountId],
            association: association,
            associatedCommitment: owners[association.commitmentId],
            reversals: retainedReversals,
            allocations: allocations,
          ),
        );
      }
      result.sort((a, b) {
        final time = b.transaction.occurredAt.compareTo(
          a.transaction.occurredAt,
        );
        return time != 0
            ? time
            : a.transaction.id.value.compareTo(b.transaction.id.value);
      });
      return List.unmodifiable(result);
    }),
  );
}
