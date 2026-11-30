import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/presentation/report_activity_heatmap.dart';
import 'package:planact/core/time/jalali_date.dart';

void main() {
  for (final year in [1403, 1404]) {
    testWidgets('complete annual grid and bounded navigation $year', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReportActivityHeatmap(
                counts: const {},
                filter: ReportFilter(
                  from: JalaliDate(year, 12, 1).toDateTime(),
                  to: JalaliDate(year + 1, 1, 31).toDateTime(),
                ),
                now: JalaliDate(year, 12, 2).toDateTime(),
              ),
            ),
          ),
        ),
      );
      final days = find.byWidgetPredicate(
        (w) => w is InkWell && w.key.toString().contains('report-activity:'),
      );
      expect(days, findsNWidgets(year == 1403 ? 366 : 365));
      expect(find.text('فروردین'), findsOneWidget);
      expect(find.text('اسفند'), findsOneWidget);
      expect(find.text('رکورد کمتر'), findsOneWidget);
      final first = find.byKey(ValueKey('report-activity:$year-1-1'));
      final second = find.byKey(ValueKey('report-activity:$year-1-2'));
      // The second date wraps to Saturday in the next column in 1404.
      expect(
        tester.getTopLeft(second).dy - tester.getTopLeft(first).dy,
        year == 1403 ? 48 : -288,
      );
      expect(
        tester.getTopLeft(second).dx - tester.getTopLeft(first).dx,
        year == 1403 ? 0 : 48,
      );
      final previous = find.byWidgetPredicate(
        (w) => w is IconButton && w.tooltip == 'سال پیشین',
      );
      expect(tester.widget<IconButton>(previous).onPressed, isNull);
      await tester.tap(find.byTooltip('سال بعدی'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('report-activity-year:${year + 1}')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (w) => w is IconButton && w.tooltip == 'سال بعدی',
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byTooltip('سال پیشین'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('report-activity-year:$year')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
  for (final dark in [false, true]) {
    testWidgets(
      'Jalali heatmap truthful dates, selection and 48dp targets dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final semantics = tester.ensureSemantics();
        final start = const JalaliDate(1405, 1, 2).toDateTime();
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: ReportActivityHeatmap(
                      counts: {
                        start: 3,
                        const JalaliDate(1405, 1, 4).toDateTime(): 1,
                      },
                      filter: ReportFilter(
                        from: start,
                        to: const JalaliDate(1405, 1, 10).toDateTime(),
                      ),
                      now: const JalaliDate(1405, 1, 3).toDateTime(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final day = find.byKey(const ValueKey('report-activity:1405-1-2'));
        await tester.ensureVisible(day);
        await tester.tap(day);
        await tester.pumpAndSettle();
        expect(find.textContaining('۳ رکورد مالی'), findsOneWidget);
        expect(tester.getSize(day).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(day).height, greaterThanOrEqualTo(48));
        expect(find.bySemanticsLabel(RegExp('.*بیرون بازه.*')), findsWidgets);
        expect(
          find.bySemanticsLabel(RegExp('.*روز آینده.*۱ رکورد مالی.*')),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel(RegExp('.*بدون رکورد.*')), findsWidgets);
        expect(tester.takeException(), isNull);
        semantics.dispose();
      },
    );
  }
}
