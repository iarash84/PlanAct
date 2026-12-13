import 'package:planact/features/backup/data/sqlite_backup_snapshot.dart';
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:sqlite3/sqlite3.dart';

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_balance_acceptance.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';

import 'sms_transfer_review_proposals_test.dart'
    show stagePartialPair, proposals;

void main() {
  for (final actual in [false, true]) {
    test(
      'ordinary balance acceptance actual=$actual preserves originals after reopen',
      () async {
        final dir = await Directory.systemTemp.createTemp('inbox-balance-');
        addTearDown(() => dir.delete(recursive: true));
        final file = File('${dir.path}/live.sqlite');
        var db = AppDatabase(NativeDatabase(file));
        addTearDown(() => db.close());
        final finance = DriftFinanceRepository(db);
        final account = FinancialAccount(
          id: StableId.generate(),
          name: 'bank',
          currency: 'IRR',
          type: FinancialAccountType.bank,
        );
        await finance.saveAccount(account);
        final inbox = InboxUseCases(DriftInboxRepository(db));
        final item = await inbox.stageSms(
          rawText: 'بانک رفاه\nواریز مبلغ 100 ریال\nمانده: 0',
          sourceKey: 'zero',
          currency: 'IRR',
          importedAt: DateTime.utc(2026, 11, 1),
        );
        final original = item.extractedEvidence!.toJson();
        final proposal = SmsBalanceAcceptance.propose(
          item,
          SmsMoneyUnit.toman,
        )!;
        expect(proposal.unit, SmsMoneyUnit.toman);
        expect(proposal.actualTime, isNull);
        final accepted = actual
            ? SmsBalanceAcceptance(
                unit: proposal.unit,
                time: DateTime.utc(2026, 10, 31, 12),
                timeSource: TransactionDateSource.reviewer,
              )
            : proposal;
        await inbox.confirm(
          suggestion: item,
          account: account,
          finance: finance,
          balanceAcceptance: accepted,
        );
        final raw = await db.readMetadata(
          'bank_observation_v1:${item.id.value}',
        );
        final source = jsonDecode(raw!) as Map<String, dynamic>;
        expect(source['sourceAmount'], 0);
        expect(source['sourceUnit'], isNull);
        expect(source['transactionTime'], isNull);
        final target = File('${dir.path}/snapshot.sqlite');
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
        final saved = (await DriftInboxRepository(db).listSuggestions()).single;
        expect(saved.extractedEvidence!.toJson(), original);
        final observation = (await DriftFinanceRepository(
          db,
        ).bankBalance(account.id.value)).observations.single;
        expect(observation.irr, 0);
        expect(observation.sourceUnit, 'toman');
        expect(observation.transactionTime, accepted.acceptedTime?.toUtc());
        if (!actual) {
          expect(
            (await DriftFinanceRepository(db).listEntries()).single.occurredAt,
            accepted.acceptedTime?.toUtc(),
          );
        }
        expect(observation.revision, 1);
        final records = await db
            .customSelect(
              "SELECT value FROM schema_metadata WHERE key LIKE 'inbox%' OR key LIKE 'bank_observation_review%'",
            )
            .get();
        expect(
          records.map((r) => r.read<String>('value')).join(),
          contains(accepted.timeSource.name),
        );
      },
    );
  }

  test('paired explicit balance times roll back together then retry without duplicate money', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final original = await stagePartialPair(db);
    final local = proposals(original);
    final time = DateTime.utc(2026, 9, 19, 12);
    final request = SmsTransferRequest(
      outgoing: local.outgoing,
      incoming: local.incoming,
      expectedOutgoing: original.outgoing,
      expectedIncoming: original.incoming,
      fromAccountId: local.fromAccountId,
      toAccountId: local.toAccountId,
      outgoingBalanceAcceptance: SmsBalanceAcceptance(
        unit: SmsMoneyUnit.rial,
        time: time,
        timeSource: TransactionDateSource.reviewer,
      ),
      incomingBalanceAcceptance: SmsBalanceAcceptance.propose(
        local.incoming,
        SmsMoneyUnit.toman,
      ),
    );
    final repo = DriftInboxRepository(db);
    await db.customStatement(
      "CREATE TRIGGER fail_balance BEFORE INSERT ON schema_metadata WHEN NEW.key LIKE 'bank_observation_review_v1:%' BEGIN SELECT RAISE(ABORT, 'injected'); END",
    );
    await expectLater(repo.confirmTransferPair(request), throwsA(anything));
    expect(await DriftFinanceRepository(db).listEntries(), isEmpty);
    expect(await BankBalanceStore(db).observations(), isEmpty);
    await db.customStatement('DROP TRIGGER fail_balance');
    await repo.confirmTransferPair(request);
    await repo.confirmTransferPair(request);
    expect(await DriftFinanceRepository(db).listEntries(), hasLength(2));
    final source = await BankBalanceStore(db).observations();
    expect(source, hasLength(2));
    final outgoing = (await DriftFinanceRepository(
      db,
    ).bankBalance(request.fromAccountId.value)).observations.single;
    final incoming = (await DriftFinanceRepository(
      db,
    ).bankBalance(request.toAccountId.value)).observations.single;
    expect(outgoing.transactionTime, time);
    expect(
      incoming.transactionTime,
      request.incomingBalanceAcceptance!.acceptedTime?.toUtc(),
    );
    expect(incoming.transactionTime, local.incoming.draft.occurredAt.toUtc());
    expect(
      SmsTransferPairing.automatic(
        suggestions: [local.outgoing, local.incoming],
        accounts: await DriftFinanceRepository(db).listAccounts(),
        dismissed: {},
      ),
      isEmpty,
    );
  });
}
