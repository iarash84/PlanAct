import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';

/// Counts durable financial records on their transaction civil date, not usage.
/// Original and reversal are distinct records. No money or currencies are added.
Map<DateTime, int> financialRecordCounts(
  Iterable<ReportMovement> movements,
  ReportFilter filter,
) {
  final counts = <DateTime, int>{};
  final seen = <StableId>{};
  for (final movement in movements) {
    if (!{
          AccountEntryType.income,
          AccountEntryType.expense,
          AccountEntryType.refund,
        }.contains(movement.cashType) ||
        !filter.dateMatches(movement.entry.occurredAt) ||
        !seen.add(movement.entry.id)) {
      continue;
    }
    final date = reportDate(movement.entry.occurredAt);
    counts.update(date, (count) => count + 1, ifAbsent: () => 1);
  }
  return Map.unmodifiable(counts);
}
