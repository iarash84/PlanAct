import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/calendar/presentation/calendar_page.dart';
import 'package:planact/features/calendar/presentation/calendar_commitment_card.dart';
import 'package:planact/features/commitments/application/cycle_outcome_progress_reader.dart';
import 'package:planact/features/commitments/domain/counted_commitment_progress.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';

import '../fixtures/counted_commitment.dart';

class _Reader implements CycleOutcomeProgressReader {
  int completed = 2;
  bool fail = false;
  final requests = <Set<StableId>>[];
  @override
  Future<Map<StableId, CycleOutcomeProgress>> readOutcomeProgress(
    Set<StableId> ids,
  ) async {
    requests.add(ids);
    if (fail) throw StateError('read failed');
    return {
      for (final id in ids)
        id: CycleOutcomeProgress(
          startDate: LocalDate(2026, 11, 1),
          progress: CountedCommitmentProgress(
            outcomes: CountedProgress(10, {
              ProgressPart.completed: completed,
              ProgressPart.cancelled: 1,
              ProgressPart.remaining: 9 - completed,
            }),
            payments: null,
            excludedCancellations: 0,
            ambiguous: false,
          ),
        ),
    };
  }
}

void main() {
  testWidgets('card selects its occurrence cycle, not another current cycle', (
    tester,
  ) async {
    final historical = countedPlan(start: LocalDate(2025, 1, 1));
    final other = countedPlan();
    final reader = _Reader();
    final progress = await reader.readOutcomeProgress({historical.cycle.id});
    reader.completed = 8;
    progress.addAll(await reader.readOutcomeProgress({other.cycle.id}));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: PlanActTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: CalendarCommitmentCard(
              commitment: historical.commitment,
              occurrences: [historical.occurrences.first],
              reminderRules: const [],
              detailsExpanded: true,
              cycleProgress: progress,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('occurrence-progress')), findsOneWidget);
    expect(find.byKey(const ValueKey('payment-progress')), findsNothing);
    expect(find.textContaining('۲۰٪'), findsWidgets);
    expect(find.textContaining('۸۰٪'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  for (final dark in [false, true]) {
    testWidgets(
      'selected day expands cycle outcomes, retries and refreshes dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final plan = countedPlan(start: LocalDate(2026, 11, 29));
        final reader = _Reader()..fail = true;
        Future<void> mount() => tester.pumpWidget(
          MaterialApp(
            locale: const Locale('fa'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: CalendarPage(
                commitments: [plan.commitment],
                scheduledDates: const {},
                initialDate: JalaliDate.fromDateTime(DateTime(2026, 11, 29)),
                occurrences: {
                  plan.commitment.id.value: [plan.occurrences.first],
                },
                progressReader: reader,
              ),
            ),
          ),
        );
        await mount();
        await tester.pumpAndSettle();
        expect(reader.requests.single, {plan.cycle.id});
        expect(find.byKey(const ValueKey('occurrence-progress')), findsNothing);
        final toggle = find.byKey(
          ValueKey('calendar-details-toggle-${plan.commitment.id.value}'),
        );
        await tester.scrollUntilVisible(
          toggle,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        final retry = find.text('تلاش دوباره');
        // Localized retry wording is obtained from the mounted resource.
        final context = tester.element(toggle);
        final retryButton = find.widgetWithText(
          TextButton,
          planActL10n(context).commonRetry,
        );
        expect(retryButton, findsOneWidget);
        reader.fail = false;
        await tester.ensureVisible(retryButton);
        await tester.pumpAndSettle();
        await tester.tap(retryButton);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('occurrence-progress')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('payment-progress')), findsNothing);
        expect(find.textContaining('۲۰٪'), findsWidgets);
        reader.completed = 3;
        await mount();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('occurrence-progress')),
          findsOneWidget,
        );
        expect(find.textContaining('۳۰٪'), findsWidgets);
        await tester.scrollUntilVisible(
          toggle,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('occurrence-progress')), findsNothing);
        expect(reader.requests.length, 3);
        expect(tester.takeException(), isNull);
        expect(retry, findsNothing);
      },
    );
  }
}
