import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/commitments/data/drift_commitment_plan_repository.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/data/drift_financial_relationship_reader.dart';
import 'package:planact/features/reconciliation/data/drift_reconciliation_repository.dart';
import 'package:planact/features/reconciliation/domain/reconciliation.dart';

import '../fixtures/counted_commitment.dart';

void main() {
  late Directory directory;
  late File file;
  late AppDatabase database;
  late DriftFinanceRepository finance;
  late DriftReconciliationRepository reconciliation;
  late FinancialAccount account;
  final first = countedPlan();
  final second = countedPlan();

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('relationship-reader-');
    file = File('${directory.path}/state.sqlite');
    database = AppDatabase.forTesting(NativeDatabase(file));
    finance = DriftFinanceRepository(database);
    reconciliation = DriftReconciliationRepository(database);
    account = FinancialAccount(
      id: StableId.generate(),
      name: 'حساب',
      currency: 'IRR',
      type: FinancialAccountType.bank,
    );
    await finance.saveAccount(account);
    for (final plan in [first, second]) {
      await DriftCommitmentRepository(database).save(plan.commitment);
      await DriftCommitmentPlanRepository(database).save(plan);
    }
  });
  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });

  Future<AccountEntry> entry({
    AccountEntryType type = AccountEntryType.expense,
    String? referenceId,
  }) async {
    final value = AccountEntry(
      id: StableId.generate(),
      accountId: account.id,
      type: type,
      amount: Money(
        minorUnits: type == AccountEntryType.reversal ? -1000 : 1000,
        currency: 'IRR',
      ),
      occurredAt: DateTime.utc(2026, 11, 20),
      note: 'یادداشت اصلی',
      referenceId: referenceId,
    );
    await finance.saveEntry(value);
    return value;
  }

  Future<void> associate(AccountEntry tx, StableId? owner) async {
    await reconciliation.associateCommitment(
      expected: await reconciliation.loadAssociation(tx.id),
      transactionId: tx.id,
      commitmentId: owner,
    );
  }

  Future<void> match(AccountEntry tx, MatchStatus status) async {
    // Insert retained history directly: prospective commands rightly reject some
    // legacy shares and resolved destinations, but readers must retain them.
    final id = StableId.generate();
    await database.customStatement(
      'INSERT INTO transaction_matches(id,transaction_id,minor_units,currency,created_at,status) VALUES(?,?,?,?,?,?)',
      [id.value, tx.id.value, 1000, 'IRR', 1, status.index],
    );
    for (final (occurrence, amount) in [
      (first.occurrences.first, 1200),
      (second.occurrences.first, 150),
    ]) {
      await database.customStatement(
        'INSERT INTO match_allocations(id,match_id,occurrence_id,minor_units,currency,type) VALUES(?,?,?,?,?,?)',
        [
          StableId.generate().value,
          id.value,
          occurrence.id.value,
          amount,
          'IRR',
          AllocationType.payment.index,
        ],
      );
    }
  }

  Future<int> changes() async =>
      (await database.customSelect('SELECT total_changes() AS n').getSingle())
          .read<int>('n');

  test('occurrence batches retain scoped allocations after cold reopen without writes', () async {
    final both = await entry();
    await associate(both, first.commitment.id);
    await match(both, MatchStatus.active);
    await match(both, MatchStatus.active);
    final descriptive = await entry();
    await associate(descriptive, first.commitment.id);
    final allocated = await entry();
    await match(allocated, MatchStatus.active);
    final unlinked = await entry();
    await associate(unlinked, first.commitment.id);
    await associate(unlinked, second.commitment.id);
    await associate(unlinked, null);
    final reversed = await entry();
    await associate(reversed, second.commitment.id);
    await match(reversed, MatchStatus.active);
    final reversal = await entry(
      type: AccountEntryType.reversal,
      referenceId: reversed.id.value,
    );
    final inactive = await entry();
    for (final status in MatchStatus.values.where(
      (s) => s != MatchStatus.active,
    )) {
      await match(inactive, status);
    }
    final none = await entry(
      type: AccountEntryType.income,
      referenceId: both.id.value,
    );
    final unknown = StableId.generate();
    await database.customStatement(
      'UPDATE commitments SET status = 2 WHERE id = ?',
      [first.commitment.id.value],
    );
    await database.close();
    database = AppDatabase.forTesting(NativeDatabase(file));
    final reader = DriftFinancialRelationshipReader(database);
    final before = await changes();
    final ids = [
      both.id,
      descriptive.id,
      allocated.id,
      unlinked.id,
      reversed.id,
      inactive.id,
      none.id,
      reversal.id,
      unknown,
    ];
    final result = await reader.readSummaries(
      commitmentIds: [first.commitment.id, second.commitment.id, unknown],
      transactionIds: ids,
    );
    final occurrenceResult = await reader.readOccurrenceSummaries(
      occurrenceIds: [
        first.occurrences.first.id,
        second.occurrences.first.id,
        unknown,
      ],
      commitmentIds: [first.commitment.id],
    );
    expect(
      occurrenceResult
          .occurrences[first.occurrences.first.id]!
          .activeTransactionCount,
      2,
    );
    expect(
      occurrenceResult.occurrences[first.occurrences.first.id]!.hasHistory,
      true,
    );
    expect(
      occurrenceResult
          .occurrences[second.occurrences.first.id]!
          .activeTransactionCount,
      2,
    );
    expect(occurrenceResult.occurrences[unknown]!.hasRelationships, false);
    expect(
      occurrenceResult.commitments[first.commitment.id]!.activeTransactionCount,
      2,
    );
    expect(await changes(), before);
    expect(result.transactions.length, ids.length);
    for (final (id, kind) in [
      (both.id, FinancialRelationshipKind.allocation),
      (descriptive.id, FinancialRelationshipKind.history),
      (allocated.id, FinancialRelationshipKind.allocation),
      (unlinked.id, FinancialRelationshipKind.history),
      (reversed.id, FinancialRelationshipKind.history),
      (inactive.id, FinancialRelationshipKind.history),
      (none.id, FinancialRelationshipKind.none),
      (reversal.id, FinancialRelationshipKind.none),
      (unknown, FinancialRelationshipKind.none),
    ]) {
      expect(result.transactions[id]!.kind, kind);
    }
    expect(result.commitments[first.commitment.id]!.activeTransactionCount, 2);
    expect(result.commitments[second.commitment.id]!.activeTransactionCount, 2);
    expect(result.commitments[unknown]!.isHistoryOnly, false);
    final ownerOnly = await reader.readSummaries(
      commitmentIds: [first.commitment.id, second.commitment.id],
    );
    expect(ownerOnly.transactions, isEmpty);
    expect(
      ownerOnly.commitments[first.commitment.id]!.activeTransactionCount,
      2,
    );
    final txOnly = await reader.readSummaries(transactionIds: ids);
    expect(txOnly.commitments, isEmpty);
    expect(
      txOnly.transactions[unlinked.id]!.kind,
      FinancialRelationshipKind.history,
    );
    expect(
      txOnly.transactions[both.id]!.kind,
      FinancialRelationshipKind.allocation,
    );
    expect((await reader.readSummaries()).transactions, isEmpty);
    expect(await changes(), before);
  });
}
