import 'dart:io';

import 'package:drift/native.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/backup/data/sqlite_backup_snapshot.dart';
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/domain/finance_transfer_grouping.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';

Future<SmsTransferRequest> stagePair(
  AppDatabase database, {
  String sourcePrefix = 'pair',
}) async {
  final finance = DriftFinanceRepository(database);
  final from = FinancialAccount(
    id: StableId.generate(),
    name: 'مبدأ',
    currency: 'IRR',
    type: FinancialAccountType.bank,
  );
  final to = FinancialAccount(
    id: StableId.generate(),
    name: 'مقصد',
    currency: 'IRR',
    type: FinancialAccountType.bank,
  );
  await finance.saveAccount(from);
  await finance.saveAccount(to);
  final inbox = InboxUseCases(DriftInboxRepository(database));
  final outgoing = await inbox.stageSms(
    rawText: 'برداشت مبلغ ۲۵۰۰ rial; balance: 9000 rial; date: 2026-09-20; time: 12:00',
    sourceKey: '$sourcePrefix:out',
    currency: 'IRR',
    importedAt: DateTime.utc(2026, 9, 20),
  );
  final incoming = await inbox.stageSms(
    rawText: 'واریز مبلغ ۲۵۰۰ rial; balance: 6000 rial; date: 2026-09-20; time: 12:02',
    sourceKey: '$sourcePrefix:in',
    currency: 'IRR',
    importedAt: DateTime.utc(2026, 9, 20),
  );
  return SmsTransferRequest(
    outgoing: outgoing,
    incoming: incoming,
    fromAccountId: from.id,
    toAccountId: to.id,
  );
}

void main() {
  test('independent SQLite connections cannot duplicate a transfer', () async {
    final directory = await Directory.systemTemp.createTemp(
      'planact-pair-race-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/state.sqlite');
    final first = AppDatabase(NativeDatabase.createInBackground(file));
    addTearDown(first.close);
    final request = await stagePair(first);
    final second = AppDatabase(NativeDatabase.createInBackground(file));
    addTearDown(second.close);
    await second.readMetadata('schema_version');
    final results = await Future.wait([
      for (final database in [first, second])
        DriftInboxRepository(database)
            .confirmTransferPair(request)
            .then((_) => true, onError: (Object _) => false),
    ]);
    expect(results, contains(true));
    await DriftInboxRepository(second).confirmTransferPair(request);
    expect(await DriftFinanceRepository(first).listEntries(), hasLength(2));
  });
  test('pair confirmation is atomic, concurrent replay and cold reopen are idempotent', () async {
    final directory = await Directory.systemTemp.createTemp('planact-pair-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/state.sqlite');
    final database = AppDatabase(NativeDatabase(file));
    var closed = false;
    addTearDown(() async {
      if (!closed) await database.close();
    });
    final request = await stagePair(database);
    final repository = DriftInboxRepository(database);
    final results = await Future.wait([
      repository.confirmTransferPair(request),
      repository.confirmTransferPair(request),
    ]);
    expect(results.first.map((e) => e.id), results.last.map((e) => e.id));
    final entries = await DriftFinanceRepository(database).listEntries();
    expect(entries, hasLength(2));
    final observations = await BankBalanceStore(database).observations();
    expect(observations, hasLength(2));
    for (final (item, account, amount) in [
      (request.outgoing, request.fromAccountId, 9000),
      (request.incoming, request.toAccountId, 6000),
    ]) {
      final report = observations.singleWhere((o) => o.id == item.id.value);
      expect(report.accountId, account.value);
      expect(report.entryId, item.draft.id.value);
      expect(report.irr, amount);
      expect(
        report.transactionTime!.isAtSameMomentAs(
          item.extractedEvidence!.occurredAt!,
        ),
        isTrue,
      );
    }
    expect(entries.map((e) => e.type).toSet(), {
      AccountEntryType.transferOut,
      AccountEntryType.transferIn,
    });
    expect(entries.map((e) => e.transferGroupId).toSet(), hasLength(1));
    expect(
      (await repository.listSuggestions()).every(
        (s) => s.status == SuggestionStatus.confirmed,
      ),
      isTrue,
    );
    expect(groupFinanceTransfers(entries, entries), hasLength(1));
    expect(
      groupFinanceTransfers(
        entries.where((e) => e.accountId == request.toAccountId),
        entries,
      ).single.type,
      AccountEntryType.transferIn,
    );
    expect(
      groupFinanceTransfers(entries, entries, focused: true),
      hasLength(2),
    );
    final target = File('${directory.path}/snapshot.sqlite');
    final bytes = await sqliteBackupSnapshot(
      database: database,
      target: target,
      redact: true,
    );
    await target.writeAsBytes(bytes);
    final isolated = sqlite3.open(target.path);
    final schema = SqliteBackupStorage.schema(isolated);
    isolated.close();
    final storage = SqliteBackupStorage(
      live: file,
      schemaVersion: database.schemaVersion,
      expectedSchema: schema,
      snapshot: file.readAsBytes,
      closeLive: () async {},
    );
    await storage.validatePayload(bytes);
    final corrupted = sqlite3.open(target.path);
    corrupted.execute(
      "DELETE FROM schema_metadata WHERE key LIKE 'sms_transfer_pair_v1:%'",
    );
    corrupted.close();
    await expectLater(
      storage.validatePayload(await target.readAsBytes()),
      throwsA(anything),
    );
    final finance = DriftFinanceRepository(database);
    final original = entries.first;
    final account = (await finance.listAccounts()).singleWhere(
      (a) => a.id == original.accountId,
    );
    await FinanceUseCases(finance)
        .voidEntry(original: original, account: account);
    expect(await finance.listEntries(), hasLength(4));
    await repository.confirmTransferPair(request);
    expect(await finance.listEntries(), hasLength(4));
    await database.close();
    closed = true;
    final reopened = AppDatabase(NativeDatabase(file));
    addTearDown(reopened.close);
    expect(
      await DriftInboxRepository(reopened).confirmTransferPair(request),
      hasLength(2),
    );
    expect(await DriftFinanceRepository(reopened).listEntries(), hasLength(4));
    expect(await BankBalanceStore(reopened).observations(), hasLength(2));
  });

  test('pair dismissal survives reopen without rejecting either SMS', () async {
    final directory = await Directory.systemTemp.createTemp('planact-dismiss-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/state.sqlite');
    final database = AppDatabase(NativeDatabase(file));
    final request = await stagePair(database);
    await DriftInboxRepository(database)
        .dismissTransferPair(request.outgoing, request.incoming);
    await database.close();
    final reopened = AppDatabase(NativeDatabase(file));
    addTearDown(reopened.close);
    final repository = DriftInboxRepository(reopened);
    expect(await repository.dismissedTransferPairs(), {request.pairKey});
    expect(
      (await repository.listSuggestions()).every(SmsTransferPairing.eligible),
      isTrue,
    );
    expect(await DriftFinanceRepository(reopened).listEntries(), isEmpty);
    await repository.confirmTransferPair(request);
    expect(await DriftFinanceRepository(reopened).listEntries(), hasLength(2));
  });

  test('failure on second leg rolls back first leg and both decisions', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final request = await stagePair(database);
    await database.customStatement(
      "CREATE TRIGGER fail_pair BEFORE INSERT ON account_entries WHEN NEW.account_id = '${request.toAccountId.value}' BEGIN SELECT RAISE(ABORT, 'injected'); END",
    );
    await expectLater(
      DriftInboxRepository(database).confirmTransferPair(request),
      throwsA(anything),
    );
    expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
    expect(
      (await DriftInboxRepository(
        database,
      ).listSuggestions()).every(SmsTransferPairing.eligible),
      isTrue,
    );
  });

  test(
    'a rejected counterpart cannot be confirmed from a stale pair',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final request = await stagePair(database);
      final repository = DriftInboxRepository(database);
      await InboxUseCases(repository).reject(request.incoming);
      await expectLater(
        repository.confirmTransferPair(request),
        throwsA(anything),
      );
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
    },
  );
}
