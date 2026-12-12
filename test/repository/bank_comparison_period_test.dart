import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:planact/features/backup/data/sqlite_backup_snapshot.dart';
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/data/bank_comparison_metadata.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/domain/bank_comparison_period.dart';
import 'package:planact/features/finance/domain/finance.dart';

BankBalanceObservation report(
  String owner,
  String id,
  DateTime? time, {
  int amount = 100,
  String? entryId,
}) => BankBalanceObservation(
  id: id,
  entryId: entryId ?? 'entry:$id',
  accountId: owner,
  irr: amount,
  sourceAmount: amount,
  sourceUnit: 'rial',
  transactionTime: time,
);

void main() {
  test('captured pending Inbox confirmation stays excluded; new incomplete source blocks', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftFinanceRepository(db);
    final account = FinancialAccount(
      id: StableId.generate(),
      name: 'bank',
      currency: 'IRR',
      type: FinancialAccountType.bank,
    );
    await repo.saveAccount(account);
    final inbox = InboxUseCases(DriftInboxRepository(db));
    const text = 'بانک رفاه\nواریز مبلغ 100 ریال\nمانده: 25';
    final pending = await inbox.stageSms(
      rawText: text,
      sourceKey: 'existing',
      currency: 'IRR',
      importedAt: DateTime.utc(2026, 12, 1),
    );
    await repo.startBankComparisonPeriod(
      await repo.previewBankComparisonPeriod(account.id.value),
    );
    await inbox.confirm(suggestion: pending, account: account, finance: repo);
    var snapshot = await repo.bankBalance(account.id.value);
    expect(snapshot.excludedObservationIds, contains(pending.id.value));
    expect(snapshot.ambiguous, isFalse);
    final fresh = await inbox.stageSms(
      rawText: text,
      sourceKey: 'new',
      currency: 'IRR',
      importedAt: DateTime.utc(2026, 12, 2),
    );
    await inbox.confirm(suggestion: fresh, account: account, finance: repo);
    snapshot = await repo.bankBalance(account.id.value);
    expect(snapshot.excludedObservationIds, isNot(contains(fresh.id.value)));
    expect(snapshot.ambiguous, isTrue);
  });

  test(
    'reset retains active reconciliation and backdated financial write guards',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftFinanceRepository(db);
      final account = FinancialAccount(
        id: StableId.generate(),
        name: 'bank',
        currency: 'IRR',
        type: FinancialAccountType.bank,
      );
      await repo.saveAccount(account);
      final time = DateTime.utc(2026, 12, 1);
      final linked = AccountEntry(
        id: StableId.generate(),
        accountId: account.id,
        type: AccountEntryType.income,
        amount: const Money(minorUnits: 1, currency: 'IRR'),
        occurredAt: time,
      );
      await repo.saveEntry(linked);
      await BankBalanceStore(db).observe(
        report(account.id.value, 'old', time, entryId: linked.id.value),
      );
      await repo.reconcileBankBalance(
        await repo.bankBalance(account.id.value),
        BankReconciliationReason.unknownAdjustment,
      );
      final before = await repo.listEntries();
      await repo.startBankComparisonPeriod(
        await repo.previewBankComparisonPeriod(account.id.value),
      );
      expect(
        (await repo.listEntries()).map((e) => e.id),
        before.map((e) => e.id),
      );
      expect(
        (await repo.previewBankRecovery({account.id.value})).decisions,
        hasLength(1),
      );
      await expectLater(
        repo.saveEntry(
          AccountEntry(
            id: StableId.generate(),
            accountId: account.id,
            type: AccountEntryType.expense,
            amount: Money(minorUnits: 1, currency: 'IRR'),
            occurredAt: time.subtract(const Duration(days: 1)),
          ),
        ),
        throwsA(isA<BankRecoveryRequired>()),
      );
    },
  );
  test('identity and actual-source ordering exclude replay, retain new incomplete blockers', () {
    final time = DateTime.utc(2026, 12, 1);
    final period = BankComparisonPeriod(
      accountId: 'a',
      revision: 1,
      observationIds: {'old'},
      inboxIds: {'delayed'},
      sourceIdentities: {'source'},
      through: time,
    );
    expect(
      period.includes(report('a', 'old', time.add(const Duration(days: 3)))),
      isFalse,
    );
    expect(period.includes(report('a', 'delayed', null)), isFalse);
    expect(
      period.includes(report('a', 'replay', null), sourceIdentity: 'source'),
      isFalse,
    );
    expect(period.includes(report('a', 'equal', time)), isFalse);
    expect(
      period.includes(
        report('a', 'older', time.subtract(const Duration(days: 1))),
      ),
      isFalse,
    );
    expect(period.includes(report('a', 'new', null)), isTrue);
    expect(
      period.includes(
        report('a', 'newer', time.add(const Duration(seconds: 1))),
      ),
      isTrue,
    );
  });

  test('real two-connection stale rejection, append-only periods, cold reopen and strict chain decoding', () async {
    final directory = await Directory.systemTemp.createTemp('bank-period');
    final file = File('${directory.path}/live.sqlite');
    var db = AppDatabase.forTesting(NativeDatabase(file));
    var repository = DriftFinanceRepository(db);
    final account = FinancialAccount(
      id: StableId.generate(),
      name: 'bank',
      currency: 'IRR',
      type: FinancialAccountType.bank,
    );
    await repository.saveAccount(account);
    final owner = account.id.value;
    final time = DateTime.utc(2026, 12, 1);
    await BankBalanceStore(db).observe(report(owner, 'old', time));
    await BankBalanceStore(db).observe(report(owner, 'unknown', null));
    final preview = await repository.previewBankComparisonPeriod(owner);
    expect((await repository.bankBalance(owner)).ambiguous, isTrue);
    final otherDb = AppDatabase.forTesting(NativeDatabase(file));
    final other = DriftFinanceRepository(otherDb);
    await other.startBankComparisonPeriod(preview);
    await expectLater(
      repository.startBankComparisonPeriod(preview),
      throwsA(isA<ValidationError>()),
    );
    var snapshot = await repository.bankBalance(owner);
    expect(snapshot.periodRevision, 1);
    await expectLater(
      repository.deleteAccount(account.id),
      throwsA(isA<ValidationError>()),
    );
    expect(snapshot.latest, isNull);
    expect(snapshot.ambiguous, isFalse);
    expect(snapshot.excludedObservationIds, {'old', 'unknown'});
    expect(await repository.listEntries(), isEmpty);
    await BankBalanceStore(db).observe(report(owner, 'equal', time));
    await BankBalanceStore(db)
        .observe(report(owner, 'newer', time.add(const Duration(days: 1))));
    snapshot = await repository.bankBalance(owner);
    expect(snapshot.latest!.id, 'newer');
    await BankBalanceStore(db).observe(report(owner, 'new-incomplete', null));
    expect((await repository.bankBalance(owner)).ambiguous, isTrue);
    final second = await repository.previewBankComparisonPeriod(owner);
    await repository.startBankComparisonPeriod(second);
    expect((await repository.bankBalance(owner)).ambiguous, isFalse);
    final rows = await db.select(db.schemaMetadata).get();
    final metadata = {for (final row in rows) row.key: row.value};
    expect(
      BankComparisonMetadata.validate(
        metadata: metadata,
        accountIds: {owner},
      ).length,
      2,
    );
    final key = '${BankComparisonMetadata.prefix}$owner:2';
    final audit = jsonDecode(metadata[key]!) as Map<String, dynamic>;
    audit['previousRevision'] = 0;
    expect(
      () => BankComparisonMetadata.validate(
        metadata: {...metadata, key: jsonEncode(audit)},
        accountIds: {owner},
      ),
      throwsFormatException,
    );
    expect(
      () => BankComparisonMetadata.validate(metadata: metadata, accountIds: {}),
      throwsFormatException,
    );
    final token = (await repository.bankBalance(owner)).token;
    final bytes = await sqliteBackupSnapshot(
      database: db,
      target: File('${directory.path}/snapshot.sqlite'),
      redact: true,
    );
    final sql = sqlite3.open(file.path);
    final schema = SqliteBackupStorage.schema(sql);
    sql.close();
    final validator = SqliteBackupStorage(
      live: file,
      schemaVersion: db.schemaVersion,
      expectedSchema: schema,
      snapshot: file.readAsBytes,
      closeLive: () async {},
    );
    await validator.validatePayload(bytes);
    final restored = File('${directory.path}/restored.sqlite');
    await restored.writeAsBytes(bytes);
    final restoredDb = AppDatabase.forTesting(NativeDatabase(restored));
    expect(
      (await DriftFinanceRepository(restoredDb).bankBalance(owner)).token,
      token,
    );
    await restoredDb.close();
    final corrupt = sqlite3.open(restored.path);
    corrupt.execute('UPDATE schema_metadata SET value = ? WHERE key = ?', [
      jsonEncode(audit),
      key,
    ]);
    corrupt.close();
    await expectLater(
      validator.validatePayload(await restored.readAsBytes()),
      throwsA(anything),
    );
    await otherDb.close();
    await db.close();
    db = AppDatabase.forTesting(NativeDatabase(file));
    repository = DriftFinanceRepository(db);
    expect((await repository.bankBalance(owner)).token, token);
    expect((await repository.bankBalance(owner)).observations.length, 5);
    expect(await repository.listEntries(), isEmpty);
    await db.close();
    await directory.delete(recursive: true);
  });
}
