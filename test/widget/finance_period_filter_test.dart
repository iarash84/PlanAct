import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/finance_page.dart';

class _Repository extends InMemoryFinanceRepository {}

Future<_Repository> _seed() async {
  final repository = _Repository();
  final bank = FinancialAccount(
    id: StableId.generate(),
    name: 'ملت',
    currency: 'IRR',
    type: FinancialAccountType.bank,
  );
  final cash = FinancialAccount(
    id: StableId.generate(),
    name: 'نقدی',
    currency: 'IRR',
    type: FinancialAccountType.cash,
  );
  await repository.saveAccount(bank);
  await repository.saveAccount(cash);

  Future<void> addEntry({
    required FinancialAccount account,
    required AccountEntryType type,
    required int amount,
    required DateTime occurredAt,
  }) => repository.saveEntry(
    AccountEntry(
      id: StableId.generate(),
      accountId: account.id,
      type: type,
      amount: Money(minorUnits: amount, currency: 'IRR'),
      occurredAt: occurredAt,
    ),
  );

  for (var day = 1; day <= 21; day++) {
    await addEntry(
      account: bank,
      type: AccountEntryType.expense,
      amount: 100,
      occurredAt: JalaliDate(1405, 8, day).toDateTime(),
    );
    await addEntry(
      account: bank,
      type: AccountEntryType.expense,
      amount: 300,
      occurredAt: JalaliDate(1405, 9, day).toDateTime(),
    );
  }
  await addEntry(
    account: cash,
    type: AccountEntryType.expense,
    amount: 500,
    occurredAt: const JalaliDate(1405, 8, 10).toDateTime(),
  );
  await addEntry(
    account: bank,
    type: AccountEntryType.income,
    amount: 1000,
    occurredAt: const JalaliDate(1405, 8, 11).toDateTime(),
  );
  await addEntry(
    account: bank,
    type: AccountEntryType.expense,
    amount: 900,
    occurredAt: const JalaliDate(1404, 12, 29).toDateTime(),
  );
  return repository;
}

Future<void> _select(WidgetTester tester, Finder control, String option) async {
  await tester.ensureVisible(control);
  await tester.tap(control);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

Future<void> _scrollToTop(WidgetTester tester) async {
  tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
  await tester.pumpAndSettle();
}

Future<void> _scrollToTransactions(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('آخرین تراکنش‌ها'),
    400,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Finder get _menus => find.byWidgetPredicate(
  (widget) =>
      widget is PopupMenuButton<String> &&
      widget.key.toString().contains('entry-menu:'),
);

void main() {
  testWidgets(
    'Jalali period filters combine with account and type before totals and paging',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = await _seed();
      await tester.pumpWidget(
        MaterialApp(
          theme: PlanActTheme.light(),
          builder: (_, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: FinancePage(repository: repository),
        ),
      );
      await tester.pumpAndSettle();

      final yearFilter = find.byKey(const ValueKey('finance-period-year:all'));
      final monthFilter = find.byKey(
        const ValueKey('finance-period-month:all'),
      );
      expect(
        tester.widget<DropdownButtonFormField<int?>>(monthFilter).onChanged,
        isNull,
      );
      await _select(
        tester,
        find.byType(DropdownButtonFormField<StableId>),
        'ملت',
      );
      await _select(tester, yearFilter, '۱۴۰۵');

      final enabledMonthFilter = find.byKey(
        const ValueKey('finance-period-month:all'),
      );
      expect(
        tester
            .widget<DropdownButtonFormField<int?>>(enabledMonthFilter)
            .onChanged,
        isNotNull,
      );
      await _select(
        tester,
        find.byType(DropdownButton<AccountEntryType?>),
        'خروجی',
      );

      await _scrollToTop(tester);
      expect(find.text('خروجی: ۸,۴۰۰ ریال'), findsOneWidget);
      await _scrollToTransactions(tester);
      expect(find.textContaining('صفحهٔ ۱ از ۳'), findsNWidgets(2));
      expect(_menus, findsNWidgets(20));

      await _scrollToTop(tester);
      await _select(tester, enabledMonthFilter, 'آبان');
      await _scrollToTop(tester);
      expect(find.text('خروجی: ۲,۱۰۰ ریال'), findsOneWidget);
      await _scrollToTransactions(tester);
      expect(find.textContaining('صفحهٔ ۱ از ۲'), findsNWidgets(2));

      await tester.ensureVisible(find.text('صفحهٔ بعد').first);
      await tester.tap(find.text('صفحهٔ بعد').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('صفحهٔ ۲ از ۲'), findsNWidgets(2));
      expect(_menus, findsOneWidget);

      await _scrollToTop(tester);
      await _select(
        tester,
        find.byKey(const ValueKey('finance-period-month:8')),
        'آذر',
      );
      await _scrollToTop(tester);
      expect(find.text('خروجی: ۶,۳۰۰ ریال'), findsOneWidget);
      await _scrollToTransactions(tester);
      expect(find.textContaining('صفحهٔ ۱ از ۲'), findsNWidgets(2));
      expect(_menus, findsNWidgets(20));

      await _scrollToTop(tester);
      await _select(
        tester,
        find.byKey(const ValueKey('finance-period-year:1405')),
        '۱۴۰۴',
      );
      await _scrollToTransactions(tester);
      expect(find.text('در این بازه تراکنشی پیدا نشد.'), findsOneWidget);

      await _scrollToTop(tester);
      final clearFilters = find.byKey(const ValueKey('finance-clear-filters'));
      await tester.scrollUntilVisible(
        clearFilters,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(clearFilters);
      await tester.pumpAndSettle();
      await _scrollToTop(tester);
      expect(find.text('خروجی: ۹,۸۰۰ ریال'), findsOneWidget);
      expect(find.text('ورودی: ۱,۰۰۰ ریال'), findsOneWidget);
      expect(find.textContaining('صفحهٔ ۱ از ۳'), findsNWidgets(2));
      expect(find.byKey(const ValueKey('finance-clear-filters')), findsNothing);
      expect(
        tester
            .widget<DropdownButtonFormField<int?>>(
              find.byKey(const ValueKey('finance-period-year:all')),
            )
            .initialValue,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
