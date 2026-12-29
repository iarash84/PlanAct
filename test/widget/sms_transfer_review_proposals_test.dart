import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/inbox/presentation/sms_review_editor.dart';
import 'package:planact/features/inbox/presentation/inbox_page.dart';
import 'package:planact/features/inbox/presentation/sms_transfer_counterpart_picker.dart';
import 'package:planact/features/inbox/presentation/sms_transfer_review.dart';

import '../repository/sms_transfer_review_proposals_test.dart'
    show stagePartialPair;

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'incoming-first picker pins unit through settings change into review',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final original = await stagePartialPair(db);
      final repository = DriftInboxRepository(db);
      final finance = DriftFinanceRepository(db);
      final unit = MoneyUnitController(null)..value = IranianMoneyUnit.toman;
      addTearDown(unit.dispose);
      await tester.binding.setSurfaceSize(const Size(1000, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MoneyUnitScope(
          controller: unit,
          child: MaterialApp(
            theme: PlanActTheme.light(),
            home: Scaffold(
              body: InboxPage(
                inbox: InboxUseCases(repository),
                finance: finance,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tap(
        tester,
        find.byKey(ValueKey('transfer-counterpart:${original.incoming.id}')),
      );
      expect(find.byType(SmsTransferCounterpartPicker), findsOneWidget);
      unit.value = IranianMoneyUnit.rial;
      await tester.pumpAndSettle();
      final l10n = planActL10n(
        tester.element(find.byType(SmsTransferCounterpartPicker)),
      );
      expect(
        find.text(l10n.smsTransferDefaultUnitProposal('تومان')),
        findsNWidgets(2),
      );
      await tap(tester, find.text(l10n.smsTransferReview));
      expect(find.byType(SmsTransferReview), findsOneWidget);
      expect(
        find.text(l10n.smsTransferDefaultUnitProposal('تومان')),
        findsNWidgets(2),
      );
      expect(find.byKey(const ValueKey('from:null')), findsOneWidget);
      expect(find.byKey(const ValueKey('to:null')), findsOneWidget);
      await tap(tester, find.text(l10n.commonCancel));
      expect(await finance.listEntries(), isEmpty);
      final saved = (await repository.listSuggestions()).singleWhere(
        (s) => s.id == original.incoming.id,
      );
      expect(
        saved.draft.toReviewJson(),
        original.incoming.draft.toReviewJson(),
      );
      expect(saved.revision, original.incoming.revision);
    },
  );
  for (final cancel in [true, false]) {
    testWidgets(
      'local review edits ${cancel ? 'cancel without writes' : 'survive failure and commit once'}',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final original = await stagePartialPair(db);
        final repository = DriftInboxRepository(db);
        final finance = DriftFinanceRepository(db);
        final unit = MoneyUnitController(null)..value = IranianMoneyUnit.toman;
        addTearDown(unit.dispose);
        await tester.binding.setSurfaceSize(const Size(1000, 1800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MoneyUnitScope(
            controller: unit,
            child: MaterialApp(
              theme: PlanActTheme.light(),
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => showDialog<bool>(
                      context: context,
                      builder: (_) => SmsTransferReview(
                        outgoing: original.outgoing,
                        incoming: original.incoming,
                        repository: repository,
                        finance: finance,
                        inbox: InboxUseCases(repository),
                      ),
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tap(tester, find.text('open'));
        final context = tester.element(find.byType(SmsTransferReview));
        final l10n = planActL10n(context);
        expect(find.byKey(const ValueKey('from:null')), findsOneWidget);
        expect(find.byKey(const ValueKey('to:null')), findsOneWidget);
        expect(find.text(l10n.smsTransferReceiptProposal), findsNWidgets(2));
        unit.value = IranianMoneyUnit.rial;
        await tester.pumpAndSettle();
        expect(
          find.text(l10n.smsTransferDefaultUnitProposal('تومان')),
          findsNWidgets(2),
        );

        Future<void> edit(int index) async {
          await tap(tester, find.text(l10n.inboxPageBuildLabel5).at(index));
          final amount = find
              .descendant(
                of: find.byType(SmsReviewEditor),
                matching: find.byType(TextField),
              )
              .first;
          await tester.enterText(amount, '2600');
          await tap(tester, find.text(l10n.smsTransferApplyLocal));
        }

        await edit(0);
        await edit(1);
        Future<void> unchanged() async {
          final saved = (await repository.listSuggestions()).singleWhere(
            (s) => s.id == original.outgoing.id,
          );
          expect(saved.revision, original.outgoing.revision);
          expect(
            saved.draft.toReviewJson(),
            original.outgoing.draft.toReviewJson(),
          );
          expect((await finance.listEntries()).length, 0);
        }

        await unchanged();
        if (cancel) {
          await tap(tester, find.text(l10n.commonCancel));
          await unchanged();
          return;
        }
        final accounts = await finance.listAccounts();
        await tap(tester, find.byKey(const ValueKey('from:null')));
        await tap(
          tester,
          find
              .text(
                accounts
                    .singleWhere((a) => a.id == original.fromAccountId)
                    .name,
              )
              .last,
        );
        await tap(tester, find.byKey(const ValueKey('to:null')));
        await tap(
          tester,
          find
              .text(
                accounts.singleWhere((a) => a.id == original.toAccountId).name,
              )
              .last,
        );
        await db.customStatement(
          "CREATE TRIGGER fail_review BEFORE INSERT ON account_entries BEGIN SELECT RAISE(ABORT, 'test'); END",
        );
        await tap(tester, find.text(l10n.smsTransferConfirm));
        expect(find.text(l10n.smsTransferRetry), findsOneWidget);
        await unchanged();
        await db.customStatement('DROP TRIGGER fail_review');
        await tap(tester, find.text(l10n.smsTransferConfirm));
        expect(find.byType(SmsTransferReview), findsNothing);
        final entries = await finance.listEntries();
        expect(entries.length, 2);
        expect(
          entries.every((e) => e.amount.minorUnits.abs() == 26000),
          isTrue,
        );
        final saved = (await repository.listSuggestions()).singleWhere(
          (s) => s.id == original.outgoing.id,
        );
        expect(saved.revision, original.outgoing.revision + 1);
        expect(saved.draft.currencyEvidence!.effectiveUnit, SmsMoneyUnit.toman);
        expect(
          saved.draft.occurredAt.toLocal(),
          DateTime(2026, 9, 19, 13, 14, 15),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
