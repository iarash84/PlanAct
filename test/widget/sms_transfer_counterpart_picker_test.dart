import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';
import 'package:planact/features/inbox/presentation/inbox_page.dart';
import 'package:planact/features/inbox/presentation/sms_review_editor.dart';
import 'package:planact/features/inbox/presentation/sms_transfer_counterpart_picker.dart';
import 'package:planact/features/inbox/presentation/sms_transfer_review.dart';
import 'package:planact/l10n/generated/app_localizations_fa.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'manual picker rich evidence and no writes at 320/2x dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final repository = DriftInboxRepository(db);
        final inbox = InboxUseCases(repository);
        final finance = DriftFinanceRepository(db);
        final source = await inbox.stageSms(
          rawText: 'برداشت مبلغ ۲۵۰۰ rial; date: 2026-12-04; time: 12:00',
          sourceKey: 'picker:source',
          currency: 'IRR',
          importedAt: DateTime.now().toUtc(),
        );
        final candidates = <InboxSuggestion>[];
        for (var index = 0; index < 4; index++) {
          final staged = await inbox.stageSms(
            rawText:
                'واریز مبلغ ${index == 3 ? 9000 : 2500} rial'
                '${index < 2 ? '; date: 2026-12-04; time: 12:0${index + 2}' : ''}',
            sourceKey: 'picker:$index',
            currency: 'IRR',
            importedAt: DateTime.now().toUtc(),
          );
          final edited = staged.withDraft(
            TransactionDraft.fromReviewJson({
              ...staged.draft.toReviewJson(),
              'bank': index == 0
                  ? 'ملت'
                  : index == 1
                  ? 'ملی'
                  : null,
              'sourceAddress': index == 0
                  ? 'BANK MELLAT LONG SENDER'
                  : index == 1
                  ? 'BANK MELLI'
                  : null,
              'accountHint': index < 2 ? '1234567890123456' : null,
              'reference': index < 2 ? '9876543210987654' : null,
              'receivedAt': index == 3
                  ? null
                  : DateTime(2026, 12, 5, 18, 30 + index).toIso8601String(),
              if (index == 1) 'dateSource': 'reviewer',
              if (index == 1)
                'occurredAt': DateTime(2026, 12, 4, 14, 45).toIso8601String(),
            }),
          );
          await repository.saveSuggestion(edited);
          candidates.add(edited);
        }
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(2)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
            home: Scaffold(
              body: InboxPage(inbox: inbox, finance: finance),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final before = (await repository.listSuggestions())
            .map(SmsTransferPairing.snapshot)
            .toList();
        final metadata =
            (await db
                    .customSelect('SELECT * FROM schema_metadata ORDER BY key')
                    .get())
                .map((r) => r.data)
                .toList();
        final entry = find.byKey(ValueKey('transfer-counterpart:${source.id}'));
        await tester.scrollUntilVisible(
          entry,
          500,
          scrollable: find.byType(Scrollable).first,
        );
        await _tap(tester, entry);
        final picker = find.byType(SmsTransferCounterpartPicker);
        expect(picker, findsOneWidget);
        expect(
          tester
              .widget<SmsTransferCounterpartPicker>(picker)
              .candidates
              .map((s) => s.id)
              .toSet(),
          candidates.map((s) => s.id).toSet(),
        );
        final l10n = AppLocalizationsFa();
        expect(find.text(l10n.smsTransferSourceMessage), findsOneWidget);
        for (var index = 0; index < candidates.length; index++) {
          final candidate = candidates[index];
          final card = find.byKey(
            ValueKey('transfer-candidate:${candidate.id}'),
          );
          Finder inside(Finder target) =>
              find.descendant(of: card, matching: target);
          await tester.ensureVisible(card);
          await tester.pumpAndSettle();
          if (index < 2) {
            expect(
              inside(
                find.text(l10n.inboxPageBuildChildren12(candidate.draft.bank!)),
              ),
              findsOneWidget,
            );
            expect(
              inside(find.textContaining(candidate.draft.sourceAddress!)),
              findsOneWidget,
            );
            expect(
              inside(
                find.textContaining(
                  maskedSmsEvidence(candidate.draft.accountHint),
                ),
              ),
              findsOneWidget,
            );
            final time = SmsTransferPairing.sourceTime(candidate)!;
            expect(
              inside(
                find.text(
                  index == 1
                      ? l10n.inboxPageBuildChildren10(smsReviewTimestamp(time))
                      : l10n.inboxPageBuildChildren8(smsReviewTimestamp(time)),
                ),
              ),
              findsOneWidget,
            );
          } else {
            expect(
              inside(find.text(l10n.inboxPageBuildChildren11)),
              findsOneWidget,
            );
            expect(inside(find.textContaining('بانک:')), findsNothing);
            expect(inside(find.textContaining('فرستنده پیامک:')), findsNothing);
            expect(
              inside(
                find.textContaining(
                  smsReviewTimestamp(candidate.draft.occurredAt),
                ),
              ),
              findsNothing,
            );
          }
          expect(
            inside(
              find.text(
                candidate.draft.receivedAt == null
                    ? l10n.inboxPageBuildChildren6
                    : l10n.inboxPageBuildChildren7(
                        smsReviewTimestamp(candidate.draft.receivedAt!),
                      ),
              ),
            ),
            findsOneWidget,
          );
          await _tap(tester, inside(find.text(l10n.inboxPageBuildLabel2)));
          expect(inside(find.byType(SmsOriginalEvidence)), findsOneWidget);
          expect(inside(find.textContaining('1234567890123456')), findsNothing);
          expect(inside(find.textContaining('9876543210987654')), findsNothing);
          expect(find.byType(SmsTransferReview), findsNothing);
          await _tap(tester, inside(find.text(l10n.inboxPageBuildLabel)));
        }
        await _tap(tester, find.text(l10n.commonCancel));
        expect(picker, findsNothing);
        await _tap(tester, entry);
        final chosen = find.byKey(
          ValueKey('transfer-candidate:${candidates[1].id}'),
        );
        await _tap(
          tester,
          find.descendant(
            of: chosen,
            matching: find.byType(SimpleDialogOption),
          ),
        );
        final review = tester.widget<SmsTransferReview>(
          find.byType(SmsTransferReview),
        );
        expect(review.outgoing.id, source.id);
        expect(review.incoming.id, candidates[1].id);
        expect(await finance.listEntries(), isEmpty);
        await _tap(tester, find.text(l10n.commonCancel));
        expect(
          (await repository.listSuggestions())
              .map(SmsTransferPairing.snapshot)
              .toList(),
          before,
        );
        expect(
          (await db
                  .customSelect('SELECT * FROM schema_metadata ORDER BY key')
                  .get())
              .map((r) => r.data)
              .toList(),
          metadata,
        );
        expect(await repository.dismissedTransferPairs(), isEmpty);
        expect(await finance.listEntries(), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
