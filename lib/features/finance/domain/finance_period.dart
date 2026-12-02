import 'package:planact/core/time/jalali_date.dart';

/// A read-only local civil period, with an exclusive next-period boundary.
class FinancePeriod {
  FinancePeriod({required this.year, this.month}) {
    if (month != null && (month! < 1 || month! > 12)) {
      throw ArgumentError.value(month, 'month');
    }
    final first = JalaliDate(year, month ?? 1, 1);
    start = first.toDateTime();
    endExclusive = first.addMonths(month == null ? 12 : 1).toDateTime();
  }

  final int year;
  final int? month;
  late final DateTime start;
  late final DateTime endExclusive;

  bool contains(DateTime occurredAt) {
    final local = occurredAt.toLocal();
    return !local.isBefore(start) && local.isBefore(endExclusive);
  }
}

/// Keep choices independent of other filters and retain an open empty period.
List<int> financePeriodYears(
  Iterable<DateTime> transactionTimes, {
  int? selectedYear,
}) {
  final years = {
    ?selectedYear,
    for (final time in transactionTimes)
      JalaliDate.fromDateTime(time.toLocal()).year,
  };
  return years.toList()..sort((a, b) => b.compareTo(a));
}
