import 'dart:io';

import 'package:planact/features/commitments/application/commitment_plan_use_case.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/commitments/data/drift_commitment_plan_repository.dart';
import 'package:planact/features/reconciliation/domain/reconciliation.dart';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' as db;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/data/drift_tag_repository.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/data/drift_reports_reader.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/domain/temporal_financial_analysis.dart';

void main() {
  test('related allocation loads only exact owner dependencies and suppresses later reversed payments', () async {
    final database = db.AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final plan = await CreateCommitmentPlan(
        commitments: DriftCommitmentRepository(database),
        plans: DriftCommitmentPlanRepository(database),
      )(title: 'کلاس', startAt: DateTime(2026, 6, 2));
      final occurrence =
          (await database.select(database.occurrences).get()).single;
      final finance = DriftFinanceRepository(database);
      final account = FinancialAccount(
        id: StableId.generate(),
        name: 'نقدی',
        currency: 'IRR',
        type: FinancialAccountType.cash,
      );
      await finance.saveAccount(account);
      final transaction = AccountEntry(
        id: StableId.generate(),
        accountId: account.id,
        type: AccountEntryType.expense,
        amount: const Money(minorUnits: 1000, currency: 'IRR'),
        occurredAt: DateTime(2026, 6, 2),
      );
      await finance.saveEntry(transaction);
      final tagRepo = DriftTagRepository(database);
      final tag = await tagRepo.getOrCreate('کلاس');
      await tagRepo.attach(
        recordId: plan.commitment.id.value,
        tag: tag,
        type: TaggableType.commitment,
      );
      final matchId = StableId.generate();
      await database
          .into(database.transactionMatches)
          .insert(
            db.TransactionMatchesCompanion.insert(
              id: matchId.value,
              transactionId: transaction.id.value,
              minorUnits: 1000,
              currency: 'IRR',
              createdAt: DateTime(2026, 6, 2),
              status: MatchStatus.active.index,
            ),
          );
      await database
          .into(database.matchAllocations)
          .insert(
            db.MatchAllocationsCompanion.insert(
              id: StableId.generate().value,
              matchId: matchId.value,
              occurrenceId: occurrence.id,
              minorUnits: 250,
              currency: 'IRR',
              type: AllocationType.values.first.index,
            ),
          );
      final filter = ReportFilter(
        from: DateTime(2026, 6, 1),
        to: DateTime(2026, 6, 3),
        tags: {tag.id},
        tagSource: ReportTagSource.relatedAllocation,
      );
      Future<BigInt> total() async {
        final snapshot = await DriftReportsReader(database)
            .readTemporal(filter, now: DateTime(2026, 6, 4));
        expect(snapshot.commitments.map((c) => c.id), [plan.commitment.id]);
        expect(snapshot.occurrences.length, 1);
        return buildTemporalFinancialAnalysis(
          snapshot,
          filter,
          now: DateTime(2026, 6, 4),
        ).byCurrency['IRR']![TemporalDimension.month]!.fold<BigInt>(
          BigInt.zero,
          (sum, b) => sum + b.total.expense,
        );
      }

      expect(await total(), BigInt.from(250));
      await finance.saveEntry(
        AccountEntry(
          id: StableId.generate(),
          accountId: account.id,
          type: AccountEntryType.reversal,
          amount: const Money(minorUnits: -1000, currency: 'IRR'),
          occurredAt: DateTime(2026, 7),
          referenceId: transaction.id.value,
        ),
      );
      expect(await total(), BigInt.zero);
    } finally {
      await database.close();
    }
  });
  test('bounded cold snapshot retains original classification and tags without unrelated data or writes', () async {
    final dir = await Directory.systemTemp.createTemp('temporal-reports-');
    final file = File('${dir.path}/data.sqlite');
    var database = db.AppDatabase.forTesting(NativeDatabase(file));
    try {
      var finance = DriftFinanceRepository(database);
      final account = FinancialAccount(
        id: StableId.generate(),
        name: 'نقدی',
        currency: 'IRR',
        type: FinancialAccountType.cash,
      );
      final other = FinancialAccount(
        id: StableId.generate(),
        name: 'دیگر',
        currency: 'IRR',
        type: FinancialAccountType.cash,
      );
      await finance.saveAccount(account);
      await finance.saveAccount(other);
      AccountEntry entry(
        DateTime date,
        StableId accountId,
        int amount, {
        AccountEntryType type = AccountEntryType.expense,
        String? reference,
      }) => AccountEntry(
        id: StableId.generate(),
        accountId: accountId,
        type: type,
        amount: Money(minorUnits: amount, currency: 'IRR'),
        occurredAt: date,
        referenceId: reference,
        category: 'خوراک',
      );
      final original = entry(DateTime(2025), account.id, 100);
      final reversal = entry(
        DateTime(2026, 6, 2),
        account.id,
        -100,
        type: AccountEntryType.reversal,
        reference: original.id.value,
      );
      await finance.saveEntry(original);
      await finance.saveEntry(reversal);
      await finance.saveEntry(entry(DateTime(2026, 6, 2), other.id, 500));
      await finance.saveEntry(entry(DateTime(2026, 6, 4), account.id, 700));
      await finance.saveEntry(entry(DateTime(2024), account.id, 800));
      final tags = DriftTagRepository(database);
      final tag = await tags.getOrCreate('خوراک');
      await tags.attach(
        recordId: original.id.value,
        tag: tag,
        type: TaggableType.accountEntry,
      );
      await database.close();
      database = db.AppDatabase.forTesting(NativeDatabase(file));
      finance = DriftFinanceRepository(database);
      Future<List<Map<String, dynamic>>> state() async =>
          (await database
                  .customSelect('SELECT * FROM account_entries ORDER BY id')
                  .get())
              .map((r) => r.data)
              .toList();
      final before = await state();
      final filter = ReportFilter(
        from: DateTime(2026, 6, 1),
        to: DateTime(2026, 6, 30),
        accountIds: {account.id},
        tags: {tag.id},
      );
      final snapshot = await DriftReportsReader(database)
          .readTemporal(filter, now: DateTime(2026, 6, 4));
      expect(snapshot.entries.map((e) => e.id).toSet(), {
        original.id,
        reversal.id,
      });
      expect(snapshot.accounts.map((a) => a.id), [account.id]);
      expect(snapshot.commitments, isEmpty);
      expect(snapshot.ledger, isEmpty);
      final result = buildTemporalFinancialAnalysis(
        snapshot,
        filter,
        now: DateTime(2026, 6, 4),
      );
      expect(
        result.byCurrency['IRR']![TemporalDimension.month]!.fold(
          BigInt.zero,
          (n, b) => n + b.total.expense,
        ),
        BigInt.from(-100),
      );
      expect(await state(), before);
      expect((await finance.listEntries()).length, 5);
      await expectLater(
        DriftReportsReader(database).read(filter, now: DateTime(2026)),
        completes,
      );
    } finally {
      await database.close();
      await dir.delete(recursive: true);
    }
  });
}
