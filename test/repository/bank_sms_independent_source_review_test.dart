import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_balance_acceptance.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';

import 'sms_transfer_review_proposals_test.dart' show stagePartialPair;

void main() {
  for (final directWriter in [false, true]) {
    for (final withBalance in [false, true]) {
      for (final components in ['date', 'time', 'complete', 'reviewer']) {
        test(
          '${directWriter ? 'fresh writer' : 'application'} confirms $components '
          'independently ${withBalance ? 'with' : 'without'} report override',
          () async {
            final db = AppDatabase.forTesting(NativeDatabase.memory());
            addTearDown(db.close);
            final pair = await stagePartialPair(db);
            final repository = DriftInboxRepository(db);
            final useCases = InboxUseCases(repository);
            final source = components == 'date' || components == 'reviewer'
                ? 'date: 2026-09-19'
                : components == 'time'
                ? 'time: 12:02:03'
                : 'date: 2026-09-19; time: 12:02:03';
            var item = await useCases.stageSms(
              rawText:
                  'برداشت مبلغ ۲۵۰۰; $source'
                  '${withBalance ? '; balance: 9000 rial' : ''}',
              sourceKey: 'ordinary:$components:$withBalance:$directWriter',
              currency: 'IRR',
              importedAt: DateTime(2026, 9, 20, 13, 14, 15),
            );
            final expected = components == 'reviewer'
                ? DateTime(2025, 1, 2, 3, 4, 5)
                : components == 'date'
                ? DateTime(2026, 9, 19, 13, 14, 15)
                : components == 'time'
                ? DateTime(2026, 9, 20, 12, 2, 3)
                : DateTime(2026, 9, 19, 12, 2, 3);
            if (components == 'reviewer') {
              item = await useCases.edit(
                item,
                TransactionDraft.fromReviewJson({
                  ...item.draft.toReviewJson(),
                  'occurredAt': expected.toUtc().toIso8601String(),
                  'dateSource': 'reviewer',
                }),
              );
            }
            final originalEvidence = item.extractedEvidence!.toJson();
            final finance = DriftFinanceRepository(db);
            final account = (await finance.listAccounts()).singleWhere(
              (a) => a.id == pair.fromAccountId,
            );
            final reportTime = DateTime(2026, 9, 22, 18, 19, 20);
            final acceptance = withBalance
                ? SmsBalanceAcceptance(
                    unit: SmsMoneyUnit.rial,
                    time: reportTime,
                    timeSource: TransactionDateSource.reviewer,
                  )
                : null;
            final entry = directWriter
                ? await repository.confirmAtomically(
                    suggestionId: item.id,
                    expectedRevision: item.revision,
                    selectedUnit: SmsMoneyUnit.toman,
                    balanceAcceptance: acceptance,
                    entry: AccountEntry(
                      id: StableId.generate(),
                      accountId: account.id,
                      type: AccountEntryType.expense,
                      amount: item.draft
                          .selectUnresolvedCurrency(SmsMoneyUnit.toman)
                          .amount,
                      occurredAt: expected.toUtc(),
                      referenceId: item.draft.reference,
                      note: item.draft.merchant,
                    ),
                  )
                : await useCases.confirm(
                    suggestion: item,
                    account: account,
                    finance: finance,
                    selectedUnit: SmsMoneyUnit.toman,
                    balanceAcceptance: acceptance,
                  );
            expect(entry.occurredAt.toUtc(), expected.toUtc());
            final saved = (await repository.listSuggestions()).singleWhere(
              (s) => s.id == item.id,
            );
            expect(saved.draft.occurredAt.toUtc(), expected.toUtc());
            expect(saved.extractedEvidence!.toJson(), originalEvidence);
            expect(
              saved.draft.dateSource,
              components == 'reviewer'
                  ? TransactionDateSource.reviewer
                  : components == 'complete'
                  ? TransactionDateSource.extracted
                  : TransactionDateSource.receipt,
            );
            final observations = (await finance.bankBalance(account.id.value))
                .observations;
            if (withBalance) {
              expect(observations.single.transactionTime, reportTime.toUtc());
              expect(entry.occurredAt, isNot(reportTime.toUtc()));
            } else {
              expect(observations, isEmpty);
            }
          },
        );
      }
    }
  }
}
