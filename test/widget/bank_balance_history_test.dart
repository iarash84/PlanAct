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
import 'package:planact/features/finance/presentation/finance_page.dart';

void main() {
  testWidgets(
    'actual account menu previews and starts period without money; history labels exclusions',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftFinanceRepository(db);
      final account = FinancialAccount(
        id: StableId.generate(),
        name: 'bank',
        currency: 'IRR',
        type: FinancialAccountType.bank,
      );
      await repo.saveAccount(account);
      await BankBalanceStore(db).observe(
        BankBalanceObservation(
          id: 'old',
          entryId: 'old',
          accountId: account.id.value,
          irr: null,
          sourceAmount: 100,
          sourceUnit: null,
          transactionTime: null,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: PlanActTheme.light(),
          home: Scaffold(
            body: FinancePage(repository: repo, manageAccounts: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final menu = find.byKey(ValueKey('account-menu:${account.id.value}'));
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('شروع دورهٔ جدید مقایسهٔ موجودی'));
      await tester.pumpAndSettle();
      expect((await repo.bankBalance(account.id.value)).periodRevision, 0);
      await tester.tap(find.text('تأیید شروع دورهٔ جدید'));
      await tester.pumpAndSettle();
      expect((await repo.bankBalance(account.id.value)).periodRevision, 1);
      expect(await repo.listEntries(), isEmpty);
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('تاریخچهٔ گزارش‌های موجودی'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('سابقهٔ خارج از دورهٔ فعلی مقایسه'),
        findsOneWidget,
      );
      expect(await repo.listEntries(), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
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
                transactionTime: i == 0
                    ? null
                    : DateTime.utc(2026, 1, 1).add(Duration(minutes: i)),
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
              body: FinancePage(repository: repo, manageAccounts: true),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(snapshot.latest!.irr, 999);
        expect(find.byTooltip('بررسی گزارش موجودی'), findsNothing);
        expect(find.text('تاریخچهٔ گزارش‌های موجودی'), findsNothing);
        final menu = find.byKey(ValueKey('account-menu:${account.id.value}'));
        await tester.ensureVisible(menu);
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(find.text('تاریخچهٔ گزارش‌های موجودی'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('بررسی گزارش موجودی'), findsWidgets);
        expect(find.byKey(const ValueKey('bank-report:999')), findsOneWidget);
        expect(find.byType(ListTile).evaluate().length, lessThan(30));
        final list = find.byType(ListView).last;
        final builder =
            tester.widget<ListView>(list).childrenDelegate
                as SliverChildBuilderDelegate;
        expect(builder.childCount, 21); // 20 reports plus explicit next batch.
        final listContext = tester.element(list);
        expect(
          builder.builder(listContext, 19)!.key,
          const ValueKey('bank-report:980'),
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('bank-history-more')),
          500,
          scrollable: find.descendant(
            of: list,
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('bank-history-more')));
        await tester.pumpAndSettle();
        expect(
          (tester.widget<ListView>(list).childrenDelegate
                  as SliverChildBuilderDelegate)
              .childCount,
          41,
        );
        for (var visible = 40; visible < 1000; visible += 20) {
          final delegate =
              tester.widget<ListView>(list).childrenDelegate
                  as SliverChildBuilderDelegate;
          final more = delegate.builder(listContext, visible)! as TextButton;
          more.onPressed!();
          await tester.pump();
        }
        final all =
            tester.widget<ListView>(list).childrenDelegate
                as SliverChildBuilderDelegate;
        expect(all.childCount, 1000);
        expect(
          all.builder(listContext, 999)!.key,
          const ValueKey('bank-report:0'),
        ); // Unknown source time last.
        await tester.tap(find.byType(CloseButton));
        await tester.pumpAndSettle();
        expect(find.byTooltip('بررسی گزارش موجودی'), findsNothing);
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
