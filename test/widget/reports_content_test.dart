import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/commitments/domain/commitment_cycle.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/transaction_card.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/presentation/report_movement_list.dart';
import 'package:planact/features/reports/presentation/reports_content.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';

final _day = DateTime(2026, 10, 13);
final _filter = ReportFilter(from: _day, to: _day);

Future<void> _pumpContent(
  WidgetTester tester, {
  required ReportSnapshot snapshot,
  required PersonalReportKind kind,
  ReportGrouping grouping = ReportGrouping.month,
  int generation = 1,
  ValueChanged<ReportGrouping>? onGroupingChanged,
  Future<void> Function(StableId)? onOpenTransaction,
  Future<void> Function(Commitment)? onOpenCommitment,
  bool dark = false,
}) async {
  final report = buildPersonalReport(snapshot, _filter, kind: kind, now: _day);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: SingleChildScrollView(
            child: Builder(
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: ReportsContent(
                  report: report,
                  data: snapshot,
                  kind: kind,
                  filter: _filter,
                  grouping: grouping,
                  now: _day,
                  generation: generation,
                  onGroupingChanged: onGroupingChanged ?? (_) {},
                  onOpenTransaction: onOpenTransaction,
                  onOpenCommitment: onOpenCommitment,
                ).build(context),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'standalone content delegates grouping without owning it ($dark)',
      (tester) async {
        ReportGrouping? selected;
        await _pumpContent(
          tester,
          snapshot: const ReportSnapshot(),
          kind: PersonalReportKind.cashFlow,
          grouping: ReportGrouping.day,
          onGroupingChanged: (value) => selected = value,
          dark: dark,
        );
        final selector = tester.widget<DropdownButtonFormField<ReportGrouping>>(
          find.byType(DropdownButtonFormField<ReportGrouping>),
        );
        expect(selector.initialValue, ReportGrouping.day);
        selector.onChanged!(ReportGrouping.account);
        expect(selected, ReportGrouping.account);
        await tester.pump();
        expect(
          tester
              .widget<DropdownButtonFormField<ReportGrouping>>(
                find.byType(DropdownButtonFormField<ReportGrouping>),
              )
              .initialValue,
          ReportGrouping.day,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'standalone movement sections retain IDs, amounts and reset keys',
    (tester) async {
      final account = FinancialAccount(
        id: StableId.generate(),
        name: 'نقد',
        currency: 'IRR',
        type: FinancialAccountType.cash,
      );
      final entry = AccountEntry(
        id: StableId.generate(),
        accountId: account.id,
        type: AccountEntryType.expense,
        amount: const Money(minorUnits: 9007199254740991, currency: 'IRR'),
        occurredAt: _day,
      );
      final snapshot = ReportSnapshot(accounts: [account], entries: [entry]);
      StableId? opened;
      await _pumpContent(
        tester,
        snapshot: snapshot,
        kind: PersonalReportKind.topic,
        generation: 7,
        onOpenTransaction: (id) async => opened = id,
      );
      final list = tester.widget<ReportMovementList>(
        find.byKey(const ValueKey('7:PersonalReportKind.topic:cash:IRR')),
      );
      expect(list.movements.single.minorUnits, 9007199254740991);
      final card = tester.widget<TransactionCard>(
        find.byKey(ValueKey('report-transaction:${entry.id}')).first,
      );
      expect(card.entry, same(entry));
      card.onTap!();
      expect(opened, entry.id);
      await _pumpContent(
        tester,
        snapshot: snapshot,
        kind: PersonalReportKind.topic,
        generation: 8,
      );
      expect(
        find.byKey(const ValueKey('7:PersonalReportKind.topic:cash:IRR')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('8:PersonalReportKind.topic:cash:IRR')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TransactionCard>(
              find.byKey(ValueKey('report-transaction:${entry.id}')).first,
            )
            .onTap,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('standalone occurrence details delegate the original owner', (
    tester,
  ) async {
    final owner = Commitment.create(title: 'کلاس', now: _day);
    final cycle = CommitmentCycle.create(
      commitmentId: owner.id,
      cycleType: CommitmentCycleType.openEnded,
      startDate: _day,
      completionRule: CompletionRule.manual,
    );
    final occurrence = Occurrence(
      id: StableId.generate(),
      cycleId: cycle.id,
      scheduleDefinitionId: StableId.generate(),
      occurrenceKey: 'one',
      originalScheduledAt: _day,
      currentScheduledAt: _day,
    );
    Commitment? opened;
    await _pumpContent(
      tester,
      snapshot: ReportSnapshot(
        commitments: [owner],
        cycles: [cycle],
        occurrences: [occurrence],
      ),
      kind: PersonalReportKind.performance,
      onOpenCommitment: (value) async => opened = value,
    );
    final section = find.byType(ExpansionTile).first;
    await tester.ensureVisible(section);
    await tester.tap(section);
    await tester.pumpAndSettle();
    final tile = tester.widget<ListTile>(find.widgetWithText(ListTile, 'کلاس'));
    tile.onTap!();
    expect(opened, same(owner));
    expect(tester.takeException(), isNull);
  });
}
