import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/presentation/report_activity_heatmap.dart';
import 'package:planact/core/time/jalali_date.dart';

void main() {
  for (final year in [1403, 1404]) {
    for (final dark in [false, true]) {
      testWidgets(
        'compact full year $year dark=$dark without horizontal scroll',
        (tester) async {
          tester.view.physicalSize = const Size(320, 1100);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final semantics = tester.ensureSemantics();
          final start = JalaliDate(year, 12, 2).toDateTime();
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
                          JalaliDate(year, 12, 4).toDateTime(): 1,
                        },
                        filter: ReportFilter(
                          from: JalaliDate(year, 12, 1).toDateTime(),
                          to: JalaliDate(year + 1, 1, 31).toDateTime(),
                        ),
                        now: JalaliDate(year, 12, 3).toDateTime(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          final days = find.byWidgetPredicate(
            (w) =>
                w is Semantics && w.key.toString().contains('report-activity:'),
          );
          expect(days, findsNWidgets(year == 1403 ? 366 : 365));
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is SingleChildScrollView &&
                  w.scrollDirection == Axis.horizontal,
            ),
            findsNothing,
          );
          final first = find.byKey(ValueKey('report-activity:$year-1-1'));
          final second = find.byKey(ValueKey('report-activity:$year-1-2'));
          final size = tester.getSize(first);
          expect(size.width, lessThanOrEqualTo(11));
          expect(size.height, size.width);
          expect(
            tester.getTopLeft(second).dy - tester.getTopLeft(first).dy,
            closeTo(year == 1403 ? size.height : -6 * size.height, .001),
          );
          expect(
            tester.getTopLeft(second).dx - tester.getTopLeft(first).dx,
            closeTo(year == 1403 ? 0 : -size.width, .001),
          );
          expect(
            find.descendant(of: first, matching: find.byType(Text)),
            findsNothing,
          );
          expect(
            find.descendant(of: first, matching: find.byType(InkWell)),
            findsNothing,
          );
          expect(find.bySemanticsLabel(RegExp('.*بیرون بازه.*')), findsWidgets);
          expect(
            find.bySemanticsLabel(RegExp('.*روز آینده.*۱ رکورد مالی.*')),
            findsWidgets,
          );
          expect(find.bySemanticsLabel(RegExp('.*بدون رکورد.*')), findsWidgets);
          final previous = find.byWidgetPredicate(
            (w) => w is IconButton && w.tooltip == 'سال پیشین',
          );
          expect(tester.widget<IconButton>(previous).onPressed, isNull);
          await tester.ensureVisible(find.byTooltip('سال بعدی'));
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
          final details = find.byKey(
            PageStorageKey('report-activity-details:$year'),
          );
          await tester.ensureVisible(details);
          await tester.tap(
            find.descendant(
              of: details,
              matching: find.text('جزئیات روزانهٔ رکوردهای مالی'),
            ),
          );
          await tester.pumpAndSettle();
          final month = find.descendant(
            of: details,
            matching: find.text('اسفند'),
          );
          await tester.ensureVisible(month);
          await tester.tap(month);
          await tester.pumpAndSettle();
          expect(find.textContaining('۳ رکورد مالی'), findsOneWidget);
          final row = find.ancestor(
            of: find.textContaining('۳ رکورد مالی'),
            matching: find.byType(ListTile),
          );
          expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
          expect(tester.takeException(), isNull);
          semantics.dispose();
        },
      );
    }
  }
}
