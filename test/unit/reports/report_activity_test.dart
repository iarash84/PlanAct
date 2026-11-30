import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/domain/report_activity.dart';

void main() {
  test('counts unique filtered transaction records, not money or usage', () {
    final account = StableId.generate();
    ReportMovement movement(
      DateTime date,
      AccountEntryType type, {
      String currency = 'IRR',
      AccountEntryType? cashType,
    }) => ReportMovement(
      AccountEntry(
        id: StableId.generate(),
        accountId: account,
        type: type,
        amount: Money(minorUnits: 100, currency: currency),
        occurredAt: date,
      ),
      type == AccountEntryType.reversal ? -100 : 100,
      cashType ?? type,
    );
    final original = movement(DateTime(2026, 11, 1), AccountEntryType.expense);
    final reversal = movement(
      DateTime(2026, 11, 2),
      AccountEntryType.reversal,
      cashType: AccountEntryType.expense,
    );
    final usd = movement(
      DateTime(2026, 11, 2),
      AccountEntryType.income,
      currency: 'USD',
    );
    final counts = financialRecordCounts([
      original,
      original,
      reversal,
      usd,
      movement(DateTime(2026, 11, 2), AccountEntryType.transferIn),
      movement(DateTime(2026, 10, 31), AccountEntryType.income),
    ], ReportFilter(from: DateTime(2026, 11, 1), to: DateTime(2026, 11, 3)));
    expect(counts, {DateTime(2026, 11, 1): 1, DateTime(2026, 11, 2): 2});
    expect(original.minorUnits, 100);
    expect(reversal.minorUnits, -100);
  });
}
