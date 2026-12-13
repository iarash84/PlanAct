import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/backup/data/sqlite_backup_snapshot.dart';
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_balance_acceptance.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sms_transfer_review_proposals_test.dart'
    show stagePartialPair, proposals;

final boundary = DateTime(2026, 9, 18, 12).toUtc();

Future<void> reconcile(AppDatabase db, StableId accountId) async {
  final finance = DriftFinanceRepository(db);
  final entry = AccountEntry(
    id: StableId.generate(),
    accountId: accountId,
    type: AccountEntryType.income,
    amount: Money(minorUnits: 100, currency: 'IRR'),
    occurredAt: boundary,
  );
  await finance.saveEntry(entry);
  await BankBalanceStore(db).observe(
    BankBalanceObservation(
      id: entry.id.value,
      entryId: entry.id.value,
      accountId: accountId.value,
      irr: 200,
      sourceAmount: 200,
      sourceUnit: 'rial',
      transactionTime: boundary,
    ),
  );
  await finance.reconcileBankBalance(
    await finance.bankBalance(accountId.value),
    BankReconciliationReason.unknownAdjustment,
  );
}

Future<FinancialAccount> setup(AppDatabase db) async {
  final account = FinancialAccount(
    id: StableId.generate(),
    name: 'synthetic bank',
    currency: 'IRR',
    type: FinancialAccountType.bank,
  );
  await DriftFinanceRepository(db).saveAccount(account);
  await reconcile(db, account.id);
  return account;
}

Future<List<Object?>> durableState(AppDatabase db) async => [
  for (final table in [
    'account_entries',
    'schema_metadata',
    'inbox_suggestions',
    'staged_imports',
  ])
    (await db.customSelect('SELECT * FROM $table ORDER BY rowid').get())
        .map((r) => r.data)
        .toList(),
];

void main() {
  test('ordinary initial missing unit/time accepts after active boundary, atomic retry/replay, backup and cold reopen', () async {
    final dir = await Directory.systemTemp.createTemp('bank-initial-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/live.sqlite');
    var db = AppDatabase(NativeDatabase(file));
    addTearDown(() => db.close());
    final account = await setup(db);
    final repo = DriftInboxRepository(db);
    final inbox = InboxUseCases(repo);
    final item = await inbox.stageSms(
      rawText: 'بانک رفاه\nواریز مبلغ 100 ریال\nمانده: 9000',
      sourceKey: 'initial-new',
      currency: 'IRR',
      importedAt: DateTime.utc(2026, 9, 20, 13, 14, 15),
    );
    expect(item.extractedEvidence!.occurredAt, isNull);
    expect(item.extractedEvidence!.reportedBalanceUnit, isNull);
    final accepted = SmsBalanceAcceptance.propose(item, SmsMoneyUnit.toman)!;
    final entry = AccountEntry(
      id: item.draft.id,
      accountId: account.id,
      type: AccountEntryType.income,
      amount: item.draft.amount,
      occurredAt: accepted.acceptedTime!.toUtc(),
      referenceId: item.draft.reference,
      note: item.draft.merchant,
    );
    Future<AccountEntry> confirm() => repo.confirmAtomically(
      suggestionId: item.id,
      expectedRevision: item.revision,
      entry: entry,
      balanceAcceptance: accepted,
      tags: {'synthetic'},
    );
    final before = await durableState(db);
    await db.customStatement(
      "CREATE TRIGGER fail_initial BEFORE INSERT ON schema_metadata WHEN NEW.key LIKE 'bank_observation_review_v1:%' BEGIN SELECT RAISE(ABORT, 'injected'); END",
    );
    await expectLater(confirm(), throwsA(anything));
    expect(await durableState(db), before);
    await db.customStatement('DROP TRIGGER fail_initial');
    await confirm();
    final committed = await durableState(db);
    await confirm();
    expect(await durableState(db), committed);
    final store = BankBalanceStore(db);
    final observation = (await store.observations()).singleWhere(
      (o) => o.id == item.id.value,
    );
    expect(observation.irr, 90000);
    expect(observation.revision, 1);
    expect(observation.transactionTime, accepted.acceptedTime!.toUtc());
    final original = jsonDecode(
      (await db.readMetadata('bank_observation_v1:${item.id.value}'))!,
    ) as Map<String, dynamic>;
    expect(original['sourceUnit'], isNull);
    expect(original['transactionTime'], isNull);
    await expectLater(
      store.review(
        expected: observation,
        accountId: account.id.value,
        sourceAmount: 9001,
        sourceUnit: 'toman',
        transactionTime: observation.transactionTime,
        active: true,
        entries: await DriftFinanceRepository(db).listEntries(),
      ),
      throwsA(isA<BankRecoveryRequired>()),
    );
    expect(await durableState(db), committed);
    final target = File('${dir.path}/backup.sqlite');
    final bytes = await sqliteBackupSnapshot(
      database: db,
      target: target,
      redact: true,
    );
    await target.writeAsBytes(bytes);
    final isolated = sqlite3.open(target.path);
    final schema = SqliteBackupStorage.schema(isolated);
    isolated.close();
    await SqliteBackupStorage(
      live: file,
      schemaVersion: db.schemaVersion,
      expectedSchema: schema,
      snapshot: file.readAsBytes,
      closeLive: () async {},
    ).validatePayload(bytes);
    await db.close();
    db = AppDatabase(NativeDatabase(file));
    expect(await durableState(db), committed);
    expect(
      (await BankBalanceStore(
        db,
      ).observations()).singleWhere((o) => o.id == item.id.value).toJson(),
      observation.toJson(),
    );
    expect(
      (await DriftInboxRepository(
        db,
      ).listSuggestions()).single.extractedEvidence!.toJson(),
      item.extractedEvidence!.toJson(),
    );
  });

  for (final mode in [
    'source-before',
    'source-equal',
    'effective-before',
    'effective-equal',
    'ledger-before',
    'ledger-equal',
  ]) {
    test('$mode blocks ordinary confirmation and rolls back all writes', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final account = await setup(db);
      final inbox = InboxUseCases(DriftInboxRepository(db));
      final sourceOld = mode.startsWith('source');
      final equal = mode.endsWith('equal');
      final oldTime = equal
          ? boundary
          : boundary.subtract(const Duration(seconds: 1));
      final item = await inbox.stageSms(
        rawText:
            'واریز مبلغ ۲۵۰۰; balance: 9000 rial'
            '${sourceOld ? '; date: 2026-09-18; time: ${equal ? '12:00:00' : '11:59:59'}' : ''}',
        sourceKey: mode,
        currency: 'IRR',
        importedAt: mode.startsWith('ledger')
            ? oldTime
            : DateTime.utc(2026, 9, 20, 13),
      );
      if (sourceOld) {
        expect(item.extractedEvidence!.occurredAt?.toUtc(), oldTime);
      }
      final reviewed = sourceOld
          ? await inbox.edit(
              item,
              TransactionDraft.fromReviewJson({
                ...item.draft.toReviewJson(),
                'occurredAt': DateTime.utc(2026, 9, 20, 13).toIso8601String(),
                'dateSource': 'reviewer',
              }),
            )
          : item;
      final before = await durableState(db);
      await expectLater(
        inbox.confirm(
          suggestion: reviewed,
          selectedUnit: SmsMoneyUnit.toman,
          account: account,
          finance: DriftFinanceRepository(db),
          balanceAcceptance: SmsBalanceAcceptance(
            unit: SmsMoneyUnit.rial,
            time: mode.startsWith('effective')
                ? oldTime
                : DateTime.utc(2026, 9, 20, 13),
            timeSource: TransactionDateSource.reviewer,
          ),
        ),
        throwsA(isA<BankRecoveryRequired>()),
      );
      expect(await durableState(db), before);
    });
  }

  test(
    'legacy original and orphan review history cannot enter initial acceptance',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final account = await setup(db);
      final store = BankBalanceStore(db);
      final original = BankBalanceObservation(
        id: 'legacy',
        entryId: 'legacy-entry',
        accountId: account.id.value,
        irr: null,
        sourceAmount: 10,
        sourceUnit: null,
        transactionTime: null,
      );
      await store.observe(original);
      Future<void> accept(BankBalanceObservation value) => store.acceptInitial(
        original: value,
        sourceUnit: 'rial',
        transactionTime: DateTime.utc(2026, 9, 20),
        entries: const [],
      );
      await expectLater(accept(original), throwsA(isA<ValidationError>()));
      final orphan = BankBalanceObservation(
        id: 'orphan',
        entryId: 'orphan-entry',
        accountId: account.id.value,
        irr: null,
        sourceAmount: 10,
        sourceUnit: null,
        transactionTime: null,
      );
      await db.writeMetadata(
        'bank_observation_review_v1:orphan:1',
        jsonEncode({'observationId': 'orphan', 'revision': 1}),
      );
      final before = await durableState(db);
      await expectLater(accept(orphan), throwsA(isA<ValidationError>()));
      expect(await durableState(db), before);
    },
  );

  for (final equal in [false, true]) {
    test(
      'paired second effective report before/equal=$equal rolls back first leg',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final original = await stagePartialPair(db);
        await reconcile(db, original.fromAccountId);
        await reconcile(db, original.toAccountId);
        final local = proposals(original);
        final request = SmsTransferRequest(
          outgoing: local.outgoing,
          incoming: local.incoming,
          expectedOutgoing: original.outgoing,
          expectedIncoming: original.incoming,
          fromAccountId: local.fromAccountId,
          toAccountId: local.toAccountId,
          outgoingBalanceAcceptance: SmsBalanceAcceptance.propose(
            local.outgoing,
            SmsMoneyUnit.rial,
          ),
          incomingBalanceAcceptance: SmsBalanceAcceptance(
            unit: SmsMoneyUnit.rial,
            time: equal
                ? boundary
                : boundary.subtract(const Duration(microseconds: 1)),
            timeSource: TransactionDateSource.reviewer,
          ),
        );
        final before = await durableState(db);
        await expectLater(
          DriftInboxRepository(db).confirmTransferPair(request),
          throwsA(isA<BankRecoveryRequired>()),
        );
        expect(await durableState(db), before);
      },
    );
  }

  test('paired initial acceptance with active boundaries rolls back both legs then replays without duplicate', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final original = await stagePartialPair(db);
    await reconcile(db, original.fromAccountId);
    await reconcile(db, original.toAccountId);
    final local = proposals(original);
    final request = SmsTransferRequest(
      outgoing: local.outgoing,
      incoming: local.incoming,
      expectedOutgoing: original.outgoing,
      expectedIncoming: original.incoming,
      fromAccountId: local.fromAccountId,
      toAccountId: local.toAccountId,
      outgoingBalanceAcceptance: SmsBalanceAcceptance.propose(
        local.outgoing,
        SmsMoneyUnit.rial,
      ),
      incomingBalanceAcceptance: SmsBalanceAcceptance.propose(
        local.incoming,
        SmsMoneyUnit.rial,
      ),
    );
    final repo = DriftInboxRepository(db);
    final before = await durableState(db);
    await db.customStatement(
      "CREATE TRIGGER fail_second_initial BEFORE INSERT ON schema_metadata WHEN NEW.key = 'bank_observation_review_v1:${local.incoming.id.value}:1' BEGIN SELECT RAISE(ABORT, 'injected'); END",
    );
    await expectLater(repo.confirmTransferPair(request), throwsA(anything));
    expect(await durableState(db), before);
    await db.customStatement('DROP TRIGGER fail_second_initial');
    await repo.confirmTransferPair(request);
    final committed = await durableState(db);
    await repo.confirmTransferPair(request);
    expect(await durableState(db), committed);
    expect(await DriftFinanceRepository(db).listEntries(), hasLength(6));
    for (final item in [local.outgoing, local.incoming]) {
      final observation = (await BankBalanceStore(
        db,
      ).observations()).singleWhere((o) => o.id == item.id.value);
      expect(observation.revision, 1);
      expect(observation.transactionTime!.isAfter(boundary), isTrue);
    }
  });
}
