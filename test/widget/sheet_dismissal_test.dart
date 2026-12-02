import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/presentation/planact_form_sheet.dart';
import 'package:planact/core/presentation/planact_sheet_drag_handle.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/presentation/inbox_page.dart';

Finder get handle => find.byType(PlanActSheetDragHandle);

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'drag cancels, busy blocks drag/Back, retry retains draft $dark',
      (tester) async {
        final draft = TextEditingController(text: 'پیش‌نویس');
        addTearDown(draft.dispose);
        var saves = 0;
        Object? result = 'not closed';
        late StateSetter update;
        var busy = false;
        Completer<void>? pending;
        String? error;
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await showModalBottomSheet<bool>(
                      context: context,
                      isScrollControlled: true,
                      isDismissible: false,
                      showDragHandle: false,
                      builder: (context) => StatefulBuilder(
                        builder: (context, setState) {
                          update = setState;
                          return PlanActFormSheet(
                            title: 'فرم',
                            isLoading: busy,
                            error: error,
                            onPrimary: () async {
                              saves++;
                              pending = Completer<void>();
                              update(() {
                                busy = true;
                                error = null;
                              });
                              try {
                                await pending!.future;
                              } catch (_) {
                                if (context.mounted) {
                                  update(() => error = 'ذخیره انجام نشد');
                                }
                              } finally {
                                if (context.mounted) {
                                  update(() => busy = false);
                                }
                              }
                            },
                            child: TextField(controller: draft),
                          );
                        },
                      ),
                    );
                  },
                  child: const Text('بازکردن'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('بازکردن'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'تغییر کاربر');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        await tester.drag(handle, const Offset(0, 600));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(PlanActFormSheet), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(find.byType(PlanActFormSheet), findsOneWidget);
        pending!.completeError(StateError('test failure'));
        await tester.pumpAndSettle();
        expect(find.text('ذخیره انجام نشد'), findsOneWidget);
        expect(draft.text, 'تغییر کاربر');
        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        pending!.complete();
        await tester.pumpAndSettle();
        expect(draft.text, 'تغییر کاربر');
        // After retry releases admission, cancellation still returns no result.
        await tester.drag(handle, const Offset(0, 600));
        await tester.pumpAndSettle();
        expect(find.byType(PlanActFormSheet), findsNothing);
        expect(result, isNull);
        expect(saves, 2);
        await tester.tap(find.text('بازکردن'));
        await tester.pumpAndSettle();
        expect(draft.text, 'تغییر کاربر');
        await tester.drag(handle, const Offset(0, 600));
        await tester.pumpAndSettle();
        expect(saves, 2);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Inbox confirmation and editor drag cancel without SQLite writes',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final finance = DriftFinanceRepository(db);
      final inbox = InboxUseCases(DriftInboxRepository(db));
      await finance.saveAccount(
        FinancialAccount(
          id: StableId.generate(),
          name: 'نقد',
          currency: 'IRR',
          type: FinancialAccountType.cash,
        ),
      );
      await inbox.stageSms(
        rawText: 'برداشت مبلغ 2500\nتاریخ: 2026-10-14\nساعت: 12:30',
        sourceKey: 'sheet-dismissal',
        currency: 'IRR',
      );
      final before = (await inbox.repository.listSuggestions()).single;
      var refreshes = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: PlanActTheme.light(),
          home: Scaffold(
            body: InboxPage(
              inbox: inbox,
              finance: finance,
              onDataChanged: () async => refreshes++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final action in ['تأیید و ثبت', 'ویرایش']) {
        await tester.ensureVisible(find.text(action));
        await tester.pumpAndSettle();
        await tester.tap(find.text(action));
        await tester.pumpAndSettle();
        expect(find.byType(PlanActFormSheet), findsOneWidget);
        await tester.drag(handle, const Offset(0, 800));
        await tester.pumpAndSettle();
        expect(find.byType(PlanActFormSheet), findsNothing);
        final after = (await inbox.repository.listSuggestions()).single;
        expect(after.revision, before.revision);
        expect(after.status, before.status);
        expect(after.draft.currencyEvidence!.requiresSelection, isTrue);
        expect(await finance.listEntries(), isEmpty);
        expect(refreshes, 0);
      }
      await tester.pumpWidget(const SizedBox());
    },
  );
}
