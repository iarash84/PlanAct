import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:planact/app/app_settings.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/features/calendar/domain/calendar_visibility.dart';
import 'package:planact/features/calendar/presentation/calendar_page.dart';
import 'package:planact/features/calendar/presentation/calendar_transaction_tile.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/account_identifiers.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/account_information_card.dart';
import 'package:planact/features/finance/presentation/finance_page.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/today/presentation/today_page.dart';

import '../fixtures/sms_provider.dart';
import 'reports_page_test.dart' show chooseReport;

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _tab(WidgetTester tester, String label) =>
    _tap(tester, find.widgetWithText(NavigationDestination, label));

Future<void> _drawer(WidgetTester tester, String destination) async {
  await _tap(tester, find.byKey(const ValueKey('shell-menu')));
  await _tap(tester, find.byKey(ValueKey('navigation-$destination')));
}

void main() {
  testWidgets(
    'real root pairing and grouped cancellation refresh retained consumers',
    (tester) async {
      PackageInfo.setMockInitialValues(
        appName: 'PlanAct',
        packageName: 'test.planact',
        version: '1',
        buildNumber: '1',
        buildSignature: '',
      );
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await tester.binding.setSurfaceSize(const Size(1100, 2200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final finance = DriftFinanceRepository(database);
      for (final (name, number) in [
        ('مبدأ', '1234567890'),
        ('مقصد', '9876543210'),
      ]) {
        await finance.saveAccount(
          FinancialAccount(
            id: StableId.generate(),
            name: name,
            currency: 'IRR',
            type: FinancialAccountType.bank,
            identifiers: AccountIdentifiers(accountNumber: number),
          ),
        );
      }
      final now = DateTime.now();
      final day =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final inbox = DriftInboxRepository(database);
      final commands = InboxUseCases(inbox);
      for (final (direction, number, time) in [
        ('برداشت', '1234567890', '00:00'),
        ('واریز', '9876543210', '00:02'),
      ]) {
        await commands.stageSms(
          rawText:
              '$direction مبلغ ۲۵۰۰ rial; account: $number; date: $day; time: $time',
          sourceKey: 'root:$direction',
          currency: 'IRR',
          importedAt: now,
        );
      }
      await AppSettings(database)
          .writeCalendarVisibility(const CalendarVisibility(transfers: true));
      final source = TestSmsProvider();
      addTearDown(source.events.close);
      await tester.pumpWidget(
        PlanActApp(
          repository: DriftCommitmentRepository(database),
          smsSource: source,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<TodayPage>(find.byType(TodayPage)).dashboard!.inbox,
        hasLength(2),
      );
      await _tab(tester, 'تقویم');
      expect(find.byType(CalendarTransactionTile), findsNothing);
      await _tab(tester, 'مالی');
      await _tap(tester, find.byKey(const ValueKey('finance-accounts-entry')));
      expect(
        tester
            .widgetList<AccountInformationCard>(
              find.byType(AccountInformationCard),
            )
            .map((c) => c.balance.minorUnits),
        everyElement(0),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tab(tester, 'تقویم');
      final pairingCalendar = tester.state(find.byType(CalendarPage));
      await _drawer(tester, 'inbox');
      await _tap(tester, find.text('بررسی انتقال'));
      expect(await finance.listEntries(), isEmpty);
      await _tap(tester, find.byKey(const ValueKey('from:null')));
      await _tap(tester, find.text('مبدأ').last);
      await _tap(tester, find.byKey(const ValueKey('to:null')));
      await _tap(tester, find.text('مقصد').last);
      await _tap(tester, find.text('تأیید و ثبت انتقال'));
      expect(await finance.listEntries(), hasLength(2));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        identical(tester.state(find.byType(CalendarPage)), pairingCalendar),
        isTrue,
      );
      expect(find.byType(CalendarTransactionTile), findsOneWidget);
      await _tab(tester, 'مالی');
      expect(find.byType(FinancePage), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('finance-accounts-entry')));
      final cards = tester.widgetList<AccountInformationCard>(
        find.byType(AccountInformationCard),
      );
      expect(
        {for (final c in cards) c.account.name: c.balance.minorUnits},
        {'مبدأ': -2500, 'مقصد': 2500},
      );
      expect(
        find.descendant(
          of: find.byType(AccountInformationCard),
          matching: find.textContaining('۲,۵۰۰'),
        ),
        findsNWidgets(2),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tab(tester, 'امروز');
      expect(
        tester.widget<TodayPage>(find.byType(TodayPage)).dashboard!.inbox,
        isEmpty,
      );
      expect(find.text('تعیین ارتباط'), findsNothing);
      await _drawer(tester, 'reports');
      await chooseReport(tester, PersonalReportKind.accounts);
      expect(find.textContaining('۲,۵۰۰'), findsWidgets);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tab(tester, 'تقویم');
      final calendarState = tester.state(find.byType(CalendarPage));
      expect(find.byType(CalendarTransactionTile), findsOneWidget);
      final entry = (await finance.listEntries()).singleWhere(
        (e) => e.type == AccountEntryType.transferOut,
      );
      await _tap(tester, find.byType(CalendarTransactionTile));
      await _tap(tester, find.byKey(ValueKey('entry-menu:${entry.id.value}')));
      await _tap(tester, find.text(PersianCopy.financePageConfirmedTitle).last);
      await _tap(
        tester,
        find.widgetWithText(
          FilledButton,
          PersianCopy.financePageConfirmedActions,
        ),
      );
      expect(await finance.listEntries(), hasLength(4));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        identical(tester.state(find.byType(CalendarPage)), calendarState),
        isTrue,
      );
      // Cancellation preserves the source transfer as explicitly reversed history.
      expect(find.byType(CalendarTransactionTile), findsWidgets);
      expect(
        tester
            .widgetList<CalendarTransactionTile>(
              find.byType(CalendarTransactionTile),
            )
            .every((tile) => tile.item.reversed),
        isTrue,
      );
      expect(find.textContaining('برگشت‌خورده؛ فقط تاریخچه'), findsWidgets);
      await _tab(tester, 'مالی');
      await _tap(tester, find.byKey(const ValueKey('finance-accounts-entry')));
      expect(
        tester
            .widgetList<AccountInformationCard>(
              find.byType(AccountInformationCard),
            )
            .map((c) => c.balance.minorUnits),
        everyElement(0),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tab(tester, 'امروز');
      expect(
        tester.widget<TodayPage>(find.byType(TodayPage)).dashboard!.inbox,
        isEmpty,
      );
      expect(find.text('تعیین ارتباط'), findsNothing);
      await _drawer(tester, 'reports');
      await chooseReport(tester, PersonalReportKind.accounts);
      for (final name in ['مبدأ', 'مقصد']) {
        final closing = find.descendant(
          of: find.byKey(PageStorageKey('report-section:$name')),
          matching: find.textContaining('پایان دوره: ۰'),
        );
        await tester.scrollUntilVisible(
          closing,
          350,
          scrollable: find.descendant(
            of: find.byKey(const PageStorageKey('reports-list')),
            matching: find.byType(Scrollable),
          ),
          maxScrolls: 50,
        );
        expect(closing, findsOneWidget);
      }
      expect(await finance.listEntries(), hasLength(4));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
