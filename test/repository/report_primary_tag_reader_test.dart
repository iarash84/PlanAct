import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/data/drift_primary_report_tag_repository.dart';
import 'package:planact/features/classification/data/drift_tag_repository.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/data/drift_reports_reader.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';

void main() {
  for (final temporal in [false, true]) {
    test(
      'primary snapshot is durable and read-only; temporal=$temporal',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'report-primary-',
        );
        final file = File('${directory.path}/data.sqlite');
        var database = AppDatabase.forTesting(NativeDatabase(file));
        try {
          final finance = DriftFinanceRepository(database);
          final commands = FinanceUseCases(finance);
          final tags = DriftTagRepository(database);
          final primary = DriftPrimaryReportTagRepository(database);
          final chosen = await tags.getOrCreate('chosen');
          final extra = await tags.getOrCreate('extra');
          final account = FinancialAccount(
            id: StableId.generate(),
            name: 'wallet',
            currency: 'IRR',
            type: FinancialAccountType.cash,
          );
          await commands.createAccount(account);
          final originals = <AccountEntry>[];
          final reversals = <AccountEntry>[];
          for (final type in [
            AccountEntryType.income,
            AccountEntryType.expense,
          ]) {
            final entry = AccountEntry(
              id: StableId.generate(),
              accountId: account.id,
              type: type,
              amount: const Money(
                minorUnits: 9007199254740993,
                currency: 'IRR',
              ),
              occurredAt: DateTime(2026, 9, 20),
              category: 'legacy',
            );
            await finance.createTaggedEntryWithPrimary(entry, {
              'extra',
            }, primaryReportTagId: chosen.id);
            originals.add(entry);
            final reversal = AccountEntry(
              id: StableId.generate(),
              accountId: account.id,
              type: AccountEntryType.reversal,
              amount: Money(
                minorUnits: -entry.signedAmount.minorUnits,
                currency: 'IRR',
              ),
              occurredAt: DateTime(2026, 10, 2),
              referenceId: entry.id.value,
            );
            await finance.saveEntry(reversal);
            reversals.add(reversal);
          }
          final unchosen = await commands.record(
            account: account,
            type: AccountEntryType.income,
            amount: const Money(minorUnits: 71, currency: 'IRR'),
            occurredAt: DateTime(2026, 10, 3),
            tags: {'chosen', 'extra'},
            category: 'chosen',
          );
          final cleared = await commands.record(
            account: account,
            type: AccountEntryType.expense,
            amount: const Money(minorUnits: 23, currency: 'IRR'),
            occurredAt: DateTime(2026, 10, 4),
            tags: {'chosen', 'extra'},
          );
          var state = (await primary.loadMany([
            cleared.id.value,
          ]))[cleared.id.value]!;
          state = await primary.setPrimary(expected: state, tagId: chosen.id);
          await primary.setPrimary(expected: state, tagId: null);
          Future<Map<String, Object>> tables() async => {
            for (final row
                in await database
                    .customSelect(
                      "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name",
                    )
                    .get())
              row.read<String>('name'):
                  (await database
                          .customSelect(
                            'SELECT * FROM "${row.read<String>('name')}"',
                          )
                          .get())
                      .map((r) => r.data)
                      .toList(),
          };
          final before = await tables();
          final filter = ReportFilter(
            from: DateTime(2026, 10, 1),
            to: DateTime(2026, 10, 31),
          );
          for (var pass = 0; pass < 2; pass++) {
            if (pass == 1) {
              await database.close();
              database = AppDatabase.forTesting(NativeDatabase(file));
            }
            final reader = DriftReportsReader(database);
            final snapshot = temporal
                ? await reader.readTemporal(filter, now: DateTime(2026, 11, 1))
                : await reader.read(filter, now: DateTime(2026, 11, 1));
            for (final original in originals) {
              expect(snapshot.primaryReportTagIds[original.id], chosen.id);
              expect(snapshot.entryTags[original.id], {chosen.id, extra.id});
            }
            expect(snapshot.primaryReportTagIds[unchosen.id], isNull);
            expect(snapshot.primaryReportTagIds[cleared.id], isNull);
            final report = buildPersonalReport(
              snapshot,
              filter,
              kind: PersonalReportKind.cashFlow,
              now: DateTime(2026, 11, 1),
            );
            final byId = {for (final m in report.movements) m.entry.id: m};
            for (final reversal in reversals) {
              final movement = byId[reversal.id]!;
              expect(movement.primaryReportTagId, chosen.id);
              expect(movement.minorUnits, -9007199254740993);
              expect(
                movement.entry.occurredAt.toLocal(),
                DateTime(2026, 10, 2),
              );
            }
            expect(byId[unchosen.id]!.primaryReportTagId, isNull);
            expect(byId[cleared.id]!.primaryReportTagId, isNull);
            expect(await tables(), before);
          }
          expect(
            await DriftTagRepository(database)
                .tagsFor(cleared.id.value, TaggableType.accountEntry),
            {chosen.id, extra.id},
          );
        } finally {
          await database.close();
          await directory.delete(recursive: true);
        }
      },
    );
  }
}
