import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/app/theme/planact_status_colors.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/scheduling/presentation/occurrence_status_label.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';

/// Distribution of filtered recorded rows, not explicit cycle-count progress.
/// The cycle progress component deliberately has a different denominator.
class ReportOutcomeChart extends StatelessWidget {
  const ReportOutcomeChart({super.key, required this.rows});
  final List<ReportOccurrence> rows;

  @override
  Widget build(BuildContext context) {
    final l = planActL10n(context);
    final colors = PlanActStatusColors.of(context);
    final counts = <OccurrenceStatus, int>{};
    for (final row in rows) {
      counts.update(row.occurrence.status, (n) => n + 1, ifAbsent: () => 1);
    }
    Color color(OccurrenceStatus status) => switch (status) {
      OccurrenceStatus.completed => colors.success,
      OccurrenceStatus.cancelled => colors.inactive,
      OccurrenceStatus.skipped ||
      OccurrenceStatus.pendingDecision => colors.attention,
      _ => colors.info,
    };
    return Column(
      key: const ValueKey('report-outcome-distribution'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.reportsPageContentTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(l.reportsOutcomeBasis),
        const SizedBox(height: PlanActSpacing.md),
        if (rows.isNotEmpty)
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: PlanActRadius.chip,
              child: SizedBox(
                height: PlanActSpacing.lg,
                child: Row(
                  children: [
                    for (final status in OccurrenceStatus.values)
                      if (counts.containsKey(status))
                        Expanded(
                          flex: counts[status]!,
                          child: ColoredBox(
                            color: color(status),
                            child: const SizedBox.expand(),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
        for (final status in OccurrenceStatus.values)
          if (counts.containsKey(status))
            Padding(
              padding: const EdgeInsets.only(top: PlanActSpacing.sm),
              child: Text(
                l.progressLegend(
                  occurrenceStatusLabel(status),
                  PersianNumbers.format(counts[status]!),
                  PersianNumbers.format(counts[status]! * 100 ~/ rows.length),
                ),
              ),
            ),
      ],
    );
  }
}
