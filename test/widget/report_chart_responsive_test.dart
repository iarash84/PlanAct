import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/features/reports/presentation/report_bar_chart.dart';
import 'package:planact/features/reports/presentation/report_chart_axes.dart';
import 'package:planact/features/reports/presentation/financial_report_chart.dart';

void main() {
  for (final dark in [false, true]) {
    for (final financial in [false, true]) {
      testWidgets(
        'dense columns fall back at 320dp and 2x, dark=$dark financial=$financial',
        (tester) async {
          tester.view.physicalSize = const Size(320, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final labels = List.generate(12, (i) => 'دستهٔ بلند شمارهٔ $i');
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: MediaQuery(
                  data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                  child: Scaffold(
                    body: SingleChildScrollView(
                      child: financial
                          ? FinancialReportChart(
                              title: 'ماه‌ها',
                              labels: labels,
                              series: const [
                                FinancialChartSeries('ورودی', [
                                  10,
                                  10,
                                  10,
                                  10,
                                  10,
                                  10,
                                  10,
                                  10,
                                  10,
                                  10,
                                  10,
                                  10,
                                ]),
                                FinancialChartSeries('خروجی', [
                                  -5,
                                  -5,
                                  -5,
                                  -5,
                                  -5,
                                  -5,
                                  -5,
                                  -5,
                                  -5,
                                  -5,
                                  5,
                                  -5,
                                ]),
                              ],
                              format: (v) => '$v ریال',
                              style: FinancialChartStyle.grouped,
                            )
                          : ReportBarChart(
                              title: 'بازه‌ها',
                              vertical: true,
                              data: [
                                for (final label in labels)
                                  ReportBarDatum(label, -5, '۱۰۱ / ۷ ریال'),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ),
          );
          expect(find.byType(ReportChartAxes), findsNothing);
          expect(
            tester
                .widgetList<SingleChildScrollView>(
                  find.byType(SingleChildScrollView),
                )
                .every((s) => s.scrollDirection == Axis.vertical),
            isTrue,
          );
          for (final label in labels) {
            expect(find.text(label), findsWidgets);
          }
          expect(
            find.text(financial ? '-5 ریال' : '۱۰۱ / ۷ ریال'),
            findsWidgets,
          );
          if (financial) {
            final bars = tester.widgetList<ReportBarChart>(
              find.byType(ReportBarChart),
            );
            expect(bars.length, 12);
            expect(bars.every((bar) => bar.signedAxis), isTrue);
            expect(bars.every((bar) => bar.maximumMagnitude == 10), isTrue);
            expect(
              bars.any((bar) => bar.data.every((datum) => datum.value > 0)),
              isTrue,
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets('short wrapped categories fit the actual constrained width', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: PlanActTheme.light(),
        home: const Scaffold(
          body: Center(
            child: SizedBox(
              width: 600,
              child: ReportBarChart(
                title: 'دوره',
                vertical: true,
                data: [
                  ReportBarDatum('روزهای ۱ تا ۷', 10, '۱۰ ریال'),
                  ReportBarDatum('روزهای ۸ تا ۱۴', -5, '−۵ ریال'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(ReportChartAxes), findsOneWidget);
    expect(find.byKey(const ValueKey('report-vertical-bars')), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
