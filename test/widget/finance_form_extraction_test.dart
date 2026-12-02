import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/core/presentation/planact_sheet_drag_handle.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/account_reorder_sheet.dart';
import 'package:planact/features/finance/presentation/finance_transaction_form.dart';
import 'package:planact/features/finance/presentation/financial_account_picker.dart';

void main() {
  for (final income in [false, true]) {
    testWidgets(
      'extracted form retains draft, pins unit and guards retry: $income',
      (tester) async {
        final repository = InMemoryFinanceRepository();
        final account = FinancialAccount(
          id: StableId.generate(),
          name: 'Test account',
          currency: 'IRR',
          type: FinancialAccountType.bank,
        );
        await repository.saveAccount(account);
        final unit = MoneyUnitController(null)..value = IranianMoneyUnit.toman;
        addTearDown(unit.dispose);
        final attempts = <FinanceTransactionSubmission>[];
        final errors = <Object>[];
        final pending = Completer<void>();
        var refreshed = 0;
        var finished = false;
        bool? result;
        await tester.pumpWidget(
          MoneyUnitScope(
            controller: unit,
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () async {
                      result = await showFinanceTransactionForm(
                        context,
                        repository: repository,
                        income: income,
                        initialTags: {'existing tag'},
                        onCreateAccount: (_) async {},
                        onSaveError: errors.add,
                        onSaved: () async {
                          refreshed++;
                        },
                        onSubmit: (draft) async {
                          attempts.add(draft);
                          if (attempts.length == 1) {
                            await pending.future;
                            throw StateError('injected save failure');
                          }
                        },
                      );
                      finished = true;
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        final picker = tester.widget<FinancialAccountPicker>(
          find.byType(FinancialAccountPicker),
        );
        // Exercise the explicit account selection callback, not an inferred default.
        picker.onChanged(account);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).at(0), '12.3');
        await tester.enterText(find.byType(TextField).at(1), ' retained note ');
        unit.value = IranianMoneyUnit.rial;
        await tester.pumpAndSettle();
        await tester.tap(find.text(PersianCopy.financePageResultPrimaryLabel));
        await tester.pump();
        expect(attempts, hasLength(1));
        await tester.drag(
          find.byType(PlanActSheetDragHandle),
          const Offset(0, 600),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(FinancialAccountPicker), findsOneWidget);
        expect(finished, isFalse);
        pending.complete();
        await tester.pumpAndSettle();
        expect(errors, hasLength(1));
        expect(
          find.text(PersianCopy.financePageResultOnPrimary3),
          findsOneWidget,
        );
        expect(
          tester
              .widget<TextField>(find.byType(TextField).at(1))
              .controller!
              .text,
          ' retained note ',
        );
        await tester.tap(find.text(PersianCopy.financePageResultPrimaryLabel));
        await tester.pumpAndSettle();
        expect(result, isTrue);
        expect(finished, isTrue);
        expect(refreshed, 1);
        expect(attempts, hasLength(2));
        for (final draft in attempts) {
          expect(draft.account.id, account.id);
          expect(draft.amount.minorUnits, 123);
          expect(
            draft.type,
            income ? AccountEntryType.income : AccountEntryType.expense,
          );
          expect(draft.note, 'retained note');
          expect(draft.tags, {'existing tag'});
          expect(draft.occurredAt, attempts.first.occurredAt);
        }
        expect(await repository.listEntries(), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('extracted form drag cancels without submit or refresh', (
    tester,
  ) async {
    var submits = 0;
    var refreshes = 0;
    var finished = false;
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showFinanceTransactionForm(
                  context,
                  repository: InMemoryFinanceRepository(),
                  income: false,
                  onSubmit: (_) async {
                    submits++;
                  },
                  onSaved: () async {
                    refreshes++;
                  },
                  onCreateAccount: (_) async {},
                  onSaveError: (_) {},
                );
                finished = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(PlanActSheetDragHandle),
      const Offset(0, 600),
    );
    await tester.pumpAndSettle();
    expect(finished, isTrue);
    expect(result, isNull);
    expect(submits, 0);
    expect(refreshes, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'reorder sheet copies input and returns only explicit saved order',
    (tester) async {
      final accounts = [
        for (final name in ['first', 'second'])
          FinancialAccount(
            id: StableId.generate(),
            name: name,
            currency: 'IRR',
            type: FinancialAccountType.bank,
          ),
      ];
      List<FinancialAccount>? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showModalBottomSheet<List<FinancialAccount>>(
                    context: context,
                    builder: (_) => AccountReorderSheet(accounts: accounts),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      tester
          .widget<ReorderableListView>(find.byType(ReorderableListView))
          .onReorderItem!(0, 1);
      await tester.pumpAndSettle();
      expect(accounts.first.name, 'first');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(result!.map((a) => a.name), ['second', 'first']);
      expect(tester.takeException(), isNull);
    },
  );
}
