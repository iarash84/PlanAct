import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/application/reports_reader.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/presentation/report_bar_chart.dart';
import 'package:planact/features/reports/presentation/reports_page.dart';
import 'package:planact/features/reports/presentation/temporal_financial_page.dart';

class _Reader implements ReportsReader, TemporalReportsReader {
  final pending = <Completer<ReportSnapshot>>[];
  final filters = <ReportFilter>[];
  ReportSnapshot snapshot = const ReportSnapshot();
  bool controlled = false;
  @override
  Future<ReportSnapshot> read(
    ReportFilter filter, {
    required DateTime now,
    bool includePreviews = false,
  }) async => snapshot;
  @override
  Future<ReportSnapshot> readTemporal(
    ReportFilter filter, {
    required DateTime now,
  }) {
    filters.add(filter);
    if (!controlled) return Future.value(snapshot);
    final completer = Completer<ReportSnapshot>();
    pending.add(completer);
    return completer.future;
  }
}

final _now = JalaliDate(1405, 9, 10).toDateTime();
final _account = FinancialAccount(
  id: StableId.generate(),
  name: 'حساب خانواده',
  currency: 'IRR',
  type: FinancialAccountType.cash,
);
ReportSnapshot _data(int amount) => ReportSnapshot(
  accounts: [_account],
  entries: [
    AccountEntry(
      id: StableId.generate(),
      accountId: _account.id,
      type: AccountEntryType.expense,
      amount: Money(minorUnits: amount, currency: 'IRR'),
      occurredAt: JalaliDate(1405, 9, 2).toDateTime(),
    ),
  ],
);

Widget _app(Widget page, {bool dark = false, double scale = 1}) => MaterialApp(
  theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
  builder: (context, child) => Directionality(
    textDirection: TextDirection.rtl,
    child: MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
  ),
  home: page,
);

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'temporal entry and report selector have separate groups $dark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          _app(
            ReportsPage(reader: _Reader(), now: _now),
            dark: dark,
            scale: 2,
          ),
        );
        await tester.pumpAndSettle();
        final entry = find.byKey(const ValueKey('open-temporal-report'));
        await tester.scrollUntilVisible(
          entry,
          220,
          scrollable: find
              .descendant(
                of: find.byType(ReportsPage),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.ensureVisible(entry);
        await tester.pumpAndSettle();
        final selector = find.byType(
          DropdownButtonFormField<PersonalReportKind>,
        );
        final entryCard = find
            .ancestor(of: entry, matching: find.byType(Card))
            .first;
        final selectorCard = find
            .ancestor(of: selector, matching: find.byType(Card))
            .first;
        expect(
          tester.getRect(selectorCard).top - tester.getRect(entryCard).bottom,
          closeTo(24, .01),
        );
        expect(tester.takeException(), isNull);
        await tester.tap(entry);
        await tester.pumpAndSettle();
        expect(find.byType(TemporalFinancialPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'multi-account filter drafts apply through the shared report filter',
    (tester) async {
      final second = FinancialAccount(
        id: StableId.generate(),
        name: 'حساب دوم',
        currency: 'USD',
        type: FinancialAccountType.cash,
      );
      final reader = _Reader()
        ..snapshot = ReportSnapshot(accounts: [_account, second]);
      await tester.pumpWidget(
        _app(TemporalFinancialPage(reader: reader, now: _now)),
      );
      await tester.pumpAndSettle();
      final tile = find.byKey(const PageStorageKey('temporal-filters'));
      await tester.tap(
        find.descendant(of: tile, matching: find.byType(ListTile)).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, _account.name));
      await tester.tap(find.widgetWithText(FilterChip, second.name));
      expect(reader.filters, hasLength(1));
      final apply = find.byKey(const ValueKey('temporal-apply'));
      final scroll = find
          .descendant(
            of: find.byType(TemporalFinancialPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(apply, 220, scrollable: scroll);
      await tester.ensureVisible(apply);
      await tester.pumpAndSettle();
      await tester.tap(apply);
      await tester.pumpAndSettle();
      expect(reader.filters.last.accountIds, {_account.id, second.id});
      expect(reader.filters.last.tagMode, ReportTagMode.any);
      expect(reader.filters.last.tagSource, ReportTagSource.direct);
      expect(tester.takeException(), isNull);
    },
  );
  for (final dark in [false, true]) {
    testWidgets(
      'actual Reports entry opens temporal report, five dimensions and exact chart ($dark)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final reader = _Reader()..snapshot = _data(101);
        await tester.pumpWidget(
          _app(
            ReportsPage(reader: reader, now: _now),
            dark: dark,
            scale: 1.4,
          ),
        );
        await tester.pumpAndSettle();
        final entry = find.byKey(const ValueKey('open-temporal-report'));
        await tester.scrollUntilVisible(
          entry,
          220,
          scrollable: find
              .descendant(
                of: find.byType(ReportsPage),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.ensureVisible(entry);
        await tester.pumpAndSettle();
        await tester.tap(entry);
        await tester.pumpAndSettle();
        expect(find.byType(TemporalFinancialPage), findsOneWidget);
        expect(reader.filters, hasLength(1));
        expect(
          find.text('پایان بازه برای محاسبه به دیروز محدود شده است.'),
          findsOneWidget,
        );
        final scroll = find
            .descendant(
              of: find.byType(TemporalFinancialPage),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('فصل'),
          160,
          scrollable: scroll,
        );
        expect(find.byType(ChoiceChip), findsNWidgets(5));
        await tester.ensureVisible(find.text('فصل'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('فصل'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byType(ReportBarChart).first,
          200,
          scrollable: scroll,
        );
        final chart = tester.widget<ReportBarChart>(
          find.byType(ReportBarChart).first,
        );
        expect(chart.data, hasLength(4));
        expect(
          chart.data.any((d) => d.formattedValue.contains('۱۰۱ / ۹')),
          isTrue,
        );
        expect(
          reader.filters,
          hasLength(1),
          reason: 'Changing dimension is a read-only projection, not another query.',
        );
        expect(tester.takeException(), isNull);
        final position = find.widgetWithText(ChoiceChip, 'بازهٔ ماه');
        await tester.ensureVisible(position);
        await tester.pumpAndSettle();
        await tester.tap(position);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byType(ReportBarChart).first,
          160,
          scrollable: scroll,
        );
        final monthChart = tester.widget<ReportBarChart>(
          find.byType(ReportBarChart).first,
        );
        expect(monthChart.data.map((d) => d.label), [
          'روزهای ۱ تا ۷',
          'روزهای ۸ تا ۱۴',
          'روزهای ۱۵ تا ۲۱',
          'روزهای ۲۲ تا پایان ماه',
        ]);
        expect(monthChart.data.first.formattedValue, contains('۱۰۱ / ۷'));
        expect(reader.filters, hasLength(1));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'refresh ignores stale success and failure; retry retains route',
    (tester) async {
      final reader = _Reader()..controlled = true;
      await tester.pumpWidget(
        _app(TemporalFinancialPage(reader: reader, now: _now)),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('temporal-refresh')));
      await tester.pump();
      reader.pending[1].complete(_data(202));
      await tester.pumpAndSettle();
      reader.pending[0].completeError(StateError('stale'));
      await tester.pumpAndSettle();
      expect(find.text('مجموع: \u2066۲۰۲\u2069 ریال'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('temporal-refresh')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('temporal-refresh')));
      await tester.pump();
      reader.pending[3].complete(_data(303));
      await tester.pumpAndSettle();
      reader.pending[2].complete(_data(999));
      await tester.pumpAndSettle();
      expect(find.text('مجموع: \u2066۳۰۳\u2069 ریال'), findsOneWidget);
      expect(find.textContaining('۹۹۹'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('temporal-refresh')));
      await tester.pump();
      reader.pending[4].completeError(StateError('retry'));
      await tester.pumpAndSettle();
      final retry = find.text('تلاش دوباره');
      expect(retry, findsOneWidget);
      await tester.tap(retry);
      await tester.pump();
      reader.pending[5].complete(_data(404));
      await tester.pumpAndSettle();
      expect(find.text('مجموع: \u2066۴۰۴\u2069 ریال'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'first day explicitly has zero completed days, no fabricated average',
    (tester) async {
      final reader = _Reader()..snapshot = _data(100);
      await tester.pumpWidget(
        _app(
          TemporalFinancialPage(
            reader: reader,
            now: JalaliDate(1405, 9, 1).toDateTime(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'این بازه هنوز روز پایان‌یافته‌ای ندارد؛ میانگین و رتبه قابل محاسبه نیست.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('میانگین روزانه: قابل محاسبه نیست'),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
