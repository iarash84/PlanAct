import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/data/sms_transfer_metadata.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_balance_acceptance.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';

import 'sms_transfer_review_proposals_test.dart' show stagePartialPair;

void main() {
  for (final linkedAfter in [false, true]) {
    test(
      'exact boundary linkedAfter=$linkedAfter excludes independent later expense',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = DriftFinanceRepository(db);
        final account = FinancialAccount(
          id: StableId.generate(),
          name: 'synthetic',
          currency: 'IRR',
          type: FinancialAccountType.bank,
        );
        await repo.saveAccount(account);
        final boundary = DateTime.utc(2026, 12, 1, 10, 20);
        final linked = AccountEntry(
          id: StableId.generate(),
          accountId: account.id,
          type: AccountEntryType.income,
          amount: Money(minorUnits: 100, currency: 'IRR'),
          occurredAt: linkedAfter
              ? boundary.add(const Duration(seconds: 53))
              : boundary,
        );
        final later = AccountEntry(
          id: StableId.generate(),
          accountId: account.id,
          type: AccountEntryType.expense,
          amount: Money(minorUnits: 20, currency: 'IRR'),
          occurredAt: boundary.add(const Duration(seconds: 54)),
        );
        await repo.saveEntry(linked);
        await repo.saveEntry(later);
        await BankBalanceStore(db).observe(
          BankBalanceObservation(
            id: 'synthetic-report',
            entryId: linked.id.value,
            accountId: account.id.value,
            irr: 150,
            sourceAmount: 150,
            sourceUnit: 'rial',
            transactionTime: boundary,
          ),
        );
        final before = await repo.bankBalance(account.id.value);
        expect(before.ledgerAtReport, linkedAfter ? 0 : 100);
        expect(before.currentLedger, 80);
        expect(before.subsequentEntryCount, linkedAfter ? 2 : 1);
        expect(before.subsequentLedgerEffect, linkedAfter ? 80 : -20);
        expect(
          before.predictedCurrentAfterReconciliation,
          linkedAfter ? 230 : 130,
        );
        expect(before.canReconcile, !linkedAfter);
        if (linkedAfter) {
          expect(before.reportLinkViolations, {
            'synthetic-report': BankReportLinkViolation.afterReportBoundary,
          });
          await expectLater(
            repo.reconcileBankBalance(
              before,
              BankReconciliationReason.unknownAdjustment,
            ),
            throwsA(isA<BankReportReviewRequired>()),
          );
          expect(await repo.listEntries(), hasLength(2));
          expect(
            (await repo.bankBalance(account.id.value)).token,
            before.token,
          );
        } else {
          final adjustment = await repo.reconcileBankBalance(
            before,
            BankReconciliationReason.unknownAdjustment,
          );
          expect(adjustment.amount.minorUnits, 50);
          final after = await repo.bankBalance(account.id.value);
          expect(after.currentLedger, 130);
          expect(after.subsequentLedgerEffect, -20);
          await expectLater(
            repo.reconcileBankBalance(
              before,
              BankReconciliationReason.unknownAdjustment,
            ),
            throwsA(anything),
          );
        }
      },
    );
  }

  test('ordinary partial proposals match shared paired proposals without draft writes', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final original = await stagePartialPair(db);
    final repo = DriftInboxRepository(db);
    final finance = DriftFinanceRepository(db);
    final inbox = InboxUseCases(repo);
    final accounts = await finance.listAccounts();
    for (final item in [original.outgoing, original.incoming]) {
      final proposal = SmsBalanceAcceptance.propose(item, SmsMoneyUnit.rial)!;
      expect(proposal.timeSource, TransactionDateSource.receipt);
      expect(
        proposal.acceptedTime?.toUtc(),
        SmsTransferReviewDraft.propose(
          item,
          SmsMoneyUnit.toman,
        ).draft.occurredAt.toUtc(),
      );
      expect(
        (await repo.listSuggestions())
            .singleWhere((s) => s.id == item.id)
            .draft
            .toReviewJson(),
        item.draft.toReviewJson(),
      );
      final entry = await inbox.confirm(
        suggestion: item,
        account: accounts.firstWhere(
          (a) =>
              a.id ==
              (item.id == original.outgoing.id
                  ? original.fromAccountId
                  : original.toAccountId),
        ),
        finance: finance,
        selectedUnit: SmsMoneyUnit.toman,
        balanceAcceptance: proposal,
      );
      final report = (await BankBalanceStore(
        db,
      ).observations()).singleWhere((o) => o.id == item.id.value);
      expect(report.transactionTime, proposal.acceptedTime?.toUtc());
      expect(entry.occurredAt, proposal.acceptedTime!.toUtc());
      expect(
        (await repo.listSuggestions())
            .singleWhere((s) => s.id == item.id)
            .extractedEvidence!
            .toJson(),
        item.extractedEvidence!.toJson(),
      );
    }
  });

  test('strict accepted metadata rejects malformed known values but permits absence', () {
    void validate(Map<String, dynamic> review) => SmsTransferMetadata.validate(
      metadata: {'inbox_review_v1:synthetic': jsonEncode(review)},
      suggestions: {},
      entries: {},
      imports: {},
    );
    validate({'version': 1});
    final value = SmsBalanceAcceptance(
      unit: SmsMoneyUnit.rial,
      time: DateTime.utc(2026, 1, 1),
      timeSource: TransactionDateSource.receipt,
    ).toJson();
    validate({'balanceAcceptance': value});
    for (final invalid in [
      {...value, 'version': 2},
      {...value, 'time': null},
      {...value, 'unit': 'IRR'},
      {...value, 'extra': true},
      {...value, 'timeSource': 'unknown'},
    ]) {
      expect(() => validate({'balanceAcceptance': invalid}), throwsA(anything));
    }
  });
}
