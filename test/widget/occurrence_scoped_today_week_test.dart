import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/calendar/domain/holiday_provider.dart';
import 'package:planact/features/calendar/presentation/week_timeline_view.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/presentation/financial_relationship_badge.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/today/application/attention_engine.dart';
import 'package:planact/features/today/presentation/today_page.dart';

import '../fixtures/counted_commitment.dart';

class _Reader
    implements
        FinancialRelationshipSummaryReader,
        OccurrenceFinancialRelationshipSummaryReader {
  _Reader(this.related);
  final StableId related;
  final requests = <Set<StableId>>[];
  final ownerRequests = <Set<StableId>>[];
  bool history = false;
  @override
  Future<FinancialRelationshipSummaries> readSummaries({
    Iterable<StableId> commitmentIds = const [],
    Iterable<StableId> transactionIds = const [],
  }) async =>
      throw StateError('Occurrence consumers must use the scoped batch');
  @override
  Future<FinancialRelationshipSummaries> readOccurrenceSummaries({
    required Iterable<StableId> occurrenceIds,
    Iterable<StableId> commitmentIds = const [],
    Iterable<StableId> transactionIds = const [],
  }) async {
    requests.add(occurrenceIds.toSet());
    ownerRequests.add(commitmentIds.toSet());
    return FinancialRelationshipSummaries(
      transactions: const {},
      commitments: const {},
      occurrences: {
        for (final id in occurrenceIds)
          id: OccurrenceFinancialRelationshipSummary(
            activeTransactionCount: id == related && !history ? 1 : 0,
            hasHistory: id == related && history,
          ),
      },
    );
  }
}

void main() {
  for (final week in [false, true]) {
    testWidgets(
      '${week ? 'week' : 'today'} reads one scoped batch and refreshes after occurrence navigation',
      (tester) async {
        final start = LocalDate(2026, 11, 28);
        final plan = countedPlan(start: start);
        final first = plan.occurrences.first;
        final reader = _Reader(first.id);
        StableId? opened;
        Future<void> navigate(StableId id) async {
          opened = id;
          reader.history = true;
        }

        TodayActionItem item(int index) => TodayActionItem(
          id: 'today:${plan.occurrences[index].id.value}',
          type: TodayActionItemType.occurrence,
          title: plan.commitment.title,
          subtitle: 'رخداد',
          urgency: 0,
          sourceReference: plan.occurrences[index].id.value,
          commitment: plan.commitment,
        );
        final Widget page = week
            ? WeekTimelineView(
                date: JalaliDate.fromDateTime(start.toUtcDateForCalculation()),
                commitments: [plan.commitment],
                occurrences: {plan.commitment.id.value: plan.occurrences},
                holidays: IranianHolidayProvider(),
                summaryReader: reader,
                onOpenOccurrenceRelationships: navigate,
              )
            : TodayPage(
                commitments: [plan.commitment],
                scheduledDates: const {},
                summaryReader: reader,
                actionCenter: TodayActionCenter(
                  attention: const [],
                  today: [item(0), item(1)],
                  upcoming: const [],
                ),
                onAdd: () {},
                onCommitmentTap: (_) {},
                onCommitmentArchive: (_) {},
                onReview: (_) {},
                onOpenOccurrenceRelationships: navigate,
              );
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('fa'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: PlanActTheme.light(),
            home: Scaffold(body: page),
          ),
        );
        await tester.pumpAndSettle();
        expect(reader.requests, hasLength(1));
        expect(reader.requests.single, contains(first.id));
        expect(reader.ownerRequests.single, isEmpty);
        final badges = tester
            .widgetList<FinancialRelationshipBadge>(
              find.byType(FinancialRelationshipBadge),
            )
            .toList();
        expect(
          badges.where(
            (b) => b.transaction?.kind == FinancialRelationshipKind.allocation,
          ),
          hasLength(1),
        );
        expect(badges.every((b) => b.commitment == null), true);
        final navigation = find.widgetWithText(TextButton, 'تراکنش‌های مرتبط');
        expect(navigation, findsOneWidget);
        await tester.ensureVisible(navigation);
        await tester.tap(navigation);
        await tester.pumpAndSettle();
        expect(opened, first.id);
        expect(reader.requests, hasLength(2));
        expect(
          tester
              .widgetList<FinancialRelationshipBadge>(
                find.byType(FinancialRelationshipBadge),
              )
              .where(
                (b) => b.transaction?.kind == FinancialRelationshipKind.history,
              ),
          hasLength(1),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
