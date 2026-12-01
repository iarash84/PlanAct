import 'package:drift/drift.dart';
import 'package:planact/core/application/command_gate.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/core/database/undo_journal.dart';
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/classification/application/primary_report_tag_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';

class DriftPrimaryReportTagRepository
    implements PrimaryReportTagRepository, CommandGateProvider {
  DriftPrimaryReportTagRepository(this.database);
  final AppDatabase database;
  @override
  CommandGate? get commandGate => CommandGate.forOwner(database);

  @override
  Future<Map<String, PrimaryReportTagState>> loadMany(
    Iterable<String> transactionIds,
  ) => CommandGate.runFor(this, () async {
    final ids = transactionIds.toSet().toList();
    final result = <String, PrimaryReportTagState>{
      for (final id in ids)
        id: PrimaryReportTagState(transactionId: StableId.parse(id)),
    };
    // Bound SQLite parameters; reuse the caller's transaction/snapshot.
    for (var start = 0; start < ids.length; start += 400) {
      final chunk = ids.skip(start).take(400).toList();
      final rows = await database
          .customSelect(
            'SELECT transaction_id, tag_id, revision FROM primary_report_tags WHERE transaction_id IN (${List.filled(chunk.length, '?').join(',')})',
            variables: chunk.map(Variable.withString).toList(),
          )
          .get();
      for (final row in rows) {
        final id = row.read<String>('transaction_id');
        final tag = row.readNullable<String>('tag_id');
        result[id] = PrimaryReportTagState(
          transactionId: StableId.parse(id),
          tagId: tag == null ? null : StableId.parse(tag),
          revision: row.read<int>('revision'),
        );
      }
    }
    return Map.unmodifiable(result);
  });

  @override
  Future<PrimaryReportTagState> setPrimary({
    required PrimaryReportTagState expected,
    required StableId? tagId,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await UndoJournal(database).admitWriter();
      final id = expected.transactionId.value;
      final fresh = (await loadMany([id]))[id]!;
      if (fresh.revision != expected.revision ||
          fresh.tagId != expected.tagId) {
        throw const PrimaryReportTagConflict();
      }
      final entry = await (database.select(
        database.accountEntries,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (entry == null ||
          (entry.type != AccountEntryType.income.index &&
              entry.type != AccountEntryType.expense.index)) {
        throw const ValidationError(
          'Primary report tag requires income or expense',
        );
      }
      final account = await (database.select(
        database.financialAccounts,
      )..where((t) => t.id.equals(entry.accountId))).getSingleOrNull();
      final reversed =
          await (database.select(database.accountEntries)..where(
                (t) =>
                    t.type.equals(AccountEntryType.reversal.index) &
                    t.referenceId.equals(id),
              ))
              .get();
      if (account == null ||
          account.status != FinancialAccountStatus.active.index ||
          reversed.isNotEmpty) {
        throw const ValidationError('Transaction is historical or inactive');
      }
      if (tagId != null) {
        final member =
            await (database.select(database.accountEntryTags)..where(
                  (t) =>
                      t.accountEntryId.equals(id) & t.tagId.equals(tagId.value),
                ))
                .getSingleOrNull();
        final tag = await (database.select(
          database.tags,
        )..where((t) => t.id.equals(tagId.value))).getSingleOrNull();
        if (member == null || tag == null) {
          throw const ValidationError(
            'Primary report tag must be an existing direct membership',
          );
        }
      }
      if (fresh.tagId == tagId) return fresh;
      return _append(fresh, tagId, reason: 'selection');
    }),
  );

  /// Internal integration seam: caller must already hold writer admission and
  /// have inserted the replacement plus its direct memberships atomically.
  Future<void> copyForCorrection(String sourceId, String replacementId) async {
    final source = (await loadMany([sourceId]))[sourceId]!;
    if (source.tagId == null) return;
    final target = (await loadMany([replacementId]))[replacementId]!;
    if (target.revision != 0) throw const PrimaryReportTagConflict();
    await _append(target, source.tagId, reason: 'correction');
  }

  Future<PrimaryReportTagState> _append(
    PrimaryReportTagState before,
    StableId? tag, {
    required String reason,
  }) async {
    final next = before.revision + 1;
    await database.customStatement(
      'INSERT INTO primary_report_tag_history(transaction_id, revision, before_tag_id, after_tag_id, reason) VALUES (?, ?, ?, ?, ?)',
      [
        before.transactionId.value,
        next,
        before.tagId?.value,
        tag?.value,
        reason,
      ],
    );
    await database.customStatement(
      'INSERT INTO primary_report_tags(transaction_id, tag_id, revision) VALUES (?, ?, ?) ON CONFLICT(transaction_id) DO UPDATE SET tag_id = excluded.tag_id, revision = excluded.revision',
      [before.transactionId.value, tag?.value, next],
    );
    return PrimaryReportTagState(
      transactionId: before.transactionId,
      tagId: tag,
      revision: next,
    );
  }
}
