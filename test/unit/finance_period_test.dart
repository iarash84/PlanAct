import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/finance/domain/finance_period.dart';

void main() {
  test('a Jalali month includes its start and excludes the next month', () {
    final period = FinancePeriod(year: 1403, month: 12);
    final start = const JalaliDate(1403, 12, 1).toDateTime();

    expect(const JalaliDate(1403, 12, 1).monthLength, 30);
    expect(period.contains(start), isTrue);
    expect(
      period.contains(start.subtract(const Duration(microseconds: 1))),
      isFalse,
    );
    expect(
      period.contains(
        period.endExclusive.subtract(const Duration(microseconds: 1)),
      ),
      isTrue,
    );
    expect(period.contains(period.endExclusive), isFalse);
  });

  test('a year period includes all twelve Jalali months', () {
    final period = FinancePeriod(year: 1405);

    expect(period.contains(const JalaliDate(1405, 1, 1).toDateTime()), isTrue);
    expect(
      period.contains(const JalaliDate(1405, 12, 29).toDateTime()),
      isTrue,
    );
    expect(period.contains(period.endExclusive), isFalse);
  });

  test('period years use transaction dates and retain an open selection', () {
    final times = [
      const JalaliDate(1404, 1, 1).toDateTime(),
      const JalaliDate(1405, 1, 1).toDateTime(),
      const JalaliDate(1404, 12, 29).toDateTime(),
    ];

    expect(financePeriodYears(times), [1405, 1404]);
    expect(financePeriodYears(times, selectedYear: 1406), [1406, 1405, 1404]);
  });
}
