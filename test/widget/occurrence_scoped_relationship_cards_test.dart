import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/calendar/presentation/calendar_commitment_card.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/presentation/financial_relationship_badge.dart';

import '../fixtures/counted_commitment.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'owner aggregate remains separate from occurrence allocation dark=$dark',
      (tester) async {
        final plan = countedPlan();
        final first = plan.occurrences[0];
        final sibling = plan.occurrences[1];
        StableId? opened;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('fa'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
            home: Scaffold(
              body: ListView(
                children: [
                  CalendarCommitmentCard(
                    commitment: plan.commitment,
                    occurrences: [first, sibling],
                    reminderRules: const [],
                    summary: const CommitmentFinancialRelationshipSummary(
                      activeTransactionCount: 3,
                      hasHistory: true,
                    ),
                    occurrenceSummaries: {
                      first.id: const OccurrenceFinancialRelationshipSummary(
                        activeTransactionCount: 1,
                        hasHistory: false,
                      ),
                      sibling.id: const OccurrenceFinancialRelationshipSummary(
                        activeTransactionCount: 0,
                        hasHistory: false,
                      ),
                    },
                    onOpenOccurrenceRelationships: (id) async {
                      opened = id;
                    },
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final firstRow = find.byKey(
          ValueKey('calendar-occurrence-${first.id.value}'),
        );
        final secondRow = find.byKey(
          ValueKey('calendar-occurrence-${sibling.id.value}'),
        );
        final firstBadge = tester.widget<FinancialRelationshipBadge>(
          find.descendant(
            of: firstRow,
            matching: find.byType(FinancialRelationshipBadge),
          ),
        );
        final siblingBadge = tester.widget<FinancialRelationshipBadge>(
          find.descendant(
            of: secondRow,
            matching: find.byType(FinancialRelationshipBadge),
          ),
        );
        expect(
          firstBadge.transaction!.kind,
          FinancialRelationshipKind.allocation,
        );
        expect(siblingBadge.transaction!.kind, FinancialRelationshipKind.none);
        expect(firstBadge.commitment, isNull);
        final navigation = find.descendant(
          of: firstRow,
          matching: find.byType(TextButton),
        );
        expect(navigation, findsOneWidget);
        expect(
          find.descendant(of: secondRow, matching: find.byType(TextButton)),
          findsNothing,
        );
        await tester.ensureVisible(navigation);
        await tester.tap(navigation);
        expect(opened, first.id);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
