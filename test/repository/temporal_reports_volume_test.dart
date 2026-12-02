import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' as db;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/data/drift_reports_reader.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/domain/temporal_financial_analysis.dart';

void main() {
  test('cold bounded reader selects 2400 of 14401 rows plus one exact dependency without writes', () async {
    final dir = await Directory.systemTemp.createTemp('temporal-volume-');
    final file = File('${dir.path}/data.sqlite');
    var database = db.AppDatabase.forTesting(NativeDatabase(file));
    try {
      final accounts = List.generate(3, (_) => StableId.generate());
      final tag = StableId.generate();
      final original = StableId.generate();
      final expected = <String>{original.value};
      final rows = <db.AccountEntriesCompanion>[];
      void add(
        StableId id,
        StableId account,
        DateTime at, {
        int amount = 10,
        AccountEntryType type = AccountEntryType.expense,
        String? reference,
      }) {
        rows.add(
          db.AccountEntriesCompanion.insert(
            id: id.value,
            accountId: account.value,
            type: type.index,
            minorUnits: amount,
            currency: 'IRR',
            occurredAt: at.toUtc(),
            referenceId: Value(reference),
          ),
        );
      }

      add(original, accounts.first, DateTime(2020), amount: 100);
      for (var i = 0; i < 2400; i++) {
        final id = StableId.generate();
        expected.add(id.value);
        add(id, accounts[i % 2], DateTime(2026, 6, 1 + i % 3, 12));
        add(StableId.generate(), accounts[2], DateTime(2026, 6, 2));
        add(
          StableId.generate(),
          accounts[i % 2],
          DateTime(2026, 5, 31, 23, 59, 59),
        );
        add(StableId.generate(), accounts[i % 2], DateTime(2026, 6, 4));
        add(
          StableId.generate(),
          accounts[i % 2],
          DateTime(2024, 1, 1 + i % 28),
        );
        add(
          StableId.generate(),
          accounts[i % 2],
          DateTime(2026, 6, 2),
          type: AccountEntryType.adjustment,
        );
      }
      // Replace one in-range cash row with a reversal of an out-of-range original.
      final reversedIndex = rows.indexWhere(
        (r) => r.id.value == expected.elementAt(1),
      );
      rows[reversedIndex] = rows[reversedIndex].copyWith(
        type: Value(AccountEntryType.reversal.index),
        minorUnits: const Value(-100),
        referenceId: Value(original.value),
      );
      await database.batch((batch) {
        batch.insertAll(database.financialAccounts, [
          for (final id in accounts)
            db.FinancialAccountsCompanion.insert(
              id: id.value,
              name: 'fixture',
              currency: 'IRR',
              type: FinancialAccountType.cash.index,
              status: FinancialAccountStatus.active.index,
            ),
        ]);
        batch.insert(
          database.tags,
          db.TagsCompanion.insert(
            id: tag.value,
            label: 'fixture',
            normalizedLabel: 'fixture',
            createdAt: DateTime(2026),
          ),
        );
        batch.insertAll(database.accountEntries, rows);
        batch.insertAll(database.accountEntryTags, [
          for (final row in rows)
            db.AccountEntryTagsCompanion.insert(
              accountEntryId: row.id.value,
              tagId: tag.value,
            ),
        ]);
      });
      await database.close();
      database = db.AppDatabase.forTesting(NativeDatabase(file));
      // Initialize migration/open work before taking the no-write baseline.
      final tables = await database
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
          )
          .get();
      Future<Map<String, List<Map<String, dynamic>>>> state() async => {
        for (final table in tables)
          table.read<String>('name'): [
            for (final row
                in await database
                    .customSelect(
                      'SELECT * FROM "${table.read<String>('name')}" ORDER BY rowid',
                    )
                    .get())
              row.data,
          ],
      };
      Future<int> changes() async =>
          (await database
                  .customSelect('SELECT total_changes() AS changes')
                  .getSingle())
              .read<int>('changes');
      final before = await state();
      final beforeChanges = await changes();
      final filter = ReportFilter(
        from: DateTime(2026, 6, 1),
        to: DateTime(2026, 6, 30),
        accountIds: accounts.take(2).toSet(),
        tags: {tag},
      );
      final watch = Stopwatch()..start();
      final snapshot = await DriftReportsReader(database)
          .readTemporal(filter, now: DateTime(2026, 6, 4));
      watch.stop();
      // Host observation only: no reference-device budget or timing assertion.
      // ignore: avoid_print
      print(
        'Temporal host cold-open fixture: stored=${rows.length}, returned=${snapshot.entries.length}, reader=${watch.elapsedMicroseconds}us',
      );
      expect(snapshot.entries.map((e) => e.id.value).toSet(), expected);
      expect(
        snapshot.accounts.map((a) => a.id).toSet(),
        accounts.take(2).toSet(),
      );
      expect(snapshot.entryTags.keys.map((id) => id.value).toSet(), expected);
      expect(snapshot.commitments, isEmpty);
      expect(snapshot.cycles, isEmpty);
      expect(snapshot.occurrences, isEmpty);
      expect(snapshot.matches, isEmpty);
      expect(snapshot.actuals, isEmpty);
      expect(snapshot.expectations, isEmpty);
      expect(snapshot.ledger, isEmpty);
      expect(snapshot.tags, isEmpty);
      final analysis = buildTemporalFinancialAnalysis(
        snapshot,
        filter,
        now: DateTime(2026, 6, 4),
      );
      expect(analysis.range.dayCount, 3);
      expect(
        analysis.byCurrency['IRR']![TemporalDimension.month]!.fold(
          BigInt.zero,
          (sum, bucket) => sum + bucket.total.expense,
        ),
        BigInt.from(2399 * 10 - 100),
      );
      expect(await changes(), beforeChanges);
      expect(await state(), before);
    } finally {
      await database.close();
      await dir.delete(recursive: true);
    }
  });
}
