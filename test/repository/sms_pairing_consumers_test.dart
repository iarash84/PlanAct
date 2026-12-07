import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/features/calendar/data/drift_calendar_transaction_reader.dart';
import 'package:planact/features/calendar/domain/calendar_visibility.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/data/drift_tag_repository.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/application/sms_detection_notifications.dart';
import 'package:planact/features/inbox/data/drift_sms_detection_notification_store.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';
import 'package:planact/features/reports/data/drift_reports_reader.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/today/application/attention_engine.dart';

import 'sms_transfer_pair_test.dart' show stagePair;
import 'sms_detection_notifications_test.dart' show Platform;

void main() {
  test('notification tap re-reads actual paired suggestions and cannot revive confirmed or cancelled money', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final pair = await stagePair(db);
    final repository = DriftInboxRepository(db);
    final platform = Platform();
    final notifications = SmsDetectionNotifications(
      store: DriftSmsDetectionNotificationStore(db),
      platform: platform,
      suggestions: repository.listSuggestions,
    );
    expect(
      (await notifications.resolveTap(pair.outgoing.id.value))!.id,
      pair.outgoing.id,
    );
    expect(await DriftFinanceRepository(db).listEntries(), isEmpty);
    final entries = await repository.confirmTransferPair(pair);
    for (final item in [pair.outgoing, pair.incoming]) {
      expect(await notifications.resolveTap(item.id.value), isNull);
    }
    final finance = DriftFinanceRepository(db);
    await FinanceUseCases(finance).voidEntry(
      original: entries.first,
      account: (await finance.listAccounts()).singleWhere(
        (a) => a.id == pair.fromAccountId,
      ),
    );
    expect(await notifications.resolveTap(pair.outgoing.id.value), isNull);
    expect(await notifications.resolveTap('unknown-payload'), isNull);
    expect(await finance.listEntries(), hasLength(4));
    expect(platform.calls, isEmpty);
  });
  test('paired production data refreshes Calendar reports Today tags and accounts across reopen and cancellation', () async {
    final directory = await Directory.systemTemp.createTemp('pair-consumers-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/state.sqlite');
    var db = AppDatabase(NativeDatabase(file));
    addTearDown(() => db.close());
    final pair = await stagePair(db);
    final originals = [
      pair.outgoing,
      pair.incoming,
    ].map((s) => s.extractedEvidence!.toJson()).toList();
    final filter = ReportFilter(
      from: LocalDate(2026, 9, 20),
      to: LocalDate(2026, 9, 20),
    );
    Future<PersonalReport> report({ReportFilter? selected}) async =>
        buildPersonalReport(
          await DriftReportsReader(db)
              .read(selected ?? filter, now: DateTime(2026, 9, 21)),
          selected ?? filter,
          kind: PersonalReportKind.accounts,
          now: DateTime(2026, 9, 21),
        );
    Future<TodayDashboard> today() async => const AttentionEngine().build(
      now: DateTime(2026, 9, 21),
      commitments: const [],
      plans: const {},
      expectations: const [],
      matches: const [],
      inboxSuggestions: await DriftInboxRepository(db).listSuggestions(),
      entries: await DriftFinanceRepository(db).listEntries(),
      accounts: await DriftFinanceRepository(db).listAccounts(),
    );
    Future<void> verify(int count, int fromBalance, int toBalance) async {
      final projection = await report(
        selected: count == 4
            ? ReportFilter(from: filter.from, to: DateTime.now())
            : filter,
      );
      expect(projection.movements, hasLength(count));
      expect(projection.cashTotals, isEmpty);
      expect(projection.unreviewed, isEmpty);
      expect(
        projection.accounts
            .singleWhere((a) => a.account.id == pair.fromAccountId)
            .closing,
        fromBalance,
      );
      expect(
        projection.accounts
            .singleWhere((a) => a.account.id == pair.toAccountId)
            .closing,
        toBalance,
      );
      final dashboard = await today();
      expect(dashboard.inbox, isEmpty);
      expect(dashboard.attention, isEmpty);
      expect(dashboard.financialSnapshot.unmatchedTransactionCount, 0);
      expect(dashboard.financialSnapshot.balances['IRR'], 0);
      expect(await DriftFinanceRepository(db).listEntries(), hasLength(count));
      expect(await BankBalanceStore(db).observations(), hasLength(2));
    }

    expect((await today()).inbox, hasLength(2));
    expect((await report()).movements, isEmpty);
    final entries = await DriftInboxRepository(db).confirmTransferPair(pair);
    await verify(2, -2500, 2500);
    final tags = DriftTagRepository(db);
    final outgoingTag = await tags.getOrCreate('مبدأ مستقل');
    final incomingTag = await tags.getOrCreate('مقصد مستقل');
    for (final (entry, tag) in [
      (entries[0], outgoingTag),
      (entries[1], incomingTag),
    ]) {
      await tags.attach(
        recordId: entry.id.value,
        tag: tag,
        type: TaggableType.accountEntry,
      );
      final tagged = await report(
        selected: ReportFilter(
          from: filter.from,
          to: filter.to,
          tags: {tag.id},
        ),
      );
      expect(tagged.movements.single.entry.id, entry.id);
      // Account balances intentionally remain full-ledger even in tag-filtered reports.
      expect(
        tagged.accounts
            .singleWhere((a) => a.account.id == pair.fromAccountId)
            .closing,
        -2500,
      );
      expect(tagged.cashTotals, isEmpty);
    }
    Future<void> calendar() async {
      final reader = DriftCalendarTransactionReader(db);
      final rows = await reader.loadRange(
        LocalDate(2026, 9, 20),
        LocalDate(2026, 9, 21),
        const CalendarVisibility(transfers: true),
      );
      expect(rows, hasLength(1));
      expect(rows.single.entry.type, AccountEntryType.transferOut);
      expect(
        rows.single.entry.occurredAt.isAtSameMomentAs(
          pair.outgoing.extractedEvidence!.occurredAt!,
        ),
        isTrue,
      );
      expect(rows.single.accounts.map((a) => a.id).toSet(), {
        pair.fromAccountId,
        pair.toAccountId,
      });
      expect(rows.single.tags.map((t) => t.id).toSet(), {
        outgoingTag.id,
        incomingTag.id,
      });
      expect(
        await reader.loadRange(
          LocalDate(2026, 9, 20),
          LocalDate(2026, 9, 21),
          const CalendarVisibility(income: true, expense: true),
        ),
        isEmpty,
      );
    }

    await calendar();
    await db.close();
    db = AppDatabase(NativeDatabase(file));
    await calendar();
    await verify(2, -2500, 2500);
    final retained = await DriftInboxRepository(db).listSuggestions();
    expect(
      retained.map((s) => s.extractedEvidence!.toJson()).toList(),
      originals,
    );
    final finance = DriftFinanceRepository(db);
    await FinanceUseCases(finance).voidEntry(
      original: entries.first,
      account: (await finance.listAccounts()).singleWhere(
        (a) => a.id == pair.fromAccountId,
      ),
    );
    await DriftInboxRepository(db).confirmTransferPair(pair);
    await verify(4, 0, 0);
    final historical = await report();
    expect(historical.movements, hasLength(2));
    expect(
      historical.accounts
          .singleWhere((a) => a.account.id == pair.fromAccountId)
          .closing,
      -2500,
    );
    expect(
      (await DriftInboxRepository(
        db,
      ).listSuggestions()).every((s) => s.status == SuggestionStatus.confirmed),
      isTrue,
    );
    final observations = await BankBalanceStore(db).observations();
    expect(observations.map((o) => o.irr).toSet(), {9000, 6000});
    expect(
      observations
          .map((o) => o.transactionTime!.millisecondsSinceEpoch)
          .toSet(),
      {
        pair.outgoing.extractedEvidence!.occurredAt!.millisecondsSinceEpoch,
        pair.incoming.extractedEvidence!.occurredAt!.millisecondsSinceEpoch,
      },
    );
  });

  for (final side in ['from', 'to']) {
    test(
      'fresh $side account archive blocks stale pairing with no partial effects',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final pair = await stagePair(db);
        final finance = DriftFinanceRepository(db);
        final account = (await finance.listAccounts()).singleWhere(
          (a) =>
              a.id == (side == 'from' ? pair.fromAccountId : pair.toAccountId),
        );
        await FinanceUseCases(finance).archive(account);
        final inbox = DriftInboxRepository(db);
        await expectLater(
          inbox.confirmTransferPair(pair),
          throwsA(isA<ValidationError>()),
        );
        expect(await finance.listEntries(), isEmpty);
        expect(await BankBalanceStore(db).observations(), isEmpty);
        expect(
          (await inbox.listSuggestions()).every(SmsTransferPairing.eligible),
          isTrue,
        );
        await FinanceUseCases(finance).restore(account);
        await inbox.confirmTransferPair(pair);
        expect(await finance.listEntries(), hasLength(2));
      },
    );
  }

  for (final reviewerTime in [false, true]) {
    test(
      'local unit and ${reviewerTime ? 'reviewer' : 'receipt'} time proposals write only on final confirmation and preserve unknown source evidence',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final accounts = await stagePair(db);
        final repository = DriftInboxRepository(db);
        final inbox = InboxUseCases(repository);
        final outgoing = await inbox.stageSms(
          rawText: 'برداشت مبلغ ۲۵۰',
          sourceKey: 'unresolved:out',
          currency: 'IRR',
          importedAt: DateTime.utc(2026, 11, 30, 8, 15),
        );
        final incoming = await inbox.stageSms(
          rawText: 'واریز مبلغ ۲۵۰۰ rial',
          sourceKey: 'unresolved:in',
          currency: 'IRR',
          importedAt: DateTime.utc(2026, 12, 1, 9, 20),
        );
        SmsTransferRequest request(InboxSuggestion a, InboxSuggestion b) =>
            SmsTransferRequest(
              outgoing: a,
              incoming: b,
              expectedOutgoing: outgoing,
              expectedIncoming: incoming,
              fromAccountId: accounts.fromAccountId,
              toAccountId: accounts.toAccountId,
            );
        Future<List<Map<String, Object?>>> metadata() async =>
            (await db
                    .customSelect('SELECT * FROM schema_metadata ORDER BY key')
                    .get())
                .map((row) => row.data)
                .toList();
        final beforeMetadata = await metadata();
        final beforeSuggestions = (await repository.listSuggestions())
            .map(SmsTransferPairing.snapshot)
            .toList();
        Future<void> expectNoWrites() async {
          expect(
            (await repository.listSuggestions()).map(
              SmsTransferPairing.snapshot,
            ),
            beforeSuggestions,
          );
          expect(await metadata(), beforeMetadata);
          expect(await DriftFinanceRepository(db).listEntries(), isEmpty);
          expect(await BankBalanceStore(db).observations(), isEmpty);
        }

        await expectLater(
          repository.confirmTransferPair(request(outgoing, incoming)),
          throwsA(isA<ValidationError>()),
        );
        // Opening and cancelling a proposed review has no persistence command.
        final cancelled = request(
          SmsTransferReviewDraft.propose(outgoing, SmsMoneyUnit.toman),
          SmsTransferReviewDraft.propose(incoming, SmsMoneyUnit.toman),
        );
        expect(cancelled.outgoing.draft.amount.minorUnits, 2500);
        expect(cancelled.incoming.draft.amount.minorUnits, 2500);
        await expectNoWrites();
        // Reopening can propose another unit, but unequal exact amounts fail.
        await expectLater(
          repository.confirmTransferPair(
            request(
              SmsTransferReviewDraft.propose(outgoing, SmsMoneyUnit.rial),
              SmsTransferReviewDraft.propose(incoming, SmsMoneyUnit.rial),
            ),
          ),
          throwsA(isA<ValidationError>()),
        );
        await expectNoWrites();
        var a = SmsTransferReviewDraft.propose(outgoing, SmsMoneyUnit.toman);
        var b = SmsTransferReviewDraft.propose(incoming, SmsMoneyUnit.toman);
        if (reviewerTime) {
          InboxSuggestion time(InboxSuggestion item, String at) =>
              SmsTransferReviewDraft.withDraft(
                item,
                TransactionDraft.fromReviewJson({
                  ...item.draft.toReviewJson(),
                  'occurredAt': at,
                  'dateSource': 'reviewer',
                }),
              );
          a = time(a, '2026-09-20T12:00:00Z');
          b = time(b, '2026-09-20T12:02:00Z');
        }
        await expectNoWrites();
        final entries = await repository.confirmTransferPair(request(a, b));
        expect(entries.map((e) => e.amount.minorUnits), [2500, 2500]);
        expect(
          entries.map((e) => e.occurredAt.toUtc().toIso8601String()),
          reviewerTime
              ? ['2026-09-20T12:00:00.000Z', '2026-09-20T12:02:00.000Z']
              : ['2026-11-30T08:15:00.000Z', '2026-12-01T09:20:00.000Z'],
        );
        final saved = await repository.listSuggestions();
        for (final (original, reviewed) in [(outgoing, a), (incoming, b)]) {
          final item = saved.singleWhere((s) => s.id == original.id);
          expect(item.status, SuggestionStatus.confirmed);
          expect(item.revision, original.revision + 1);
          expect(item.draft.toReviewJson(), reviewed.draft.toReviewJson());
          expect(
            item.extractedEvidence!.toJson(),
            original.extractedEvidence!.toJson(),
          );
          expect(item.extractedEvidence!.occurredAt, isNull);
          expect(
            item.extractedEvidence!.draft.currencyEvidence!.effectiveUnit,
            original == outgoing ? isNull : SmsMoneyUnit.rial,
          );
        }
        expect(await BankBalanceStore(db).observations(), isEmpty);
      },
    );
  }
}
