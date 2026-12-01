import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/classification/domain/tag.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/domain/financial_chart_projections.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';

void main() {
  final account = StableId.generate();
  final otherAccount = StableId.generate();
  final day = DateTime(2026, 10, 13);
  final food = Tag(id: StableId.generate(), label: 'خوراک', createdAt: day);
  final travel = Tag(id: StableId.generate(), label: 'سفر', createdAt: day);

  AccountEntry entry(
    int amount,
    AccountEntryType type, {
    DateTime? date,
    StableId? accountId,
    String currency = 'IRR',
    String? referenceId,
  }) => AccountEntry(
    id: StableId.generate(),
    accountId: accountId ?? account,
    type: type,
    amount: Money(minorUnits: amount, currency: currency),
    occurredAt: date ?? day,
    referenceId: referenceId,
    category: 'دستهٔ قدیمی نباید مبنا باشد',
  );

  for (final type in [AccountEntryType.expense, AccountEntryType.income]) {
    test(
      'disjoint stable tag combinations, exact totals and filters: $type',
      () {
        const exact = 9007199254740993;
        final both = entry(exact, type);
        final same = entry(7, type);
        final single = entry(11, type);
        final bare = entry(13, type);
        final other = entry(1000, type, accountId: otherAccount);
        final foreign = entry(2000, type, currency: 'USD');
        final snapshot = ReportSnapshot(
          entries: [both, same, single, bare, other, foreign],
          tags: [travel, food],
          entryTags: {
            both.id: {travel.id, food.id},
            same.id: {food.id, travel.id},
            single.id: {food.id},
          },
        );
        List<ReportTagCombinationShare> project(ReportFilter filter) {
          final report = buildPersonalReport(
            snapshot,
            filter,
            kind: PersonalReportKind.cashFlow,
            now: day,
          );
          return tagCombinationShares(report.movements, snapshot, 'IRR', type);
        }

        final shares = project(
          ReportFilter(
            from: day,
            to: day,
            accountIds: {account},
            currency: 'IRR',
          ),
        );
        expect(shares.length, 3);
        final combined = shares.singleWhere((s) => s.tagIds.length == 2);
        expect(combined.tagIds.toSet(), {food.id, travel.id});
        expect(combined.label, contains(' + '));
        expect(combined.minorUnits, exact + 7);
        expect(shares.singleWhere((s) => s.tagIds.isEmpty).minorUnits, 13);
        expect(shares.fold<int>(0, (n, s) => n + s.minorUnits), exact + 31);
        expect(
          project(
            ReportFilter(
              from: day,
              to: day,
              tags: {food.id},
              excludedTags: {travel.id},
              accountId: account,
            ),
          ).single.minorUnits,
          11,
        );
        expect(
          project(
            ReportFilter(
              from: day,
              to: day,
              tags: {food.id, travel.id},
              tagMode: ReportTagMode.all,
            ),
          ).single.minorUnits,
          exact + 7,
        );
        expect(
          project(
            ReportFilter(
              from: day,
              to: day,
              accountId: account,
              currency: 'IRR',
              tagMode: ReportTagMode.untagged,
            ),
          ).single.minorUnits,
          13,
        );
      },
    );

    test(
      'reversal uses original tags on own date, retains zero and negative: $type',
      () {
        final original = entry(100, type, date: DateTime(2026, 10, 12));
        final reversal = entry(
          -100,
          AccountEntryType.reversal,
          referenceId: original.id.value,
        );
        final positive = entry(20, type);
        final cancelling = entry(
          -20,
          AccountEntryType.reversal,
          referenceId: positive.id.value,
        );
        final snapshot = ReportSnapshot(
          entries: [original, reversal, positive, cancelling],
          tags: [food, travel],
          entryTags: {
            original.id: {food.id},
            reversal.id: {travel.id},
          },
        );
        final report = buildPersonalReport(
          snapshot,
          ReportFilter(from: day, to: day, tags: {food.id}),
          kind: PersonalReportKind.cashFlow,
          now: day,
        );
        final shares = tagCombinationShares(
          report.movements,
          snapshot,
          'IRR',
          type,
        );
        expect(shares.single.tagIds, [food.id]);
        expect(shares.single.minorUnits, -100);
        final all = buildPersonalReport(
          snapshot,
          ReportFilter(from: day, to: day),
          kind: PersonalReportKind.cashFlow,
          now: day,
        );
        final allShares = tagCombinationShares(
          all.movements,
          snapshot,
          'IRR',
          type,
        );
        expect(allShares.singleWhere((s) => s.tagIds.isEmpty).minorUnits, 0);
        expect(allShares.fold<int>(0, (n, s) => n + s.minorUnits), -100);
      },
    );

    test(
      'allocation-limited movement is not expanded to whole transaction: $type',
      () {
        final transaction = entry(1000, type);
        final snapshot = ReportSnapshot(
          tags: [food, travel],
          entryTags: {
            transaction.id: {food.id, travel.id},
          },
        );
        final shares = tagCombinationShares(
          [ReportMovement(transaction, 37, type)],
          snapshot,
          'IRR',
          type,
        );
        expect(shares.single.minorUnits, 37);
        expect(shares.single.tagIds.length, 2);
      },
    );
  }
}
