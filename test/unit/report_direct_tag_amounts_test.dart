import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/classification/domain/tag.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/domain/financial_chart_projections.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';

void main() {
  for (final type in [AccountEntryType.expense, AccountEntryType.income]) {
    test('overlap, unique total, top five, signs and reversal: $type', () {
      final day = DateTime(2026, 12, 1);
      final tags = List.generate(
        8,
        (i) => Tag(id: StableId.generate(), label: 'tag $i', createdAt: day),
      )..sort((a, b) => a.id.value.compareTo(b.id.value));
      AccountEntry entry() => AccountEntry(
        id: StableId.generate(),
        accountId: StableId.generate(),
        type: type,
        amount: Money(minorUnits: 999, currency: 'IRR'),
        occurredAt: day,
      );
      final shared = entry();
      final zero = entry();
      final negative = entry();
      final bare = entry();
      final movements = [
        ReportMovement(shared, 37, type),
        ReportMovement(zero, 0, type),
        ReportMovement(negative, -12, type),
        ReportMovement(bare, 9, type),
      ];
      final snapshot = ReportSnapshot(
        tags: tags,
        entryTags: {
          shared.id: tags.take(6).map((t) => t.id).toSet(),
          zero.id: {tags[6].id},
          negative.id: {tags[7].id},
        },
      );
      final result = directReportTagAmounts(movements, snapshot, 'IRR', type);
      expect(result.total, 34);
      expect(result.leading.map((g) => g.tagId), tags.take(5).map((t) => t.id));
      expect(result.remaining.map((g) => g.minorUnits), [37, 0, -12]);
      expect(result.untagged?.minorUnits, 9);
      expect(result.maximumMagnitude, 37);
      expect(
        directReportTagAmounts(
          movements.reversed.toList(),
          snapshot,
          'IRR',
          type,
        ).leading.map((g) => g.tagId),
        result.leading.map((g) => g.tagId),
      );
      expect(directReportTagAmounts(movements, snapshot, 'USD', type).total, 0);
      final reversed = directReportTagAmounts(
        [ReportMovement(entry(), -37, type, original: shared)],
        snapshot,
        'IRR',
        type,
      );
      expect(reversed.leading, isEmpty);
      expect(reversed.remaining.length, 6);
      expect(reversed.remaining.every((g) => g.minorUnits == -37), isTrue);
      expect(reversed.untagged, isNull);

      const large = 9007199254740993;
      final exact = directReportTagAmounts(
        [
          ReportMovement(shared, large, type),
          ReportMovement(zero, large + 1, type),
          ReportMovement(bare, 0, type),
        ],
        snapshot,
        'IRR',
        type,
      );
      expect(exact.total, large * 2 + 1);
      expect(exact.leading.first.tagId, tags[6].id);
      expect(exact.leading.first.minorUnits, large + 1);
      expect(exact.maximumMagnitude, large + 1);
      expect(exact.untagged?.minorUnits, 0);
      expect(exact.signedAxis, isFalse);
      expect(reversed.signedAxis, isTrue);
      final empty = directReportTagAmounts([], snapshot, 'IRR', type);
      expect(empty.leading, isEmpty);
      expect(empty.remaining, isEmpty);
      expect(empty.untagged, isNull);
      expect(empty.total, 0);
    });
  }
}
