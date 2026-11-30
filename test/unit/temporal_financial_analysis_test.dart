import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/domain/temporal_financial_analysis.dart';

void main() {
  final account = FinancialAccount(
    id: StableId.generate(),
    name: 'نقدی',
    currency: 'IRR',
    type: FinancialAccountType.cash,
  );
  AccountEntry entry(
    DateTime date,
    int amount, {
    AccountEntryType type = AccountEntryType.expense,
    String? reference,
  }) => AccountEntry(
    id: StableId.generate(),
    accountId: account.id,
    type: type,
    amount: Money(minorUnits: amount, currency: 'IRR'),
    occurredAt: date,
    referenceId: reference,
  );
  test('rolling five-year bound preserves selected day within month', () {
    final filter = ReportFilter(
      from: const JalaliDate(1400, 2, 20).toDateTime(),
      to: const JalaliDate(1405, 2, 19).toDateTime(),
    );
    expect(TemporalRange(filter, now: DateTime(2030)).isEmpty, isFalse);
  });
  test('weighted baseline includes other zero days and ranking uses daily averages', () {
    final first = const JalaliDate(1405, 1, 1).toDateTime();
    final second = const JalaliDate(1405, 1, 2).toDateTime();
    final end = const JalaliDate(1405, 1, 8).toDateTime();
    final result = buildTemporalFinancialAnalysis(
      ReportSnapshot(
        accounts: [account],
        entries: [entry(first, 100), entry(end, 100), entry(second, 100)],
      ),
      ReportFilter(from: first, to: end),
      now: const JalaliDate(1405, 1, 9).toDateTime(),
    );
    final buckets = result.byCurrency['IRR']![TemporalDimension.weekday]!;
    final a = buckets[JalaliDate.fromDateTime(first).weekDay - 1];
    final b = buckets[JalaliDate.fromDateTime(second).weekDay - 1];
    expect(a.days, 2);
    expect(a.rank, 1);
    expect(b.rank, 1);
    expect(a.otherAverage!.numerator, BigInt.from(100));
    expect(a.otherAverage!.denominator, BigInt.from(6));
    expect(
      a.relativeToOther!.compareTo(TemporalRatio(BigInt.from(6), BigInt.one)),
      0,
    );
  });
  test('direct any/all/excluded/untagged filters remain cash semantics', () {
    final date = const JalaliDate(1405, 1, 1).toDateTime();
    final tagged = entry(date, 100), untagged = entry(date, 40);
    final x = StableId.generate(), y = StableId.generate();
    final snapshot = ReportSnapshot(
      accounts: [account],
      entries: [tagged, untagged],
      entryTags: {
        tagged.id: {x, y},
      },
    );
    BigInt amount(ReportFilter filter) => buildTemporalFinancialAnalysis(
      snapshot,
      filter,
      now: const JalaliDate(1405, 1, 2).toDateTime(),
    ).byCurrency['IRR']![TemporalDimension.dayOfMonth]!.first.total.expense;
    expect(
      amount(ReportFilter(from: date, to: date, tags: {x})),
      BigInt.from(100),
    );
    expect(
      amount(
        ReportFilter(
          from: date,
          to: date,
          tags: {x, y},
          tagMode: ReportTagMode.all,
        ),
      ),
      BigInt.from(100),
    );
    expect(
      amount(ReportFilter(from: date, to: date, excludedTags: {x})),
      BigInt.from(40),
    );
    expect(
      amount(
        ReportFilter(from: date, to: date, tagMode: ReportTagMode.untagged),
      ),
      BigInt.from(40),
    );
  });
  test('all five dimensions count real zero days; yesterday clips periods', () {
    final start = const JalaliDate(1405, 1, 1).toDateTime();
    final end = const JalaliDate(1405, 1, 31).toDateTime();
    final result = buildTemporalFinancialAnalysis(
      ReportSnapshot(accounts: [account]),
      ReportFilter(from: start, to: end),
      now: const JalaliDate(1405, 1, 15).toDateTime(),
    );
    expect(result.range.dayCount, 14);
    expect(result.range.truncated, isTrue);
    for (final buckets in result.byCurrency['IRR']!.values) {
      expect(buckets.fold(0, (int n, b) => n + b.days), 14);
      expect(
        buckets
            .where((b) => b.days == 0)
            .every((b) => b.rank == null && b.average == null),
        isTrue,
      );
      expect(
        buckets.where((b) => b.days > 0).every((b) => b.rank == 1),
        isTrue,
      );
    }
    final month = result.byCurrency['IRR']![TemporalDimension.month]!.first;
    expect(month.partialPeriodCount, 1);
    expect(month.otherAverage, isNull);
  });
  test(
    'four month positions include every day across leap and ordinary years',
    () {
      for (var year = 1399; year <= 1406; year++) {
        for (var month = 1; month <= 12; month++) {
          final first = JalaliDate(year, month, 1);
          final last = JalaliDate(year, month, first.monthLength);
          for (var day = 1; day <= first.monthLength; day++) {
            expect(
              temporalBucketKey(
                JalaliDate(year, month, day),
                TemporalDimension.weekOfMonth,
              ),
              day <= 7
                  ? 1
                  : day <= 14
                  ? 2
                  : day <= 21
                  ? 3
                  : 4,
            );
          }
          final result = buildTemporalFinancialAnalysis(
            ReportSnapshot(
              accounts: [account],
              entries: [entry(last.toDateTime(), 90)],
            ),
            ReportFilter(from: first.toDateTime(), to: last.toDateTime()),
            now: last.addDays(1).toDateTime(),
          );
          final buckets =
              result.byCurrency['IRR']![TemporalDimension.weekOfMonth]!;
          expect(buckets.map((b) => b.days), [7, 7, 7, first.monthLength - 21]);
          expect(buckets.every((b) => b.partialPeriodCount == 0), isTrue);
          expect(buckets.last.total.expense, BigInt.from(90));
          expect(buckets.last.periods.single.naturalTo, last.toDateTime());
        }
      }
    },
  );
  test('clipped periods retain money and exposure in weighted baseline', () {
    final from = const JalaliDate(1405, 1, 5).toDateTime();
    final end = const JalaliDate(1405, 1, 18).toDateTime();
    final result = buildTemporalFinancialAnalysis(
      ReportSnapshot(
        accounts: [account],
        entries: [
          entry(from, 30),
          entry(const JalaliDate(1405, 1, 8).toDateTime(), 70),
          entry(end, 40),
        ],
      ),
      ReportFilter(from: from, to: const JalaliDate(1405, 1, 31).toDateTime()),
      now: const JalaliDate(1405, 1, 19).toDateTime(),
    );
    final buckets = result.byCurrency['IRR']![TemporalDimension.weekOfMonth]!;
    expect(buckets.map((b) => b.days), [3, 7, 4, 0]);
    expect(buckets.map((b) => b.partialPeriodCount), [1, 0, 1, 0]);
    expect(buckets.map((b) => b.rank), [1, 1, 1, null]);
    expect(buckets[1].otherAverage!.numerator, BigInt.from(70));
    expect(buckets[1].otherAverage!.denominator, BigInt.from(7));
    expect(buckets[0].total.expense, BigInt.from(30));
    expect(
      buckets.fold(BigInt.zero, (n, b) => n + b.total.expense),
      BigInt.from(140),
    );
  });
  test(
    'single observed day is partial and ranked without invented baseline',
    () {
      final day = const JalaliDate(1404, 12, 29).toDateTime();
      final result = buildTemporalFinancialAnalysis(
        ReportSnapshot(accounts: [account], entries: [entry(day, 123)]),
        ReportFilter(from: day, to: day),
        now: const JalaliDate(1405, 1, 1).toDateTime(),
      );
      final bucket =
          result.byCurrency['IRR']![TemporalDimension.weekOfMonth]!.last;
      expect(bucket.days, 1);
      expect(bucket.partialPeriodCount, 1);
      expect(bucket.average!.numerator, BigInt.from(123));
      expect(bucket.average!.denominator, BigInt.one);
      expect(bucket.rank, 1);
      expect(bucket.otherAverage, isNull);
    },
  );
  test(
    'BigInt totals exceed int64 and exact ratios tie without floating point',
    () {
      final date = const JalaliDate(1405, 1, 1).toDateTime();
      final large = 9000000000000000000;
      final result = buildTemporalFinancialAnalysis(
        ReportSnapshot(
          accounts: [account],
          entries: [entry(date, large), entry(date, large)],
        ),
        ReportFilter(from: date, to: date),
        now: const JalaliDate(1405, 1, 2).toDateTime(),
      );
      final bucket =
          result.byCurrency['IRR']![TemporalDimension.dayOfMonth]!.first;
      expect(bucket.total.expense, BigInt.parse('18000000000000000000'));
      expect(
        TemporalRatio(
          BigInt.from(2),
          BigInt.from(3),
        ).compareTo(TemporalRatio(BigInt.from(4), BigInt.from(6))),
        0,
      );
    },
  );
  test(
    'reversal negates on its own date; transfers and adjustment are not cash',
    () {
      final first = const JalaliDate(1405, 1, 1).toDateTime();
      final second = const JalaliDate(1405, 1, 2).toDateTime();
      final original = entry(first, 100);
      final result = buildTemporalFinancialAnalysis(
        ReportSnapshot(
          accounts: [account],
          entries: [
            original,
            entry(
              second,
              -100,
              type: AccountEntryType.reversal,
              reference: original.id.value,
            ),
            entry(first, 999, type: AccountEntryType.transferOut),
            entry(first, 999, type: AccountEntryType.adjustment),
          ],
        ),
        ReportFilter(from: first, to: second),
        now: const JalaliDate(1405, 1, 3).toDateTime(),
      );
      final buckets = result.byCurrency['IRR']![TemporalDimension.dayOfMonth]!;
      expect(buckets[0].total.expense, BigInt.from(100));
      expect(buckets[1].total.expense, BigInt.from(-100));
      expect(buckets[0].otherAverage, isNull);
      expect(buckets[1].otherAverage!.numerator, BigInt.from(100));
    },
  );
  test('legacy and multiaccount constraints intersect and caller cannot mutate selection', () {
    final ids = {account.id};
    final filter = ReportFilter(
      from: DateTime(2026),
      to: DateTime(2026),
      accountIds: ids,
    );
    ids.clear();
    expect(filter.accountMatches(account.id), isTrue);
    expect(filter.accountMatches(null), isFalse);
    expect(
      ReportFilter(
        from: DateTime(2026),
        to: DateTime(2026),
        accountId: StableId.generate(),
        accountIds: {account.id},
      ).accountMatches(account.id),
      isFalse,
    );
  });
  test(
    'leap Esfand and Nowruz retain real days and clipped season periods',
    () {
      final from = const JalaliDate(1399, 12, 29).toDateTime();
      final to = const JalaliDate(1400, 1, 2).toDateTime();
      final result = buildTemporalFinancialAnalysis(
        ReportSnapshot(accounts: [account]),
        ReportFilter(from: from, to: to),
        now: const JalaliDate(1400, 1, 3).toDateTime(),
      );
      expect(result.range.dayCount, 4);
      final tables = result.byCurrency['IRR']!;
      expect(tables[TemporalDimension.dayOfMonth]![29].days, 1);
      expect(tables[TemporalDimension.dayOfMonth]![30].days, 0);
      final winter = tables[TemporalDimension.season]![3];
      expect(winter.days, 2);
      expect(
        winter.periods.single.naturalFrom,
        const JalaliDate(1399, 10, 1).toDateTime(),
      );
      expect(
        winter.periods.single.naturalTo,
        const JalaliDate(1399, 12, 30).toDateTime(),
      );
      expect(winter.periods.single.from, from);
      expect(winter.partialPeriodCount, 1);
      expect(tables[TemporalDimension.season]!.first.days, 2);
      final nonLeap = buildTemporalFinancialAnalysis(
        ReportSnapshot(accounts: [account]),
        ReportFilter(
          from: const JalaliDate(1400, 12, 1).toDateTime(),
          to: const JalaliDate(1400, 12, 29).toDateTime(),
        ),
        now: const JalaliDate(1401, 1, 1).toDateTime(),
      );
      final missing =
          nonLeap.byCurrency['IRR']![TemporalDimension.dayOfMonth]![29];
      expect(missing.days, 0);
      expect(missing.rank, isNull);
      expect(missing.average, isNull);
      expect(missing.periods, isEmpty);
    },
  );
  test(
    'near-equal large rational daily averages are not rounded into a tie',
    () {
      final from = const JalaliDate(1405, 1, 1).toDateTime();
      final result = buildTemporalFinancialAnalysis(
        ReportSnapshot(
          accounts: [account],
          entries: [
            entry(from, 9007199254740993),
            entry(const JalaliDate(1405, 1, 2).toDateTime(), 9007199254740992),
          ],
        ),
        ReportFilter(from: from, to: const JalaliDate(1405, 1, 2).toDateTime()),
        now: const JalaliDate(1405, 1, 3).toDateTime(),
      );
      final days = result.byCurrency['IRR']![TemporalDimension.dayOfMonth]!;
      expect(days[0].rank, 1);
      expect(days[1].rank, 2);
      expect(
        days[0].relativeToOther!.numerator,
        BigInt.parse('9007199254740993'),
      );
      expect(
        days[0].relativeToOther!.denominator,
        BigInt.parse('9007199254740992'),
      );
    },
  );
  test(
    'five-year bound is temporal only and future-only exposure is empty',
    () {
      final start = const JalaliDate(1400, 1, 1).toDateTime();
      final filter = ReportFilter(
        from: start,
        to: const JalaliDate(1405, 1, 1).toDateTime(),
      );
      expect(
        () => TemporalRange(filter, now: DateTime(2030)),
        throwsArgumentError,
      );
      expect(
        TemporalRange(
          ReportFilter(from: DateTime(2030), to: DateTime(2030, 2)),
          now: DateTime(2026),
        ).isEmpty,
        isTrue,
      );
    },
  );
}
