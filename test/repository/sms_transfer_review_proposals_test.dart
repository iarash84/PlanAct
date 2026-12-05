import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/backup/data/sqlite_backup_snapshot.dart';
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sms_transfer_pair_test.dart' show stagePair;

Future<SmsTransferRequest> stagePartialPair(AppDatabase database) async {
  final accounts = await stagePair(database);
  final inbox = InboxUseCases(DriftInboxRepository(database));
  final outgoing = await inbox.stageSms(
    rawText: 'برداشت مبلغ ۲۵۰۰; balance: 9000 rial; date: 2026-09-19',
    sourceKey: 'partial:out',
    currency: 'IRR',
    importedAt: DateTime(2026, 9, 20, 13, 14, 15),
  );
  final incoming = await inbox.stageSms(
    rawText: 'واریز مبلغ ۲۵۰۰; balance: 6000 rial; time: 12:02:03',
    sourceKey: 'partial:in',
    currency: 'IRR',
    importedAt: DateTime(2026, 9, 21, 17, 18, 19),
  );
  return SmsTransferRequest(
    outgoing: outgoing,
    incoming: incoming,
    fromAccountId: accounts.fromAccountId,
    toAccountId: accounts.toAccountId,
  );
}

SmsTransferRequest proposals(SmsTransferRequest request) => SmsTransferRequest(
  outgoing: SmsTransferReviewDraft.propose(
    request.outgoing,
    SmsMoneyUnit.toman,
  ),
  incoming: SmsTransferReviewDraft.propose(
    request.incoming,
    SmsMoneyUnit.toman,
  ),
  expectedOutgoing: request.outgoing,
  expectedIncoming: request.incoming,
  fromAccountId: request.fromAccountId,
  toAccountId: request.toAccountId,
);

void main() {
  test(
    'partial components use only each receipt and preserve original evidence',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final original = await stagePartialPair(db);
      final request = proposals(original);
      expect(
        request.outgoing.draft.occurredAt.toLocal(),
        DateTime(2026, 9, 19, 13, 14, 15),
      );
      expect(
        request.incoming.draft.occurredAt.toLocal(),
        DateTime(2026, 9, 21, 12, 2, 3),
      );
      expect(request.outgoing.draft.amount.minorUnits, 25000);
      expect(request.outgoing.extractedEvidence!.occurredAt, isNull);
      expect(
        request
            .outgoing
            .extractedEvidence!
            .draft
            .currencyEvidence!
            .effectiveUnit,
        isNull,
      );
      expect(request.outgoing.revision, original.outgoing.revision);
      expect(
        (await DriftInboxRepository(db).listSuggestions())
            .singleWhere((s) => s.id == original.outgoing.id)
            .draft
            .currencyEvidence!
            .effectiveUnit,
        isNull,
      );
      expect(
        SmsTransferPairing.automatic(
          suggestions: [request.outgoing, request.incoming],
          accounts: await DriftFinanceRepository(db).listAccounts(),
          dismissed: {},
        ),
        isEmpty,
      );
      final reviewer = SmsTransferReviewDraft.withDraft(
        request.outgoing,
        TransactionDraft.fromReviewJson({
          ...request.outgoing.draft.toReviewJson(),
          'dateSource': 'reviewer',
          'occurredAt': DateTime(2025, 1, 2, 3, 4).toUtc().toIso8601String(),
        }),
      );
      expect(
        SmsTransferReviewDraft.propose(
          reviewer,
          SmsMoneyUnit.rial,
        ).draft.occurredAt,
        reviewer.draft.occurredAt,
      );
      expect(
        SmsTransferReviewDraft.propose(
          reviewer,
          SmsMoneyUnit.rial,
        ).draft.amount,
        reviewer.draft.amount,
      );
    },
  );

  test(
    'no receipt never borrows stored unknown timestamp or current time',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final original = await stagePartialPair(db);
      final missing = SmsTransferReviewDraft.withDraft(
        original.outgoing,
        TransactionDraft.fromReviewJson({
          ...original.outgoing.draft.toReviewJson(),
          'receivedAt': null,
          'dateSource': 'unknown',
        }),
      );
      final result = SmsTransferReviewDraft.propose(missing, SmsMoneyUnit.rial);
      expect(result.draft.dateSource, TransactionDateSource.unknown);
      expect(SmsTransferPairing.sourceTime(result), isNull);
      expect(SmsTransferReviewDraft.sourceDate('2026-02-31'), isNull);
      expect(SmsTransferReviewDraft.sourceTime('25:00'), isNull);
    },
  );

  test('local proposals commit atomically, validate backup and survive cold reopen/replay', () async {
    final dir = await Directory.systemTemp.createTemp('transfer-proposals-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/live.sqlite');
    var db = AppDatabase(NativeDatabase(file));
    final original = await stagePartialPair(db);
    final request = proposals(original);
    await db.customStatement(
      "CREATE TRIGGER fail_proposal BEFORE INSERT ON account_entries WHEN NEW.account_id = '${request.toAccountId.value}' BEGIN SELECT RAISE(ABORT, 'injected'); END",
    );
    await expectLater(
      DriftInboxRepository(db).confirmTransferPair(request),
      throwsA(anything),
    );
    expect(await DriftFinanceRepository(db).listEntries(), isEmpty);
    final failed = (await DriftInboxRepository(
      db,
    ).listSuggestions()).singleWhere((s) => s.id == original.outgoing.id);
    expect(
      SmsTransferPairing.snapshot(failed),
      SmsTransferPairing.snapshot(original.outgoing),
    );
    await db.customStatement('DROP TRIGGER fail_proposal');
    await DriftInboxRepository(db).confirmTransferPair(request);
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
    addTearDown(db.close);
    final repository = DriftInboxRepository(db);
    await repository.confirmTransferPair(request);
    final saved = (await repository.listSuggestions()).singleWhere(
      (s) => s.id == request.outgoing.id,
    );
    expect(saved.draft.toReviewJson(), request.outgoing.draft.toReviewJson());
    expect(
      saved.extractedEvidence!.toJson(),
      original.outgoing.extractedEvidence!.toJson(),
    );
    expect(saved.revision, original.outgoing.revision + 1);
    expect(await DriftFinanceRepository(db).listEntries(), hasLength(2));
    final observations = await BankBalanceStore(db).observations();
    expect(observations, hasLength(2));
    expect(observations.every((o) => o.transactionTime == null), isTrue);
  });

  test(
    'stale original cannot be bypassed with local reviewed proposals',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final original = await stagePartialPair(db);
      final request = proposals(original);
      await InboxUseCases(DriftInboxRepository(db)).reject(original.incoming);
      await expectLater(
        DriftInboxRepository(db).confirmTransferPair(request),
        throwsA(anything),
      );
      expect(await DriftFinanceRepository(db).listEntries(), isEmpty);
    },
  );
}
