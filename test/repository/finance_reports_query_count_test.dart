import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' as db;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/application/finance_page_reader.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/data/drift_reports_reader.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';

import '../support/query_count_probe.dart';

void main() {
  test('10k-entry Finance and Reports reads keep bounded query counts and write nothing', () async {
    const entryCount = 10000;
    final probe = QueryCountProbe();
    final database = db.AppDatabase.forTesting(
      NativeDatabase.memory().interceptWith(probe),
    );
    try {
      final accountId = StableId.generate();
      final entries = <db.AccountEntriesCompanion>[
        for (var i = 0; i < entryCount; i++)
          db.AccountEntriesCompanion.insert(
            id: StableId.generate().value,
            accountId: accountId.value,
            type: AccountEntryType.expense.index,
            minorUnits: 1,
            currency: 'IRR',
            occurredAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: i)),
          ),
      ];
      await database.batch((batch) {
        batch.insert(
          database.financialAccounts,
          db.FinancialAccountsCompanion.insert(
            id: accountId.value,
            name: 'fixture',
            currency: 'IRR',
            type: FinancialAccountType.cash.index,
            status: FinancialAccountStatus.active.index,
          ),
        );
        batch.insertAll(database.accountEntries, entries);
      });

      Future<int> changes() async =>
          (await database
                  .customSelect('SELECT total_changes() AS changes')
                  .getSingle())
              .read<int>('changes');

      final beforeChanges = await changes();
      probe.reset();
      final financeWatch = Stopwatch()..start();
      final finance = await DriftFinanceRepository(database)
          .readFinancePage(const FinancePageRequest());
      financeWatch.stop();
      final financeQueries = probe.selectCount;

      expect(finance.totalCount, entryCount);
      expect(finance.entries, hasLength(20));
      expect(finance.summaries['IRR']!.outgoing, entryCount);
      expect(finance.balances[accountId.value]!.minorUnits, -entryCount);
      expect(await changes(), beforeChanges);
      expect(
        financeQueries,
        lessThanOrEqualTo(18),
        reason: 'Finance query count must not scale with ledger row count.',
      );

      probe.reset();
      final reportsWatch = Stopwatch()..start();
      final reports = await DriftReportsReader(database).read(
        ReportFilter(from: DateTime(2026), to: DateTime(2026, 12, 31)),
        now: DateTime(2026, 12, 31),
      );
      reportsWatch.stop();
      final reportQueries = probe.selectCount;

      expect(reports.entries, hasLength(entryCount));
      expect(reports.accounts, hasLength(1));
      expect(reports.commitments, isEmpty);
      expect(reports.occurrences, isEmpty);
      expect(await changes(), beforeChanges);
      expect(
        reportQueries,
        lessThanOrEqualTo(50),
        reason: 'Reports query count must not scale with stored row count.',
      );

      // Host observations only: no reference-device latency or memory budget.
      // ignore: avoid_print
      print(
        '10k read characterization: '
        'financeQueries=$financeQueries, '
        'financeMicros=${financeWatch.elapsedMicroseconds}, '
        'reportQueries=$reportQueries, '
        'reportMicros=${reportsWatch.elapsedMicroseconds}',
      );
    } finally {
      await database.close();
    }
  });
}
