import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/application/command_gate.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/commitments/data/drift_commitment_plan_repository.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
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

  test('deduplicates association plus settlement, preserves exact shares and both destinations after cold reopen without writes', () async {
    final tx = await entry(type: AccountEntryType.income);
    await associate(tx, first.commitment.id);
    await match(tx, MatchStatus.active);
    await database.customStatement(
      'UPDATE commitments SET status = 2 WHERE id = ?',
      [first.commitment.id.value],
    );
    await database.customStatement(
      'UPDATE financial_accounts SET status = 1 WHERE id = ?',
      [account.id.value],
    );
    await database.close();
    database = AppDatabase.forTesting(NativeDatabase(file));
    final reader = DriftFinancialRelationshipReader(database);
    // Initialize migration/open hooks before measuring reader writes.
    final before = await changes();
    final rows = await reader.byCommitment(first.commitment.id);
    expect(rows, hasLength(1));
    final row = rows.single;
    expect(row.transaction.id, tx.id);
    expect(row.transaction.amount.minorUnits, 1000);
    expect(row.transaction.type, AccountEntryType.income);
    expect(row.transaction.occurredAt, tx.occurredAt);
    expect(row.transaction.note, tx.note);
    expect(row.account!.id, account.id);
    expect(row.account!.status, FinancialAccountStatus.archived);
    expect(row.associatedCommitment!.id, first.commitment.id);
    expect(row.isDescriptivelyAssociatedWith(first.commitment.id), true);
    expect(row.allocations, hasLength(2));
    expect(
      row
          .allocationsFor(first.commitment.id)
          .single
          .allocation
          .amount
          .minorUnits,
      1200,
    );
    expect(
      row
          .allocationsFor(second.commitment.id)
          .single
          .allocation
          .amount
          .minorUnits,
      150,
    );
    expect(row.allocations.every((a) => a.isActive), true);
    expect(
      (await reader.byCommitment(second.commitment.id)).single.transaction.id,
      tx.id,
    );
    expect((await reader.byTransaction(tx.id))!.allocations, hasLength(2));
    expect(await changes(), before);
  });

  test('retains corrected and reversed matches separately from ledger reversal truth', () async {
    final tx = await entry();
    await associate(tx, first.commitment.id);
    for (final status in MatchStatus.values) {
      await match(tx, status);
    }
    final unrelated = await entry(
      type: AccountEntryType.income,
      referenceId: tx.id.value,
    );
    var row = (await DriftFinancialRelationshipReader(database)
        .byTransaction(tx.id))!;
    expect(row.isReversed, false);
    expect(row.allocations.where((a) => a.isActive), hasLength(2));
    final reversal = await entry(
      type: AccountEntryType.reversal,
      referenceId: tx.id.value,
    );
    await database.close();
    database = AppDatabase.forTesting(NativeDatabase(file));
    final reader = DriftFinancialRelationshipReader(database);
    final before = await changes();
    row = (await reader.byCommitment(first.commitment.id)).single;
    expect(row.isReversed, true);
    expect(row.reversals.single.id, reversal.id);
    expect(row.allocations, hasLength(6));
    expect(
      row.allocations.every((a) => !a.isActive && a.transactionIsReversed),
      true,
    );
    expect(
      row.allocations.map((a) => a.match.status).toSet(),
      MatchStatus.values.toSet(),
    );
    expect(row.association.commitmentId, first.commitment.id);
    expect((await reader.byTransaction(unrelated.id))!.allocations, isEmpty);
    expect(await reader.byTransaction(reversal.id), isNull);
    expect(await changes(), before);
  });

  test('changed and unlinked association heads never leak old descriptive destinations', () async {
    final tx = await entry();
    await associate(tx, first.commitment.id);
    await associate(tx, second.commitment.id);
    final reader = DriftFinancialRelationshipReader(database);
    expect(await reader.byCommitment(first.commitment.id), isEmpty);
    expect(
      (await reader.byCommitment(second.commitment.id)).single.allocations,
      isEmpty,
    );
    await associate(tx, null);
    expect(await reader.byCommitment(second.commitment.id), isEmpty);
    expect((await reader.byTransaction(tx.id))!.association.revision, 3);
    expect(await reader.byTransaction(StableId.generate()), isNull);
    expect(await reader.byCommitment(StableId.generate()), isEmpty);
  });

  test(
    'retired application gate rejects both entry points without writes',
    () async {
      final tx = await entry();
      final gate = CommandGate();
      CommandGate.bind(database, gate);
      final reader = DriftFinancialRelationshipReader(database);
      final before = await changes();
      await gate.retire();
      await expectLater(
        reader.byCommitment(first.commitment.id),
        throwsA(isA<StaleApplicationCommand>()),
      );
      await expectLater(
        reader.byTransaction(tx.id),
        throwsA(isA<StaleApplicationCommand>()),
      );
      expect(await changes(), before);
    },
  );
}
