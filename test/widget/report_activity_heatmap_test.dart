import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/presentation/report_activity_heatmap.dart';
import 'package:planact/core/time/jalali_date.dart';

void main() {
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
