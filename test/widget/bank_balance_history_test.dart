import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/bank_balance_panel.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      '1000 reports stay off card; history browsing writes nothing $dark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = DriftFinanceRepository(db);
        final account = FinancialAccount(
          id: StableId.generate(),
          name: 'بانک',
          currency: 'IRR',
          type: FinancialAccountType.bank,
        );
        await repo.saveAccount(account);
        await db.transaction(() async {
          final store = BankBalanceStore(db);
          for (var i = 0; i < 1000; i++) {
            await store.observe(
              BankBalanceObservation(
                id: '$i',
                entryId: '$i',
                accountId: account.id.value,
                irr: i,
                sourceAmount: i,
                sourceUnit: 'rial',
                transactionTime: DateTime.utc(
                  2026,
                  1,
                  1,
                ).add(Duration(minutes: i)),
              ),
            );
          }
        });
        final snapshot = await repo.bankBalance(account.id.value);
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
              body: SingleChildScrollView(
                child: BankBalancePanel(
                  snapshot: snapshot,
                  repository: repo,
                  onChanged: () async {},
                  enabled: true,
                ),
              ),
            ),
          ),
        );
        expect(snapshot.latest!.irr, 999);
        expect(find.byType(ListTile), findsNothing);
        expect(find.byIcon(Icons.edit_outlined), findsNothing);
        await tester.tap(find.text('تاریخچهٔ گزارش‌های موجودی'));
        await tester.pumpAndSettle();
        expect(find.byType(ListTile), findsWidgets);
        expect(find.byType(ListTile).evaluate().length, lessThan(30));
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(CloseButton));
        await tester.pumpAndSettle();
        expect(find.byType(ListTile), findsNothing);
        expect(
          (await repo.bankBalance(account.id.value)).token,
          snapshot.token,
        );
        expect(await repo.listEntries(), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
