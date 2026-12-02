import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/commitments/domain/commitment_cycle.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/presentation/report_outcome_chart.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('filtered outcomes use row counts, not cycle units ($dark)', (
      tester,
    ) async {
      final owner = Commitment.create(title: 'کلاس');
      final cycle = CommitmentCycle.create(
        commitmentId: owner.id,
        cycleType: CommitmentCycleType.fixedCount,
        startDate: DateTime(2026, 1, 1),
        completionRule: CompletionRule.byUnits,
        targetUnits: 100,
      );
      final rows = [
        for (final status in [
          OccurrenceStatus.completed,
          OccurrenceStatus.completed,
          OccurrenceStatus.cancelled,
        ])
          ReportOccurrence(
            owner,
            cycle,
            Occurrence(
              id: StableId.generate(),
              cycleId: cycle.id,
              scheduleDefinitionId: StableId.generate(),
              occurrenceKey: StableId.generate().value,
              originalScheduledAt: DateTime(2026, 1, 1),
              currentScheduledAt: DateTime(2026, 1, 1),
              status: status,
            ),
            null,
          ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 320,
                    child: ReportOutcomeChart(rows: rows),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('۶۶'), findsOneWidget);
      expect(find.textContaining('۳۳'), findsOneWidget);
      final segments = tester.widgetList<Expanded>(
        find.descendant(
          of: find.byType(ReportOutcomeChart),
          matching: find.byType(Expanded),
        ),
      );
      expect(segments.map((s) => s.flex), [2, 1]);
      expect(tester.takeException(), isNull);
    });
  }
}
