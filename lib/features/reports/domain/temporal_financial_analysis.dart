import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';

enum TemporalDimension { weekday, weekOfMonth, dayOfMonth, month, season }

enum TemporalCashMetric { income, expense, net }

/// Exact rational value. Presentation alone may approximate chart geometry.
class TemporalRatio implements Comparable<TemporalRatio> {
  TemporalRatio(this.numerator, this.denominator) {
    if (denominator <= BigInt.zero) throw ArgumentError('Nonpositive divisor');
  }
  final BigInt numerator, denominator;
  @override
  int compareTo(TemporalRatio other) =>
      (numerator * other.denominator).compareTo(other.numerator * denominator);
}

class TemporalRange {
  TemporalRange(ReportFilter filter, {required DateTime now})
    : requestedFrom = filter.from,
      requestedTo = filter.to {
    final first = JalaliDate.fromDateTime(filter.from);
    final targetMonth = JalaliDate(first.year + 5, first.month, 1);
    final exclusiveLimit = JalaliDate(
      targetMonth.year,
      targetMonth.month,
      first.day.clamp(1, targetMonth.monthLength),
    ).toDateTime();
    if (!filter.to.isBefore(exclusiveLimit)) {
      throw ArgumentError('Temporal range exceeds five Jalali years');
    }
    final today = reportDate(now);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    from = filter.from;
    to = filter.to.isBefore(yesterday) ? filter.to : yesterday;
  }
  final DateTime requestedFrom, requestedTo;
  late final DateTime from, to;
  bool get isEmpty => to.isBefore(from);
  bool get truncated => to.isBefore(requestedTo);
  DateTime get endExclusive => DateTime(to.year, to.month, to.day + 1);
  int get dayCount => isEmpty
      ? 0
      : DateTime.utc(
          to.year,
          to.month,
          to.day + 1,
        ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
}

class TemporalCashTotal {
  const TemporalCashTotal({required this.income, required this.expense});
  final BigInt income, expense;
  BigInt get net => income - expense;
  BigInt value(TemporalCashMetric metric) => switch (metric) {
    TemporalCashMetric.income => income,
    TemporalCashMetric.expense => expense,
    TemporalCashMetric.net => net,
  };
}

/// A real clipped calendar period; no missing day or artificial period is made.
class TemporalPeriod {
  const TemporalPeriod({
    required this.from,
    required this.to,
    required this.naturalFrom,
    required this.naturalTo,
  });
  final DateTime from, to, naturalFrom, naturalTo;
  bool get partial => from != naturalFrom || to != naturalTo;
}

class TemporalBucket {
  const TemporalBucket({
    required this.key,
    required this.days,
    required this.periods,
    required this.total,
    required this.average,
    required this.otherAverage,
    required this.relativeToOther,
    required this.rank,
  });

  /// 1-based calendar key, always in calendar order (not rank order).
  final int key, days;
  final List<TemporalPeriod> periods;
  final TemporalCashTotal total;
  final TemporalRatio? average, otherAverage, relativeToOther;

  /// Competition rank: equal exact daily averages receive the same rank.
  final int? rank;
  int get periodCount => periods.length;
  int get partialPeriodCount => periods.where((p) => p.partial).length;
}

class TemporalFinancialAnalysis {
  const TemporalFinancialAnalysis({
    required this.range,
    required this.metric,
    required this.byCurrency,
  });
  final TemporalRange range;
  final TemporalCashMetric metric;
  final Map<String, Map<TemporalDimension, List<TemporalBucket>>> byCurrency;
}

int temporalBucketKey(JalaliDate day, TemporalDimension dimension) =>
    switch (dimension) {
      TemporalDimension.weekday => day.weekDay,
      TemporalDimension.weekOfMonth => _monthWeekKey(day),
      TemporalDimension.dayOfMonth => day.day,
      TemporalDimension.month => day.month,
      TemporalDimension.season => (day.month - 1) ~/ 3 + 1,
    };

// Zero means a natural edge week has fewer than four days in this month.
int _monthWeekKey(JalaliDate day) {
  final offset = JalaliDate(day.year, day.month, 1).weekDay - 1;
  final natural = (day.day + offset - 1) ~/ 7;
  final firstEligible = 7 - offset >= 4 ? 0 : 1;
  final start = natural * 7 - offset + 1;
  final from = start.clamp(1, day.monthLength);
  final to = (start + 6).clamp(1, day.monthLength);
  return to - from + 1 < 4 ? 0 : natural - firstEligible + 1;
}

bool _eligibleWeek(JalaliDate day, TemporalRange range) {
  if (_monthWeekKey(day) == 0 || range.isEmpty) return false;
  final (start, end) = _period(day, TemporalDimension.weekOfMonth);
  final from = start.isBefore(range.from) ? range.from : start;
  final to = end.isAfter(range.to) ? range.to : end;
  return DateTime.utc(
        to.year,
        to.month,
        to.day,
      ).difference(DateTime.utc(from.year, from.month, from.day)).inDays >=
      3;
}

(DateTime, DateTime) _period(JalaliDate day, TemporalDimension dimension) {
  final date = day.toDateTime();
  if (dimension == TemporalDimension.weekday ||
      dimension == TemporalDimension.dayOfMonth) {
    return (date, date);
  }
  final month = JalaliDate(day.year, day.month, 1);
  if (dimension == TemporalDimension.weekOfMonth) {
    final start = (day.day - day.weekDay + 1).clamp(1, day.monthLength);
    final end = (day.day + 7 - day.weekDay).clamp(1, day.monthLength);
    return (
      JalaliDate(day.year, day.month, start).toDateTime(),
      JalaliDate(day.year, day.month, end).toDateTime(),
    );
  }
  final start = dimension == TemporalDimension.month
      ? month
      : JalaliDate(day.year, ((day.month - 1) ~/ 3) * 3 + 1, 1);
  final next = start.addMonths(dimension == TemporalDimension.month ? 1 : 3);
  final end = next.addDays(-1);
  return (start.toDateTime(), end.toDateTime());
}

/// Reuses approved cash classification, direct/allocated tags and reversal dates.
/// Only calendar exposure and aggregation are new; no ledger state is changed.
TemporalFinancialAnalysis buildTemporalFinancialAnalysis(
  ReportSnapshot snapshot,
  ReportFilter filter, {
  required DateTime now,
  TemporalCashMetric metric = TemporalCashMetric.expense,
}) {
  final range = TemporalRange(filter, now: now);
  final report = buildPersonalReport(
    snapshot,
    filter,
    kind: PersonalReportKind.cashFlow,
    now: now,
  );
  final currencies = <String>{
    if (filter.currency != null) filter.currency!,
    for (final a in snapshot.accounts)
      if (filter.accountMatches(a.id) &&
          (filter.currency == null || filter.currency == a.currency))
        a.currency,
    for (final m in report.movements) m.entry.amount.currency,
  };
  final output = <String, Map<TemporalDimension, List<TemporalBucket>>>{};
  for (final currency in currencies) {
    final tables = <TemporalDimension, List<TemporalBucket>>{};
    for (final dimension in TemporalDimension.values) {
      final count = switch (dimension) {
        TemporalDimension.weekday => 7,
        TemporalDimension.weekOfMonth => 5,
        TemporalDimension.dayOfMonth => 31,
        TemporalDimension.month => 12,
        TemporalDimension.season => 4,
      };
      final days = List.filled(count, 0);
      final income = List.filled(count, BigInt.zero);
      final expense = List.filled(count, BigInt.zero);
      final periods = List.generate(count, (_) => <DateTime, TemporalPeriod>{});
      for (var offset = 0; offset < range.dayCount; offset++) {
        final date = DateTime(
          range.from.year,
          range.from.month,
          range.from.day + offset,
        );
        final jalali = JalaliDate.fromDateTime(date);
        if (dimension == TemporalDimension.weekOfMonth &&
            !_eligibleWeek(jalali, range)) {
          continue;
        }
        final index = temporalBucketKey(jalali, dimension) - 1;
        days[index]++;
        final (start, end) = _period(jalali, dimension);
        periods[index][start] = TemporalPeriod(
          from: start.isBefore(range.from) ? range.from : start,
          to: end.isAfter(range.to) ? range.to : end,
          naturalFrom: start,
          naturalTo: end,
        );
      }
      for (final movement in report.movements) {
        final date = reportDate(movement.entry.occurredAt);
        if (range.isEmpty ||
            date.isBefore(range.from) ||
            date.isAfter(range.to) ||
            movement.entry.amount.currency != currency) {
          continue;
        }
        final jalali = JalaliDate.fromDateTime(date);
        if (dimension == TemporalDimension.weekOfMonth &&
            !_eligibleWeek(jalali, range)) {
          continue;
        }
        final index = temporalBucketKey(jalali, dimension) - 1;
        final amount = BigInt.from(movement.minorUnits);
        if (movement.cashType == AccountEntryType.income ||
            movement.cashType == AccountEntryType.refund) {
          income[index] += amount;
        } else if (movement.cashType == AccountEntryType.expense) {
          expense[index] += amount;
        }
      }
      final totals = List.generate(
        count,
        (i) => TemporalCashTotal(income: income[i], expense: expense[i]),
      );
      final values = totals.map((t) => t.value(metric)).toList();
      final total = values.fold(BigInt.zero, (a, b) => a + b);
      final averages = List.generate(
        count,
        (i) => days[i] == 0
            ? null
            : TemporalRatio(values[i], BigInt.from(days[i])),
      );
      tables[dimension] = List.unmodifiable(
        List.generate(count, (i) {
          final otherDays =
              days.fold<int>(0, (sum, day) => sum + day) - days[i];
          final otherTotal = total - values[i];
          final baseline = otherDays > 0 && otherTotal > BigInt.zero
              ? TemporalRatio(otherTotal, BigInt.from(otherDays))
              : null;
          final average = averages[i];
          return TemporalBucket(
            key: i + 1,
            days: days[i],
            periods: List.unmodifiable(periods[i].values),
            total: totals[i],
            average: average,
            otherAverage: average == null ? null : baseline,
            relativeToOther: average == null || baseline == null
                ? null
                : TemporalRatio(
                    average.numerator * baseline.denominator,
                    average.denominator * baseline.numerator,
                  ),
            rank: average == null
                ? null
                : 1 +
                      averages
                          .where((a) => a != null && a.compareTo(average) > 0)
                          .length,
          );
        }),
      );
    }
    output[currency] = Map.unmodifiable(tables);
  }
  return TemporalFinancialAnalysis(
    range: range,
    metric: metric,
    byCurrency: Map.unmodifiable(output),
  );
}
