import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:planact/core/database/app_database.dart' as db;
import 'package:planact/features/finance/application/finance_page_reader.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/domain/transaction_history.dart';

/// Selection only: never loads the ledger for filtering or pagination.
/// The caller owns the coherent read transaction and separately loads summaries.
class DriftFinancePageSelection {
  DriftFinancePageSelection(this.database);

  final db.AppDatabase database;

  Future<({List<String> ids, int count, int page})> read(
    FinancePageRequest request, {
    required Future<List<AccountEntry>> Function(Set<String>) readEvidence,
  }) async {
    final hidden = <String>[];
    if (!request.focused && !request.showCorrectionHistory) {
      // Only explicit operation dependencies are materialized for the existing
      // domain validator. References alone never establish correction evidence.
      final events = await database
          .customSelect(
            "SELECT e.value AS event_value FROM schema_metadata h "
            "JOIN schema_metadata e ON e.key = 'undo_event_v1:' || h.value "
            "WHERE h.key LIKE 'undo_head_v1:finance:%'",
            readsFrom: {database.schemaMetadata},
          )
          .get();
      final evidenceIds = <String>{};
      for (final row in events) {
        final event =
            jsonDecode(row.read<String>('event_value')) as Map<String, dynamic>;
        final owner = event['owner'];
        final before = event['before'];
        final after = event['after'];
        if (event['version'] == 1 &&
            event['undoOf'] == null &&
            owner is String &&
            owner.startsWith('finance:') &&
            before is List &&
            after is List &&
            before.every((id) => id is String) &&
            after.every((id) => id is String) &&
            before.contains(owner.substring('finance:'.length))) {
          evidenceIds.addAll(before.cast<String>());
          evidenceIds.addAll(after.cast<String>());
        }
      }
      if (evidenceIds.isNotEmpty) {
        // Include cancellation reversals of replacements even if those reversals
        // have no valid operation metadata of their own.
        final reversals = await database
            .customSelect(
              'SELECT id FROM account_entries WHERE type = ? AND reference_id IN '
              '(SELECT value FROM json_each(?))',
              variables: [
                Variable(AccountEntryType.reversal.index),
                Variable(jsonEncode(evidenceIds.toList())),
              ],
              readsFrom: {database.accountEntries},
            )
            .get();
        evidenceIds.addAll(reversals.map((r) => r.read<String>('id')));
        hidden.addAll(
          (await readEvidence(evidenceIds))
              .where((entry) => !showInFinanceTransactionList(entry))
              .map((entry) => entry.id.value),
        );
      }
    }

    final conditions = <String>['e.id NOT IN (SELECT value FROM json_each(?))'];
    final variables = <Variable>[Variable(jsonEncode(hidden))];
    void condition(String sql, Variable value) {
      conditions.add(sql);
      variables.add(value);
    }

    if (request.accountId != null) {
      condition('e.account_id = ?', Variable(request.accountId!.value));
    }
    if (request.type != null) {
      condition(
        'CASE WHEN e.type = ${AccountEntryType.reversal.index} '
        'THEN COALESCE(original.type, e.type) ELSE e.type END = ?',
        Variable(request.type!.index),
      );
    }
    if (request.tagId != null) {
      condition(
        'EXISTS (SELECT 1 FROM account_entry_tags t '
        'WHERE t.account_entry_id = e.id AND t.tag_id = ?)',
        Variable(request.tagId!.value),
      );
    }
    if (request.period != null) {
      condition('e.occurred_at >= ?', Variable(request.period!.start));
      condition('e.occurred_at < ?', Variable(request.period!.endExclusive));
    }
    final inType = AccountEntryType.transferIn.index;
    final outType = AccountEntryType.transferOut.index;
    final cte =
        '''
WITH valid_transfers AS (
  SELECT transfer_group_id FROM account_entries
  WHERE transfer_group_id IS NOT NULL AND type IN ($inType, $outType)
  GROUP BY transfer_group_id
  HAVING COUNT(*) = 2 AND COUNT(DISTINCT type) = 2
    AND COUNT(DISTINCT account_id) = 2
    AND MIN(currency) = MAX(currency) AND MIN(minor_units) = MAX(minor_units)
), filtered AS (
  SELECT e.id, e.occurred_at,
    CASE WHEN ${request.focused ? '0' : '1'} = 1
      AND e.type IN ($inType, $outType)
      AND v.transfer_group_id IS NOT NULL
      THEN 'transfer:' || e.transfer_group_id ELSE 'entry:' || e.id END AS group_key
  FROM account_entries e
  LEFT JOIN account_entries original ON original.id = e.reference_id
  LEFT JOIN valid_transfers v ON v.transfer_group_id = e.transfer_group_id
  WHERE ${conditions.join(' AND ')}
), ranked AS (
  SELECT id, occurred_at, ROW_NUMBER() OVER (
    PARTITION BY group_key ORDER BY occurred_at DESC, id DESC) AS position
  FROM filtered
), grouped AS (
  SELECT id, occurred_at FROM ranked WHERE position = 1
)
''';
    final reads = <ResultSetImplementation>{
      database.accountEntries,
      database.accountEntryTags,
    };
    final count =
        (await database
                .customSelect(
                  '${cte}SELECT COUNT(*) AS total FROM grouped',
                  variables: variables,
                  readsFrom: reads,
                )
                .getSingle())
            .read<int>('total');
    final last = count == 0 ? 0 : (count - 1) ~/ request.pageSize;
    final page = request.page.clamp(0, last);
    if (request.accountsOnly) {
      return (ids: <String>[], count: count, page: page);
    }
    final rows = await database
        .customSelect(
          request.focused
              ? '${cte}SELECT id FROM grouped WHERE id = ? ORDER BY occurred_at DESC, id DESC'
              : '${cte}SELECT id FROM grouped ORDER BY occurred_at DESC, id DESC LIMIT ? OFFSET ?',
          variables: [
            ...variables,
            if (request.focused)
              Variable(request.focusedEntryId ?? '')
            else ...[
              Variable(request.pageSize),
              Variable(page * request.pageSize),
            ],
          ],
          readsFrom: reads,
        )
        .get();
    return (
      ids: rows.map((row) => row.read<String>('id')).toList(),
      count: count,
      page: page,
    );
  }
}
