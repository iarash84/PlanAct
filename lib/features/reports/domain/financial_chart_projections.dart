import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/domain/financial_expectation.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';

class BalancePoint {
  const BalancePoint(this.date, this.amount);
  final DateTime date;
  final int amount;
}

/// Civil-day iteration avoids DST-sized duration assumptions. Always full ledger.
List<BalancePoint> accountBalanceSeries(
  ReportSnapshot snapshot,
  StableId accountId,
  ReportFilter filter,
) {
  final entries = snapshot.entries
      .where((e) => e.accountId == accountId)
      .toList();
  var balance = 0;
  final daily = <DateTime, int>{};
  for (final entry in entries) {
    final day = reportDate(entry.occurredAt);
    if (day.isBefore(filter.from)) {
      balance += entry.signedAmount.minorUnits;
    } else if (filter.dateMatches(day)) {
      daily[day] = (daily[day] ?? 0) + entry.signedAmount.minorUnits;
    }
  }
  final result = <BalancePoint>[];
  for (
    var day = filter.from;
    !day.isAfter(filter.to);
    day = DateTime(day.year, day.month, day.day + 1)
  ) {
    balance += daily[day] ?? 0;
    result.add(BalancePoint(day, balance));
  }
  return result;
}

enum FinancialDueState { settled, partial, pending, overdue }

bool isRecurringExpense(ReportSettlement item) =>
    item.row.commitment.kind == CommitmentKind.recurring &&
    item.expectation.direction == FinancialExpectationDirection.outgoing;

String jalaliReportMonth(Object date) {
  final day = JalaliDate.fromDateTime(reportDate(date));
  return '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}';
}

Map<String, ReportCashTotal> monthlyCashTotals(
  List<ReportMovement> movements,
  String currency,
  ReportFilter filter,
) {
  final months = <String, ReportCashTotal>{};
  final first = JalaliDate.fromDateTime(filter.from);
  var month = JalaliDate(first.year, first.month, 1);
  while (!month.toDateTime().isAfter(filter.to)) {
    months[jalaliReportMonth(month.toDateTime())] = ReportCashTotal();
    month = month.addMonths(1);
  }
  for (final m in movements) {
    if (!filter.dateMatches(m.entry.occurredAt) ||
        m.entry.amount.currency != currency ||
        !{
          AccountEntryType.income,
          AccountEntryType.expense,
          AccountEntryType.refund,
        }.contains(m.cashType)) {
      continue;
    }
    (months[jalaliReportMonth(m.entry.occurredAt)] ??= ReportCashTotal()).add(
      m,
    );
  }
  return months;
}

Map<String, List<ReportSettlement>> recurringSettlementMonths(
  List<ReportSettlement> rows,
) {
  final months = <String, List<ReportSettlement>>{};
  for (final s in rows.where(isRecurringExpense)) {
    (months[jalaliReportMonth(s.row.occurrence.currentScheduledAt)] ??= []).add(
      s,
    );
  }
  return months;
}

FinancialDueState financialDueState(ReportSettlement item, DateTime now) {
  if (item.remaining == 0) return FinancialDueState.settled;
  final due = item.row.occurrence.currentScheduledAt;
  final overdue = due is DateTime
      ? due.isBefore(now)
      : reportDate(due).isBefore(reportDate(now));
  if (overdue) return FinancialDueState.overdue;
  return item.allocated > 0
      ? FinancialDueState.partial
      : FinancialDueState.pending;
}

class ReportDirectTagAmount {
  const ReportDirectTagAmount(this.tagId, this.label, this.minorUnits);
  final StableId? tagId;
  final String label;
  final int minorUnits;
}

class ReportDirectTagAmounts {
  const ReportDirectTagAmounts({
    required this.total,
    required this.leading,
    required this.remaining,
    required this.untagged,
    required this.maximumMagnitude,
  });
  final int total;
  final List<ReportDirectTagAmount> leading;
  final List<ReportDirectTagAmount> remaining;
  final ReportDirectTagAmount? untagged;
  final int maximumMagnitude;
  bool get signedAxis =>
      [...leading, ...remaining, ?untagged].any((g) => g.minorUnits < 0);
}

/// Already-filtered exact amounts; memberships overlap, the unique total does not.
ReportDirectTagAmounts directReportTagAmounts(
  List<ReportMovement> movements,
  ReportSnapshot snapshot,
  String currency,
  AccountEntryType type,
) {
  final labels = {for (final tag in snapshot.tags) tag.id: tag.displayLabel};
  final totals = <StableId, int>{};
  var total = 0;
  int? untagged;
  for (final movement in movements) {
    if (movement.entry.amount.currency != currency ||
        movement.cashType != type) {
      continue;
    }
    total += movement.minorUnits;
    final ids =
        snapshot.entryTags[(movement.original ?? movement.entry).id] ??
        <StableId>{};
    if (ids.isEmpty) {
      untagged = (untagged ?? 0) + movement.minorUnits;
    }
    for (final id in ids) {
      totals[id] = (totals[id] ?? 0) + movement.minorUnits;
    }
  }
  final groups =
      [
        for (final item in totals.entries)
          ReportDirectTagAmount(
            item.key,
            labels[item.key] ?? item.key.value,
            item.value,
          ),
      ]..sort((a, b) {
        final amount = b.minorUnits.compareTo(a.minorUnits);
        return amount != 0 ? amount : a.tagId!.value.compareTo(b.tagId!.value);
      });
  final leading = groups.where((g) => g.minorUnits > 0).take(5).toList();
  final missing = untagged == null
      ? null
      : ReportDirectTagAmount(
          null,
          PersianCopy.reportsTagCombinationUntagged,
          untagged,
        );
  return ReportDirectTagAmounts(
    total: total,
    leading: List.unmodifiable(leading),
    remaining: List.unmodifiable(groups.skip(leading.length)),
    untagged: missing,
    maximumMagnitude: [...groups, ?missing].fold<int>(
      0,
      (max, g) => g.minorUnits.abs() > max ? g.minorUnits.abs() : max,
    ),
  );
}

class ReportPrimaryTagShare {
  const ReportPrimaryTagShare(this.tagId, this.label, this.minorUnits);

  /// Null is the explicit no-primary group, never a membership fallback.
  final StableId? tagId;
  final String label;
  final int minorUnits;

  String percentage(int positiveTotal) {
    if (minorUnits <= 0 || positiveTotal <= 0) return '';
    final tenths =
        (BigInt.from(minorUnits) * BigInt.from(1000) +
            BigInt.from(positiveTotal ~/ 2)) ~/
        BigInt.from(positiveTotal);
    return '${tenths ~/ BigInt.from(10)}.${tenths % BigInt.from(10)}';
  }
}

class ReportPrimaryTagDistribution {
  const ReportPrimaryTagDistribution(this.groups, this.chartGroups);

  /// Every exact group, including those aggregated into Other and nonpositive.
  final List<ReportPrimaryTagShare> groups;
  final List<ReportPrimaryTagShare> chartGroups;
  int get positiveTotal => groups
      .where((group) => group.minorUnits > 0)
      .fold<int>(0, (total, group) => total + group.minorUnits);
}

/// Consumes already-filtered movement amounts and explicit reader designations.
/// No membership/category inference, money splitting, or additional reads.
ReportPrimaryTagDistribution primaryReportTagShares(
  List<ReportMovement> movements,
  ReportSnapshot snapshot,
  String currency,
  AccountEntryType type,
) {
  final labels = {for (final tag in snapshot.tags) tag.id: tag.displayLabel};
  final totals = <StableId?, int>{};
  for (final movement in movements) {
    if (movement.entry.amount.currency != currency ||
        movement.cashType != type) {
      continue;
    }
    final id = movement.primaryReportTagId;
    totals[id] = (totals[id] ?? 0) + movement.minorUnits;
  }
  final named =
      [
        for (final item in totals.entries)
          if (item.key != null)
            ReportPrimaryTagShare(
              item.key,
              labels[item.key] ?? item.key!.value,
              item.value,
            ),
      ]..sort((a, b) {
        final amount = b.minorUnits.compareTo(a.minorUnits);
        return amount != 0 ? amount : a.tagId!.value.compareTo(b.tagId!.value);
      });
  final positive = named.where((group) => group.minorUnits > 0).toList();
  final withoutPrimary = totals.containsKey(null)
      ? ReportPrimaryTagShare(
          null,
          PersianCopy.reportsPrimaryTagMissing,
          totals[null]!,
        )
      : null;
  return ReportPrimaryTagDistribution(
    List.unmodifiable([...named, ?withoutPrimary]),
    List.unmodifiable([
      ...positive.take(10),
      if (positive.length > 10)
        ReportPrimaryTagShare(
          null,
          PersianCopy.reportsPrimaryTagOther,
          positive
              .skip(10)
              .fold<int>(0, (sum, group) => sum + group.minorUnits),
        ),
      ?withoutPrimary,
      ...named.where((group) => group.minorUnits <= 0),
    ]),
  );
}

class ReportTagCombinationShare {
  const ReportTagCombinationShare(this.tagIds, this.label, this.minorUnits);

  final List<StableId> tagIds;
  final String label;
  final int minorUnits;
}

/// Disjoint direct-membership sets: never split or duplicate a movement amount.
/// Movements already carry report filters and any allocation-only amount.
List<ReportTagCombinationShare> tagCombinationShares(
  List<ReportMovement> movements,
  ReportSnapshot snapshot,
  String currency,
  AccountEntryType type,
) {
  final tags = {for (final tag in snapshot.tags) tag.id: tag.displayLabel};
  final memberships = <String, List<StableId>>{};
  final totals = <String, int>{};
  for (final m in movements) {
    if (m.entry.amount.currency != currency || m.cashType != type) continue;
    final ids = (snapshot.entryTags[(m.original ?? m.entry).id] ?? {}).toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    final key = ids.map((id) => id.value).join(',');
    memberships[key] = ids;
    totals[key] = (totals[key] ?? 0) + m.minorUnits;
  }
  return [
    for (final item in totals.entries)
      ReportTagCombinationShare(
        List.unmodifiable(memberships[item.key]!),
        memberships[item.key]!.isEmpty
            ? PersianCopy.reportsTagCombinationUntagged
            : memberships[item.key]!
                  .map((id) => tags[id] ?? id.value)
                  .join(' + '),
        item.value,
      ),
  ];
}

ReportFilter precedingPeriod(ReportFilter f) {
  final end = DateTime(f.from.year, f.from.month, f.from.day - 1);
  final start = DateTime(end.year, end.month, end.day - f.dayCount + 1);
  return ReportFilter(
    from: start,
    to: end,
    tags: f.tags,
    excludedTags: f.excludedTags,
    tagMode: f.tagMode,
    tagSource: f.tagSource,
    commitmentId: f.commitmentId,
    cycleId: f.cycleId,
    commitmentKind: f.commitmentKind,
    occurrenceStatus: f.occurrenceStatus,
    accountId: f.accountId,
    accountIds: f.accountIds,
    category: f.category,
    entryType: f.entryType,
    currency: f.currency,
    source: f.source,
    settlementState: f.settlementState,
    query: f.query,
    originalDate: f.originalDate,
  );
}
