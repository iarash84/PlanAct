import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_status_colors.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/features/reports/presentation/financial_report_chart.dart';
import 'package:planact/features/reports/presentation/report_chart_axes.dart';
import 'package:planact/features/reports/presentation/report_grouped_horizontal_chart.dart';

void main() {
  for (final width in [320.0, 800.0]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('monthly groups at $width, dark=$dark, scale=$scale', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 1800);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final theme = dark ? PlanActTheme.dark() : PlanActTheme.light();
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Scaffold(
                    body: SingleChildScrollView(
                      child: FinancialReportChart(
                        title: 'ماهانه',
                        style: FinancialChartStyle.grouped,
                        horizontalGrouped: true,
                        labels: const [
                          'اسفند ۱۴۰۴',
                          'فروردین ۱۴۰۵',
                          'اردیبهشت ۱۴۰۵',
                          'خرداد ۱۴۰۵',
                          'تیر ۱۴۰۵',
                          'مرداد ۱۴۰۵',
                          'شهریور ۱۴۰۵',
                          'مهر ۱۴۰۵',
                          'آبان ۱۴۰۵',
                          'آذر ۱۴۰۵',
                          'دی ۱۴۰۵',
                          'بهمن ۱۴۰۵',
                        ],
                        series: const [
                          FinancialChartSeries('درآمد', [
                            100,
                            0,
                            -50,
                            1,
                            2,
                            3,
                            4,
                            5,
                            6,
                            7,
                            8,
                            9,
                          ]),
                          FinancialChartSeries('هزینه', [
                            0,
                            100,
                            20,
                            9,
                            8,
                            7,
                            6,
                            5,
                            4,
                            3,
                            2,
                            1,
                          ]),
                        ],
                        format: (value) => '$value ریال',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          expect(find.byType(ReportGroupedHorizontalChart), findsOneWidget);
          expect(find.byType(ReportChartAxes), findsNothing);
          expect(find.byType(SingleChildScrollView), findsOneWidget);
          expect(find.text('0 ریال'), findsNWidgets(2));
          expect(find.text('-50 ریال'), findsOneWidget);
          expect(
            tester
                .getTopLeft(find.byKey(const ValueKey('monthly-cash-legend')))
                .dy,
            lessThan(
              tester
                  .getTopLeft(
                    find.byKey(const ValueKey('monthly-cash-group:0')),
                  )
                  .dy,
            ),
          );
          final income = tester.widget<PositionedDirectional>(
            find.byKey(const ValueKey('monthly-cash-bar:0:0')),
          );
          final zero = tester.widget<PositionedDirectional>(
            find.byKey(const ValueKey('monthly-cash-bar:0:1')),
          );
          final negative = tester.widget<PositionedDirectional>(
            find.byKey(const ValueKey('monthly-cash-bar:2:0')),
          );
          expect(zero.width, 0);
          expect(negative.width, income.width! / 2);
          final roles = theme.extension<PlanActStatusColors>()!;
          expect(
            ((income.child as ClipRRect).child as ColoredBox).color,
            roles.success,
          );
          expect(
            ((zero.child as ClipRRect).child as ColoredBox).color,
            roles.attention,
          );
          expect(
            find.byKey(const ValueKey('monthly-cash-plot')),
            findsOneWidget,
          );
          expect(find.text('درآمد'), findsOneWidget);
          expect(find.text('هزینه'), findsOneWidget);
          final firstGrid = tester.getRect(
            find.byKey(const ValueKey('monthly-cash-grid:0')),
          );
          final lastGroup = tester.getRect(
            find.byKey(const ValueKey('monthly-cash-group:11')),
          );
          expect(firstGrid.bottom, lastGroup.bottom);
          final amount = tester.widget<PositionedDirectional>(
            find.byKey(const ValueKey('monthly-cash-amount:0:0')),
          );
          expect(amount.start, greaterThan(income.start! + income.width!));
          expect(
            tester.getRect(find.text('اسفند ۱۴۰۴')).right,
            tester.getRect(find.text('فروردین ۱۴۰۵')).right,
          );
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('monthly-cash-group:11')),
            400,
          );
          expect(find.text('بهمن ۱۴۰۵'), findsOneWidget);
          expect(find.byType(Scrollable), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets(
    'signed long amounts stay inside narrow shared plot at large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: PlanActTheme.dark(),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: ReportGroupedHorizontalChart(
                    title: 'ماهانه',
                    labels: const ['فروردین ۱۴۰۵', 'اردیبهشت ۱۴۰۵'],
                    seriesLabels: const ['درآمد', 'هزینه'],
                    values: const [
                      [-9007199254740991, 0],
                      [9007199254740991, 1],
                    ],
                    format: (value) => '$value تومان',
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final plot = tester.getRect(
        find.byKey(const ValueKey('monthly-cash-plot')),
      );
      for (var i = 0; i < 2; i++) {
        for (var s = 0; s < 2; s++) {
          final amount = tester.getRect(
            find.byKey(ValueKey('monthly-cash-amount:$i:$s')),
          );
          expect(amount.left, greaterThanOrEqualTo(plot.left - .01));
          expect(amount.right, lessThanOrEqualTo(plot.right + .01));
        }
      }
      expect(find.text('-9007199254740991 تومان'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('monthly empty state and exact large values survive rebuild', (
    tester,
  ) async {
    Future<void> pump(List<String> labels, List<int> values) =>
        tester.pumpWidget(
          MaterialApp(
            theme: PlanActTheme.light(),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: ReportGroupedHorizontalChart(
                  title: 'ماهانه',
                  labels: labels,
                  seriesLabels: const ['درآمد', 'هزینه'],
                  values: [values, values],
                  format: (value) => '$value تومان',
                ),
              ),
            ),
          ),
        );
    await pump([], []);
    expect(
      find.textContaining('تراکنش درآمد یا هزینه‌ای وجود ندارد'),
      findsOneWidget,
    );
    await pump(['مهر ۱۴۰۵'], [9007199254740991]);
    expect(find.text('9007199254740991 تومان'), findsNWidgets(2));
    expect(
      find.textContaining('تراکنش درآمد یا هزینه‌ای وجود ندارد'),
      findsNothing,
    );
    expect(find.byType(Scrollable), findsNothing);
    await pump(['مهر ۱۴۰۵'], [0]);
    expect(find.text('0 تومان'), findsNWidgets(2));
    expect(
      tester
          .widget<PositionedDirectional>(
            find.byKey(const ValueKey('monthly-cash-bar:0:0')),
          )
          .width,
      0,
    );
    expect(tester.takeException(), isNull);
  });
}
