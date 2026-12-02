import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/classification/domain/tag.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/domain/financial_chart_projections.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';

void main() {
  final day = DateTime(2026, 10, 13);
  final account = StableId.generate();
  final food = Tag(id: StableId.generate(), label: 'خوراک', createdAt: day);
  final travel = Tag(id: StableId.generate(), label: 'سفر', createdAt: day);
  AccountEntry entry(
    int amount,
    AccountEntryType type, {
    String currency = 'IRR',
    DateTime? date,
    String? reference,
  }) => AccountEntry(
    id: StableId.generate(),
    accountId: account,
    type: type,
    amount: Money(minorUnits: amount, currency: currency),
    occurredAt: date ?? day,
    referenceId: reference,
    category: 'legacy',
  );

  for (final type in [AccountEntryType.expense, AccountEntryType.income]) {
    test(
      'explicit primary merges supplements, missing never inferred: $type',
      () {
        const exact = 9007199254740993;
        final a = entry(exact, type);
        final b = entry(7, type);
        final singleWithoutPrimary = entry(11, type);
        final bare = entry(13, type);
        final foreign = entry(1000, type, currency: 'USD');
        final snapshot = ReportSnapshot(
          entries: [a, b, singleWithoutPrimary, bare, foreign],
          tags: [food, travel],
          entryTags: {
            a.id: {food.id, travel.id},
            b.id: {food.id},
            singleWithoutPrimary.id: {food.id},
          },
          primaryReportTagIds: {
            a.id: food.id,
            b.id: food.id,
            foreign.id: travel.id,
          },
        );
        ReportPrimaryTagDistribution project(ReportFilter filter) =>
            primaryReportTagShares(
              buildPersonalReport(
                snapshot,
                filter,
                kind: PersonalReportKind.cashFlow,
                now: day,
              ).movements,
              snapshot,
              'IRR',
              type,
            );
        final result = project(ReportFilter(from: day, to: day));
        expect(result.groups.length, 2);
        expect(result.groups.first.tagId, food.id);
        expect(result.groups.first.minorUnits, exact + 7);
        expect(result.groups.last.label, 'بدون تگ اصلی');
        expect(result.groups.last.minorUnits, 24);
        expect(result.positiveTotal, exact + 31);
        final filtered = project(
          ReportFilter(
            from: day,
            to: day,
            tags: {food.id},
            excludedTags: {travel.id},
          ),
        );
        expect(filtered.groups.map((g) => g.minorUnits), [7, 11]);
        expect(filtered.groups.last.tagId, isNull);
      },
    );

    test(
      'top ten stable-ID ties, Other disjoint, missing and nonpositive: $type',
      () {
        final tags = List.generate(
          14,
          (i) => Tag(id: StableId.generate(), label: 'گروه $i', createdAt: day),
        );
        final sorted = [...tags]
          ..sort((a, b) => a.id.value.compareTo(b.id.value));
        final movements = [
          for (final tag in tags.reversed)
            ReportMovement(
              entry(999, type),
              tags.indexOf(tag) >= 12
                  ? (tags.indexOf(tag) == 12 ? 0 : -20)
                  : 100,
              type,
              primaryReportTagId: tag.id,
            ),
          ReportMovement(entry(9999, type), 5000, type),
        ];
        final result = primaryReportTagShares(
          movements,
          ReportSnapshot(tags: tags),
          'IRR',
          type,
        );
        final expectedIds = sorted
            .where((t) => tags.indexOf(t) < 12)
            .take(10)
            .map((t) => t.id);
        expect(result.chartGroups.take(10).map((g) => g.tagId), expectedIds);
        expect(result.chartGroups[10].label, 'سایر');
        expect(result.chartGroups[10].minorUnits, 200);
        expect(result.chartGroups[11].label, 'بدون تگ اصلی');
        expect(result.chartGroups[11].minorUnits, 5000);
        expect(result.chartGroups.skip(12).map((g) => g.minorUnits), [0, -20]);
        expect(result.groups.length, 15);
        expect(result.positiveTotal, 6200);
        expect(
          result.chartGroups.fold<int>(0, (n, g) => n + g.minorUnits),
          6180,
        );
        expect(result.groups.first.percentage(result.positiveTotal), '1.6');
        expect(result.chartGroups[10].percentage(result.positiveTotal), '3.2');
        expect(
          result.groups
              .where((g) => g.minorUnits <= 0)
              .every((g) => g.percentage(result.positiveTotal).isEmpty),
          isTrue,
        );
        final reordered = primaryReportTagShares(
          movements.reversed.toList(),
          ReportSnapshot(tags: tags),
          'IRR',
          type,
        );
        expect(
          reordered.chartGroups.map((g) => g.label),
          result.chartGroups.map((g) => g.label),
        );
      },
    );

    test(
      'amount ranking precedes ID and all-nonpositive stays exact: $type',
      () {
        final result = primaryReportTagShares(
          [
            ReportMovement(
              entry(1, type),
              10,
              type,
              primaryReportTagId: food.id,
            ),
            ReportMovement(
              entry(1, type),
              20,
              type,
              primaryReportTagId: travel.id,
            ),
          ],
          ReportSnapshot(tags: [food, travel]),
          'IRR',
          type,
        );
        expect(result.chartGroups.map((g) => g.minorUnits), [20, 10]);
        final negative = primaryReportTagShares(
          [
            ReportMovement(
              entry(1, type),
              -30,
              type,
              primaryReportTagId: food.id,
            ),
            ReportMovement(entry(1, type), 0, type),
          ],
          ReportSnapshot(tags: [food]),
          'IRR',
          type,
        );
        expect(negative.positiveTotal, 0);
        expect(negative.chartGroups.map((g) => g.minorUnits).toSet(), {0, -30});
        expect(negative.groups.every((g) => g.percentage(0).isEmpty), isTrue);
      },
    );

    test(
      'reversal original primary on own date, allocation remains limited: $type',
      () {
        final original = entry(100, type, date: DateTime(2026, 10, 12));
        final reversal = entry(
          -100,
          AccountEntryType.reversal,
          reference: original.id.value,
        );
        final snapshot = ReportSnapshot(
          entries: [original, reversal],
          tags: [food, travel],
          primaryReportTagIds: {original.id: food.id, reversal.id: travel.id},
        );
        final report = buildPersonalReport(
          snapshot,
          ReportFilter(from: day, to: day),
          kind: PersonalReportKind.cashFlow,
          now: day,
        );
        final result = primaryReportTagShares(
          report.movements,
          snapshot,
          'IRR',
          type,
        );
        expect(result.groups.single.tagId, food.id);
        expect(result.groups.single.minorUnits, -100);
        expect(report.movements.single.entry.occurredAt, day);
        final limited = primaryReportTagShares(
          [ReportMovement(original, 37, type, primaryReportTagId: food.id)],
          snapshot,
          'IRR',
          type,
        );
        expect(limited.groups.single.minorUnits, 37);
      },
    );
  }
}
