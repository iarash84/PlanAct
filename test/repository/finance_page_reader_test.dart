import 'dart:convert';

import 'package:drift/native.dart';
import 'package:planact/features/finance/data/drift_finance_page_selection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/data/drift_tag_repository.dart';
import 'package:planact/features/finance/application/finance_page_reader.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/domain/finance_period.dart';
import 'package:planact/features/finance/domain/finance_transfer_grouping.dart';
import 'package:planact/features/finance/domain/transaction_history.dart';

void main() {
  late AppDatabase database;
  late DriftFinanceRepository repository;
  late FinanceUseCases commands;
  late FinancialAccount account;
  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = DriftFinanceRepository(database);
    commands = FinanceUseCases(repository);
    account = FinancialAccount(
      id: StableId.generate(),
      name: 'نقدی',
      currency: 'IRR',
      type: FinancialAccountType.cash,
    );
    await commands.createAccount(account);
  });
  tearDown(() => database.close());

  Future<AccountEntry> record(int amount, DateTime date) => commands.record(
    account: account,
    type: AccountEntryType.expense,
    amount: Money(minorUnits: amount, currency: 'IRR'),
    occurredAt: date,
  );

  test(
    'deep SQL selection needs no domain ledger and uses stable ID ties',
    () async {
      final ids = <String>[];
      await database.transaction(() async {
        for (var i = 0; i < 1203; i++) {
          final id = StableId.generate().value;
          ids.add(id);
          await database.customStatement(
            'INSERT INTO account_entries '
            '(id, account_id, type, minor_units, currency, occurred_at) '
            'VALUES (?, ?, ?, ?, ?, ?)',
            [
              id,
              account.id.value,
              AccountEntryType.expense.index,
              1,
              'IRR',
              DateTime.utc(2026, 11).millisecondsSinceEpoch ~/ 1000,
            ],
          );
        }
      });
      ids.sort((a, b) => b.compareTo(a));
      final selection = await database.transaction(
        () => DriftFinancePageSelection(database).read(
          const FinancePageRequest(page: 59),
          readEvidence: (_) =>
              throw StateError('Must not load a domain ledger'),
        ),
      );
      expect(selection.count, 1203);
      expect(selection.page, 59);
      expect(selection.ids, ids.sublist(1180, 1200));
      final clamped = await DriftFinancePageSelection(database).read(
        const FinancePageRequest(page: 999),
        readEvidence: (_) => throw StateError('Must not load a domain ledger'),
      );
      expect(clamped.page, 60);
      expect(clamped.ids, ids.sublist(1200));
    },
  );

  test(
    'invalid explicit evidence and reference-only replacements stay visible',
    () async {
      final original = await record(100, DateTime.utc(2026, 10));
      final fake = AccountEntry(
        id: StableId.generate(),
        accountId: account.id,
        type: AccountEntryType.expense,
        amount: const Money(minorUnits: 200, currency: 'IRR'),
        occurredAt: DateTime.utc(2026, 11),
        referenceId: original.id.value,
      );
      await repository.saveEntry(fake);
      final eventId = StableId.generate().value;
      await database.customStatement(
        'INSERT INTO schema_metadata (key, value) VALUES (?, ?)',
        ['undo_head_v1:finance:${original.id.value}', eventId],
      );
      await database.customStatement(
        'INSERT INTO schema_metadata (key, value) VALUES (?, ?)',
        [
          'undo_event_v1:$eventId',
          jsonEncode({
            'version': 1,
            'owner': 'finance:${original.id.value}',
            'before': [original.id.value],
            'after': [fake.id.value],
          }),
        ],
      );
      final page = await repository.readFinancePage(const FinancePageRequest());
      expect(page.totalCount, 2);
      expect(
        page.entries.map((e) => e.id),
        containsAll([original.id, fake.id]),
      );
    },
  );

  test('repeated corrections and cancellation never resurrect earlier replacements', () async {
    final original = await record(100, DateTime.utc(2025, 1));
    final first = await commands.correctEntry(
      original: original,
      account: account,
      type: AccountEntryType.expense,
      amount: const Money(minorUnits: 200, currency: 'IRR'),
      occurredAt: DateTime.utc(2026, 1),
    );
    final last = await commands.correctEntry(
      original: first,
      account: account,
      type: AccountEntryType.expense,
      amount: const Money(minorUnits: 300, currency: 'IRR'),
      occurredAt: DateTime.utc(2026, 11),
    );
    var page = await repository.readFinancePage(
      const FinancePageRequest(pageSize: 1),
    );
    expect(page.totalCount, 1);
    expect(page.entries.single.id, last.id);
    await commands.voidEntry(original: last, account: account);
    page = await repository.readFinancePage(const FinancePageRequest());
    expect(page.totalCount, 1);
    expect(page.entries.single.type, AccountEntryType.reversal);
    expect(page.entries.single.referenceId, last.id.value);
  });

  test('SQL evidence callback excludes unrelated ledger rows', () async {
    final unrelated = await record(5, DateTime.utc(2024));
    final original = await record(100, DateTime.utc(2025));
    final replacement = await commands.correctEntry(
      original: original,
      account: account,
      type: AccountEntryType.expense,
      amount: const Money(minorUnits: 200, currency: 'IRR'),
      occurredAt: DateTime.utc(2026),
    );
    final ledger = await repository.listEntries();
    var calls = 0;
    final selection = await DriftFinancePageSelection(database).read(
      const FinancePageRequest(pageSize: 1),
      readEvidence: (ids) async {
        calls++;
        expect(ids, isNot(contains(unrelated.id.value)));
        expect(ids, hasLength(3));
        return ledger.where((entry) => ids.contains(entry.id.value)).toList();
      },
    );
    expect(calls, 1);
    expect(selection.count, 2);
    expect(selection.ids, [replacement.id.value]);
  });

  test(
    'invalid transfer group stays raw and filters select before grouping',
    () async {
      final other = FinancialAccount(
        id: StableId.generate(),
        name: 'دوم',
        currency: 'IRR',
        type: FinancialAccountType.cash,
      );
      await commands.createAccount(other);
      final tags = DriftTagRepository(database);
      final tag = await tags.getOrCreate('فیلتر');
      final group = StableId.generate();
      final legs = <AccountEntry>[];
      for (var i = 0; i < 3; i++) {
        final entry = AccountEntry(
          id: StableId.generate(),
          accountId: i == 0 ? account.id : other.id,
          type: i == 0
              ? AccountEntryType.transferOut
              : AccountEntryType.transferIn,
          amount: const Money(minorUnits: 50, currency: 'IRR'),
          occurredAt: JalaliDate(1405, 2, i + 1).toDateTime(),
          transferGroupId: group,
        );
        await repository.saveEntry(entry);
        legs.add(entry);
      }
      await tags.attach(
        recordId: legs[1].id.value,
        tag: tag,
        type: TaggableType.accountEntry,
      );
      final raw = await repository.readFinancePage(
        const FinancePageRequest(pageSize: 1),
      );
      expect(raw.totalCount, 3);
      final filtered = await repository.readFinancePage(
        FinancePageRequest(
          accountId: other.id,
          tagId: tag.id,
          type: AccountEntryType.transferIn,
          period: FinancePeriod(year: 1405, month: 2),
          page: 90,
          pageSize: 1,
        ),
      );
      expect(filtered.totalCount, 1);
      expect(filtered.page, 0);
      expect(filtered.entries.single.id, legs[1].id);
    },
  );

  test(
    'production result retains page only and summarizes every match',
    () async {
      for (var i = 0; i < 65; i++) {
        await record(
          i + 1,
          DateTime.utc(2026, 11, 1).add(Duration(minutes: i)),
        );
      }
      final first = await repository.readFinancePage(
        const FinancePageRequest(),
      );
      expect(first.entries, hasLength(20));
      expect(first.cardDependencies, hasLength(20));
      expect(first.totalCount, 65);
      expect(first.summaries['IRR']!.outgoing, 2145);
      expect(first.balances[account.id.value]!.minorUnits, -2145);
      final last = await repository.readFinancePage(
        const FinancePageRequest(page: 99),
      );
      expect(last.page, 3);
      expect(last.entries, hasLength(5));
      expect(last.summaries['IRR']!.outgoing, 2145);
      expect(
        first.entries
            .map((e) => e.id)
            .toSet()
            .intersection(last.entries.map((e) => e.id).toSet()),
        isEmpty,
      );
    },
  );

  test(
    'tag/period/type intersect, years and balances stay ledger-wide',
    () async {
      final old = await record(100, JalaliDate(1404, 1, 1).toDateTime());
      final current = await record(200, JalaliDate(1405, 2, 1).toDateTime());
      await record(300, JalaliDate(1405, 2, 2).toDateTime());
      final tags = DriftTagRepository(database);
      final tag = await tags.getOrCreate('آزمون');
      for (final entry in [old, current]) {
        await tags.attach(
          recordId: entry.id.value,
          tag: tag,
          type: TaggableType.accountEntry,
        );
      }
      final result = await repository.readFinancePage(
        FinancePageRequest(
          tagId: tag.id,
          period: FinancePeriod(year: 1405, month: 2),
          type: AccountEntryType.expense,
        ),
      );
      expect(result.entries.map((e) => e.id), [current.id]);
      expect(result.years, [1405, 1404]);
      expect(result.summaries['IRR']!.outgoing, 200);
      expect(result.balances[account.id.value]!.minorUnits, -600);
    },
  );

  test(
    'batch bank snapshots preserve single-account evidence and tokens',
    () async {
      final entry = await record(100, DateTime.utc(2026, 11));
      await BankBalanceStore(database).observe(
        BankBalanceObservation(
          id: StableId.generate().value,
          entryId: entry.id.value,
          accountId: account.id.value,
          irr: 900,
          sourceAmount: 900,
          sourceUnit: 'rial',
          transactionTime: entry.occurredAt,
        ),
      );
      final single = await repository.bankBalance(account.id.value);
      final page = await repository.readFinancePage(const FinancePageRequest());
      final batch = page.bankBalances[account.id.value]!;
      expect(batch.token, single.token);
      expect(batch.latest!.toJson(), single.latest!.toJson());
      expect(batch.ledgerAtReport, single.ledgerAtReport);
      expect(batch.difference, single.difference);
      expect(batch.ambiguous, single.ambiguous);
      expect(batch.activeReconciliation, single.activeReconciliation);
    },
  );

  test(
    'correction evidence and focused hidden original remain complete',
    () async {
      final original = await record(100, DateTime.utc(2026, 11));
      final tags = DriftTagRepository(database);
      final tag = await tags.getOrCreate('سابقه');
      await tags.attach(
        recordId: original.id.value,
        tag: tag,
        type: TaggableType.accountEntry,
      );
      final replacement = await commands.correctEntry(
        original: original,
        account: account,
        type: AccountEntryType.expense,
        amount: const Money(minorUnits: 200, currency: 'IRR'),
        occurredAt: original.occurredAt,
      );
      final result = await repository.readFinancePage(
        const FinancePageRequest(),
      );
      expect(result.totalCount, 1);
      expect(result.entries.single.id, replacement.id);
      expect(result.entries.single.history!.chain, hasLength(3));
      expect(
        result.entries.single.history!.chain
            .firstWhere((item) => item.entry.id == original.id)
            .tags,
        ['سابقه'],
      );
      final focused = await repository.readFinancePage(
        FinancePageRequest(focused: true, focusedEntryId: original.id.value),
      );
      expect(focused.entries.single.id, original.id);
      expect(focused.entries.single.history!.role.corrected, isTrue);
      expect(
        focused.cardDependencies.any(
          (e) =>
              e.type == AccountEntryType.reversal &&
              e.referenceId == original.id.value,
        ),
        isTrue,
      );
      final history = await repository.readFinancePage(
        const FinancePageRequest(showCorrectionHistory: true, pageSize: 1),
      );
      expect(history.totalCount, 3);
      expect(history.summaries['IRR']!.outgoing, 200);
    },
  );

  test(
    'reversal is classified from original outside selected period',
    () async {
      final original = await record(123, JalaliDate(1404, 1, 1).toDateTime());
      await commands.voidEntry(original: original, account: account);
      final result = await repository.readFinancePage(
        FinancePageRequest(
          period: FinancePeriod(
            year: JalaliDate.fromDateTime(DateTime.now()).year,
          ),
          type: AccountEntryType.expense,
        ),
      );
      expect(result.entries.single.type, AccountEntryType.reversal);
      expect(result.summaries['IRR']!.outgoing, -123);
      expect(
        result.entries.single.history!.role.reversalPurpose,
        ReversalPurpose.cancellation,
      );
      expect(result.cardDependencies.map((e) => e.id), contains(original.id));
    },
  );

  test(
    'complete transfer groups before pagination and keeps counterpart',
    () async {
      final other = FinancialAccount(
        id: StableId.generate(),
        name: 'دوم',
        currency: 'IRR',
        type: FinancialAccountType.cash,
      );
      await commands.createAccount(other);
      final group = StableId.generate();
      final legs = <AccountEntry>[];
      for (final type in [
        AccountEntryType.transferIn,
        AccountEntryType.transferOut,
      ]) {
        final entry = AccountEntry(
          id: StableId.generate(),
          accountId: type == AccountEntryType.transferOut
              ? account.id
              : other.id,
          type: type,
          amount: const Money(minorUnits: 700, currency: 'IRR'),
          occurredAt: DateTime.utc(2026, 11),
          transferGroupId: group,
        );
        await repository.saveEntry(entry);
        legs.add(entry);
      }
      await record(50, DateTime.utc(2026, 10));
      final result = await repository.readFinancePage(
        const FinancePageRequest(pageSize: 1),
      );
      expect(result.totalCount, 2);
      expect(result.entries, hasLength(1));
      expect(result.cardDependencies, hasLength(2));
      expect(
        financeTransferAccounts(
          result.entries.single,
          result.cardDependencies,
          result.accounts,
        ),
        isNotNull,
      );
      expect(result.summaries['IRR']!.outgoing, 50);
      final filtered = await repository.readFinancePage(
        FinancePageRequest(accountId: other.id, pageSize: 1),
      );
      expect(filtered.totalCount, 1);
      expect(filtered.entries.single.accountId, other.id);
      expect(
        filtered.cardDependencies.map((e) => e.id),
        containsAll(legs.map((e) => e.id)),
      );
      final focused = await repository.readFinancePage(
        FinancePageRequest(focused: true, focusedEntryId: legs.first.id.value),
      );
      expect(focused.entries.single.id, legs.first.id);
    },
  );
}
