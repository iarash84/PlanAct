import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/presentation/inbox_page.dart';
import 'package:planact/features/inbox/presentation/sms_transfer_review.dart';

import '../repository/bank_recovery_test.dart' show account, chain;
import 'bank_recovery_journey_test.dart' show host, tap, recovery;
import 'inbox_account_selection_test.dart' show selectAccount;

class DelayedRecoveryFinance extends DriftFinanceRepository {
  DelayedRecoveryFinance(super.database);
  Completer<void>? previewGate;
  Completer<void>? recoveryGate;
  int previews = 0;
  int recoveries = 0;

  @override
  Future<BankRecoveryPreview> previewBankRecovery(
    Set<String> accountIds,
  ) async {
    previews++;
    await previewGate?.future;
    return super.previewBankRecovery(accountIds);
  }

  @override
  Future<void> recoverBankReconciliations(BankRecoveryPreview preview) async {
    recoveries++;
    await recoveryGate?.future;
    return super.recoverBankReconciliations(preview);
  }
}

void main() {
  testWidgets(
    'ordinary recovery guards retained sheet during preview and drag',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final finance = DelayedRecoveryFinance(db);
      final a = account('حساب پیامک');
      await chain(db, finance, a);
      final inbox = InboxUseCases(DriftInboxRepository(db));
      await inbox.stageSms(
        rawText: 'برداشت مبلغ ۲۵۰۰ rial; date: 2025-09-20; time: 12:30',
        sourceKey: 'ordinary-pending',
        currency: 'IRR',
      );
      await tester.pumpWidget(
        host(InboxPage(inbox: inbox, finance: finance), false),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('تأیید و ثبت'));
      await selectAccount(tester, a.name);
      await tap(tester, find.byType(Checkbox).last);
      await tap(tester, find.text('تأیید نهایی'));
      finance.previewGate = Completer<void>();
      await tester.ensureVisible(find.widgetWithText(TextButton, recovery));
      await tester.tap(find.widgetWithText(TextButton, recovery));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(finance.previews, 1);
      expect(
        tester.widget<PopScope>(find.byType(PopScope).last).canPop,
        isFalse,
      );
      // The underlying command-bearing sheet is also guarded, not just the dialog.
      expect(
        tester
            .widgetList<PopScope>(find.byType(PopScope))
            .where((p) => !p.canPop)
            .length,
        greaterThanOrEqualTo(2),
      );
      await tester.binding.handlePopRoute();
      await tester.drag(find.byType(AlertDialog), const Offset(0, 500));
      await tester.pump();
      expect(finance.recoveries, 0);
      finance.previewGate!.complete();
      await tester.pumpAndSettle();
      await tap(tester, find.widgetWithText(TextButton, 'انصراف').last);
      expect((await finance.listEntries()).length, 6);
      expect(tester.widget<Checkbox>(find.byType(Checkbox).last).value, isTrue);
      expect(find.text(a.name), findsWidgets);
      await tap(tester, find.widgetWithText(TextButton, recovery));
      await tap(tester, find.text('لغو ۲ تطبیق قبلی'));
      expect((await finance.listEntries()).length, 8);
      expect(
        (await inbox.repository.listSuggestions()).single.status,
        isNot(SuggestionStatus.confirmed),
      );
      expect(tester.widget<Checkbox>(find.byType(Checkbox).last).value, isTrue);
      expect(find.text(a.name), findsWidgets);
      // Recovery commits independently; the retained SMS still needs confirmation.
      await tap(tester, find.text('تأیید نهایی'));
      expect((await finance.listEntries()).length, 9);
      expect(
        (await inbox.repository.listSuggestions()).single.status,
        SuggestionStatus.confirmed,
      );
      expect(finance.recoveries, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'paired recovery retains draft, rejects stale consent, explicit retry only',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final finance = DelayedRecoveryFinance(db);
      final a = account('مبدأ');
      final b = account('مقصد');
      await chain(db, finance, a);
      await finance.saveAccount(b);
      final repository = DriftInboxRepository(db);
      final inbox = InboxUseCases(repository);
      final outgoing = await inbox.stageSms(
        rawText: 'برداشت مبلغ ۲۵۰۰ rial; balance: 9000 rial; date: 2025-09-20; time: 12:00',
        sourceKey: 'recovery:out',
        currency: 'IRR',
      );
      final incoming = await inbox.stageSms(
        rawText: 'واریز مبلغ ۲۵۰۰ rial; balance: 6000 rial; date: 2025-09-20; time: 12:02',
        sourceKey: 'recovery:in',
        currency: 'IRR',
      );
      await tester.pumpWidget(
        host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (_) => SmsTransferReview(
                  outgoing: outgoing,
                  incoming: incoming,
                  repository: repository,
                  finance: finance,
                  inbox: inbox,
                ),
              ),
              child: const Text('open'),
            ),
          ),
          false,
        ),
      );
      await tap(tester, find.text('open'));
      final l10n = planActL10n(tester.element(find.byType(SmsTransferReview)));
      await tap(tester, find.byKey(const ValueKey('from:null')));
      await tap(tester, find.text(a.name).last);
      await tap(tester, find.byKey(const ValueKey('to:null')));
      await tap(tester, find.text(b.name).last);
      await tap(tester, find.text(l10n.smsTransferConfirm));
      expect(find.widgetWithText(TextButton, recovery), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, recovery));
      // Conservative scope includes both active reconciliations, not just latest.
      expect(find.text('لغو ۲ تطبیق قبلی'), findsOneWidget);
      await tap(
        tester,
        find.widgetWithText(TextButton, l10n.commonCancel).last,
      );
      expect((await finance.listEntries()).length, 6);
      expect(find.byKey(ValueKey('from:${a.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('to:${b.id}')), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, recovery));
      // A real intervening write invalidates the displayed preview token.
      await finance.saveEntry(
        AccountEntry(
          id: StableId.generate(),
          accountId: a.id,
          type: AccountEntryType.income,
          amount: const Money(minorUnits: 1, currency: 'IRR'),
          occurredAt: DateTime.utc(2027),
        ),
      );
      await tap(tester, find.text('لغو ۲ تطبیق قبلی'));
      expect(find.text(l10n.bankRecoveryRetry), findsOneWidget);
      expect((await finance.listEntries()).length, 7);
      await tap(tester, find.text(l10n.bankRecoveryRetry));
      finance.recoveryGate = Completer<void>();
      await tester.tap(find.text('لغو ۲ تطبیق قبلی'));
      await tester.pump();
      expect(finance.recoveries, 2);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'لغو ۲ تطبیق قبلی'),
            )
            .onPressed,
        isNull,
      );
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text(l10n.bankRecoveryTitle), findsOneWidget);
      finance.recoveryGate!.complete();
      await tester.pumpAndSettle();
      expect((await finance.listEntries()).length, 9);
      expect(find.byType(SmsTransferReview), findsOneWidget);
      expect(find.byKey(ValueKey('from:${a.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('to:${b.id}')), findsOneWidget);
      expect(
        (await repository.listSuggestions()).every(
          (s) => s.status != SuggestionStatus.confirmed,
        ),
        isTrue,
      );
      expect(find.text(l10n.bankRecoveryDone), findsOneWidget);
      await tap(tester, find.text(l10n.smsTransferConfirm));
      expect(find.byType(SmsTransferReview), findsNothing);
      expect((await finance.listEntries()).length, 11);
      expect(finance.recoveries, 2);
      expect(
        (await repository.listSuggestions()).every(
          (s) => s.status == SuggestionStatus.confirmed,
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
