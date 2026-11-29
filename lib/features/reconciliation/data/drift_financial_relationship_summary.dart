import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:planact/core/database/app_database.dart' as db;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/data/commitment_association_metadata.dart';
import 'package:planact/features/reconciliation/domain/commitment_association.dart';
import 'package:planact/features/reconciliation/domain/reconciliation.dart';

/// Called only inside the public reader's gated SQLite snapshot.
Future<FinancialRelationshipSummaries> readFinancialRelationshipSummaries(
  db.AppDatabase database, {
  required Set<StableId> commitmentIds,
  required Set<StableId> transactionIds,
  Set<StableId> occurrenceIds = const {},
}) async {
  if (commitmentIds.isEmpty &&
      transactionIds.isEmpty &&
      occurrenceIds.isEmpty) {
    return projectFinancialRelationshipSummaries(facts: const []);
  }
  final owners = commitmentIds.map((id) => id.value).toSet();
  final requested = transactionIds.map((id) => id.value).toSet();
  final metadata = <String, String>{};
  // Owner IDs live inside versioned metadata, not an indexed relationship table.
  // Scan only association metadata for owner requests; transaction-only batches
  // use exact head keys / history prefixes. Never read per-card detail models.
  if (owners.isNotEmpty) {
    final rows =
        await (database.select(database.schemaMetadata)..where(
              (t) =>
                  t.key.like('${CommitmentAssociationMetadata.headPrefix}%') |
                  t.key.like('${CommitmentAssociationMetadata.historyPrefix}%'),
            ))
            .get();
    metadata.addAll({for (final row in rows) row.key: row.value});
  } else {
    for (final batch in _batches(requested)) {
      final rows =
          await (database.select(database.schemaMetadata)..where(
                (t) => batch
                    .map(
                      (id) =>
                          t.key.equals(
                            '${CommitmentAssociationMetadata.headPrefix}$id',
                          ) |
                          t.key.like(
                            '${CommitmentAssociationMetadata.historyPrefix}$id:%',
                          ),
                    )
                    .reduce((a, b) => a | b),
              ))
              .get();
      metadata.addAll({for (final row in rows) row.key: row.value});
    }
  }
  final associationTransactionIds = <String>{};
  final referencedOwners = <String>{};
  for (final row in metadata.entries) {
    if (row.key.startsWith(CommitmentAssociationMetadata.headPrefix)) {
      final state = CommitmentAssociationMetadata.decodeState(
        jsonDecode(row.value),
      );
      associationTransactionIds.add(state.transactionId.value);
      if (state.commitmentId != null) {
        referencedOwners.add(state.commitmentId!.value);
      }
    } else {
      final event = CommitmentAssociationMetadata.decodeEvent(row.value);
      associationTransactionIds.add(event.after.transactionId.value);
      for (final state in [event.before, event.after]) {
        if (state.commitmentId != null) {
          referencedOwners.add(state.commitmentId!.value);
        }
      }
    }
  }
  final validOwners = <String>{};
  for (final batch in _batches(referencedOwners)) {
    final query = database.selectOnly(database.commitments)
      ..addColumns([database.commitments.id])
      ..where(database.commitments.id.isIn(batch));
    validOwners.addAll(
      (await query.get()).map((r) => r.read(database.commitments.id)!),
    );
  }
  final eligible = <String>{};
  for (final batch in _batches(associationTransactionIds)) {
    final query = database.selectOnly(database.accountEntries)
      ..addColumns([database.accountEntries.id])
      ..where(
        database.accountEntries.id.isIn(batch) &
            database.accountEntries.type.isIn([
              AccountEntryType.income.index,
              AccountEntryType.expense.index,
            ]),
      );
    eligible.addAll(
      (await query.get()).map((r) => r.read(database.accountEntries.id)!),
    );
  }
  final events = CommitmentAssociationMetadata.validate(
    metadata: metadata,
    eligibleTransactionIds: eligible,
    commitmentIds: validOwners,
  );
  final heads = <StableId, CommitmentAssociation>{};
  final historical = <StableId, Set<StableId>>{};
  final candidates = <String>{...requested};
  for (final event in events) {
    final id = event.after.transactionId;
    heads[id] = event.after;
    final before = event.before.commitmentId;
    if (before != null) (historical[id] ??= {}).add(before);
    if ([
      event.before.commitmentId,
      event.after.commitmentId,
    ].any((owner) => owner != null && owners.contains(owner.value))) {
      candidates.add(id.value);
    }
  }
  final allocations = <String, List<FinancialRelationshipAllocationFact>>{};
  // Two bounded sets, one deduplicated SQL projection. Left joins preserve an
  // unresolved legacy destination for transaction badges without inventing owner.
  for (final (column, ids) in [
    ('m.transaction_id', requested),
    ('c.commitment_id', owners),
    ('a.occurrence_id', occurrenceIds.map((id) => id.value).toSet()),
  ]) {
    for (final batch in _batches(ids)) {
      final placeholders = List.filled(batch.length, '?').join(',');
      final rows = await database
          .customSelect(
            '''
        SELECT DISTINCT a.id, a.occurrence_id, m.transaction_id, m.status, c.commitment_id
        FROM match_allocations a
        JOIN transaction_matches m ON m.id = a.match_id
        LEFT JOIN occurrences o ON o.id = a.occurrence_id
        LEFT JOIN commitment_cycles c ON c.id = o.cycle_id
        WHERE $column IN ($placeholders)
      ''',
            variables: [for (final id in batch) Variable<String>(id)],
          )
          .get();
      for (final row in rows) {
        final tx = row.read<String>('transaction_id');
        candidates.add(tx);
        final owner = row.readNullable<String>('commitment_id');
        (allocations[tx] ??= []).add(
          FinancialRelationshipAllocationFact(
            commitmentId: owner == null ? null : StableId.parse(owner),
            occurrenceId: StableId.parse(row.read<String>('occurrence_id')),
            status: MatchStatus.values[row.read<int>('status')],
          ),
        );
      }
    }
  }
  final facts = <FinancialRelationshipFact>[];
  for (final batch in _batches(candidates)) {
    final entries =
        await (database.select(database.accountEntries)..where(
              (t) =>
                  t.id.isIn(batch) &
                  t.type.isIn([
                    AccountEntryType.income.index,
                    AccountEntryType.expense.index,
                  ]),
            ))
            .get();
    final reversals =
        await (database.selectOnly(database.accountEntries)
              ..addColumns([database.accountEntries.referenceId])
              ..where(
                database.accountEntries.referenceId.isIn(batch) &
                    database.accountEntries.type.equals(
                      AccountEntryType.reversal.index,
                    ),
              ))
            .get();
    final reversed = {
      for (final r in reversals) r.read(database.accountEntries.referenceId),
    };
    for (final entry in entries) {
      final id = StableId.parse(entry.id);
      facts.add(
        FinancialRelationshipFact(
          transactionId: id,
          isReversed: reversed.contains(entry.id),
          association: heads[id] ?? CommitmentAssociation(transactionId: id),
          historicalAssociationOwners: historical[id] ?? const [],
          allocations: allocations[entry.id] ?? const [],
        ),
      );
    }
  }
  return projectFinancialRelationshipSummaries(
    facts: facts,
    commitmentIds: commitmentIds,
    transactionIds: transactionIds,
    occurrenceIds: occurrenceIds,
  );
}

/// Stay below SQLite variable and expression-depth limits, even on older devices.
Iterable<List<String>> _batches(Iterable<String> values) sync* {
  final list = values.toList();
  for (var i = 0; i < list.length; i += 200) {
    yield list.sublist(i, i + 200 < list.length ? i + 200 : list.length);
  }
}
