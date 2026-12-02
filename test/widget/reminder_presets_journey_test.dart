import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/commitments/application/commitment_plan_use_case.dart';
import 'package:planact/features/commitments/data/drift_commitment_plan_repository.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/finance/data/drift_financial_expectation_repository.dart';
import 'package:planact/features/reminders/application/reminder_service.dart';
import 'package:planact/features/reminders/data/drift_reminder_repository.dart';
import 'package:planact/features/reminders/domain/reminder.dart';
import 'package:planact/features/reminders/presentation/occurrence_reminders.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';
import 'package:planact/features/scheduling/application/occurrence_actions.dart';

class _Platform implements ReminderPlatformAdapter {
  @override
  Future<void> cancel(ReminderInstance instance) async {}
  @override
  Future<void> schedule(ReminderInstance instance) async {}
}

class _DelayedReminderRepository extends DriftReminderRepository {
  _DelayedReminderRepository(super.database, this.readDelay);

  final Duration readDelay;

  @override
  Future<List<ReminderRule>> listRules() async {
    await Future<void>.delayed(readDelay);
    return super.listRules();
  }
}

class _ControlledEditService extends ReminderService {
  _ControlledEditService()
    : super(repository: InMemoryReminderRepository(), platform: _Platform());

  final started = Completer<void>();
  final completed = Completer<bool>();

  @override
  Future<bool> editOccurrenceRules({
    required StableId occurrenceId,
    required List<ReminderRule> expected,
    required List<ReminderRule> selected,
    required DateTime now,
  }) {
    started.complete();
    return completed.future;
  }
}

Future<void> _waitUntil(
  WidgetTester tester, {
  required bool Function() ready,
}) async {
  // Advance real I/O and fake-clock frames, but wait only for the target state.
  // Other Details sections may keep scheduling loading-animation frames.
  final deadline = Stopwatch()..start();
  do {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    if (ready()) return;
  } while (deadline.elapsed < const Duration(seconds: 10));
  fail('Details did not reach the expected target state within 10 seconds.');
}

void main() {
  testWidgets('ready control does not require unrelated animations to stop', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [LinearProgressIndicator(), Text('ready control')],
          ),
        ),
      ),
    );
    final control = find.text('ready control');
    await _waitUntil(
      tester,
      ready: () => control.hitTestable().evaluate().isNotEmpty,
    );
    expect(tester.binding.hasScheduledFrame, isTrue);
    expect(control.hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final outcome in ['success', 'command failure', 'refresh failure']) {
    testWidgets('disposed reminder row handles $outcome', (tester) async {
      final service = _ControlledEditService();
      final date = DateTime(2026, 12, 3, 12);
      final occurrence = Occurrence(
        id: StableId.generate(),
        cycleId: StableId.generate(),
        scheduleDefinitionId: StableId.generate(),
        occurrenceKey: 'reminder-row-lifetime',
        originalScheduledAt: date,
        currentScheduledAt: date,
      );
      var refreshes = 0;
      var showRow = true;
      late StateSetter updateHost;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                updateHost = setState;
                return showRow
                    ? OccurrenceReminders(
                        occurrence: occurrence,
                        service: service,
                        onSaved: () async {
                          refreshes++;
                          if (outcome == 'refresh failure') {
                            throw StateError('Refresh failed');
                          }
                        },
                      )
                    : const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('ویرایش یادآوری‌ها'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ذخیرهٔ یادآوری‌ها'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(service.started.isCompleted, isTrue);
      updateHost(() => showRow = false);
      await tester.pump();
      expect(find.byType(OccurrenceReminders), findsNothing);
      if (outcome == 'command failure') {
        service.completed.completeError(StateError('Save failed'));
      } else {
        service.completed.complete(false);
      }
      await tester.pumpAndSettle();
      expect(refreshes, outcome == 'command failure' ? 0 : 1);
      expect(tester.takeException(), isNull);
    });
  }

  for (final readDelay in [Duration.zero, const Duration(milliseconds: 150)]) {
    testWidgets(
      'Details reminder edit persists day presets and refreshes its row '
      '(read delay: ${readDelay.inMilliseconds} ms)',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() async {
          await tester.runAsync(db.close);
        });
        final commitments = DriftCommitmentRepository(db);
        final plans = DriftCommitmentPlanRepository(db);
        final repository = _DelayedReminderRepository(db, readDelay);
        final service = ReminderService(
          repository: repository,
          platform: _Platform(),
        );
        late CommitmentPlan plan;
        await tester.runAsync(() async {
          plan =
              await CreateCommitmentPlan(
                commitments: commitments,
                plans: plans,
                reminderService: service,
              )(
                title: 'تمدید بیمه',
                startAt: DateTime.now(),
                reminderOffsets: [const Duration(minutes: 15)],
              );
        });
        var refreshes = 0;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: Stack(
                children: [
                  child!,
                  if (readDelay != Duration.zero)
                    const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(child: LinearProgressIndicator()),
                    ),
                ],
              ),
            ),
            home: CommitmentDetailsPage(
              commitment: plan.commitment,
              repository: commitments,
              planRepository: plans,
              expectationRepository: DriftFinancialExpectationRepository(db),
              occurrenceExecutor: PersistedOccurrenceActionExecutor(
                plans: plans,
                reminders: service,
              ),
              onSaved: () async {
                refreshes++;
              },
            ),
          ),
        );
        final edit = find.byTooltip('ویرایش یادآوری‌ها');
        await _waitUntil(tester, ready: () => edit.evaluate().isNotEmpty);
        await tester.scrollUntilVisible(
          edit,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await _waitUntil(tester, ready: () => edit.evaluate().isNotEmpty);
        await tester.ensureVisible(edit);
        await _waitUntil(
          tester,
          ready: () => edit.hitTestable().evaluate().isNotEmpty,
        );
        await tester.tap(edit);
        await _waitUntil(
          tester,
          ready: () => find.byType(AlertDialog).evaluate().isNotEmpty,
        );
        // Finish the finite dialog entrance, not every animation on the page.
        await tester.pump(const Duration(milliseconds: 300));
        await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'آلارم'));
        await tester.tap(find.widgetWithText(ChoiceChip, 'آلارم'));
        await tester.pump(const Duration(milliseconds: 300));
        for (final label in ['۳ روز قبل', '۱۰ روز قبل']) {
          final chip = find.widgetWithText(ActionChip, label);
          await tester.ensureVisible(chip);
          await tester.tap(chip);
          await tester.pump(const Duration(milliseconds: 300));
        }
        await tester.tap(find.text('ذخیرهٔ یادآوری‌ها'));
        await _waitUntil(
          tester,
          ready: () =>
              refreshes == 1 &&
              find.textContaining('۳ روز قبل از شروع').evaluate().isNotEmpty &&
              find.textContaining('۱۰ روز قبل از شروع').evaluate().isNotEmpty,
        );
        expect(refreshes, 1);
        expect(find.textContaining('۳ روز قبل از شروع'), findsOneWidget);
        expect(find.textContaining('۱۰ روز قبل از شروع'), findsOneWidget);
        await tester.runAsync(() async {
          expect(
            (await repository.listRules())
                .where((r) => r.enabled)
                .map((r) => r.offset),
            unorderedEquals([
              const Duration(minutes: -15),
              const Duration(days: -3),
              const Duration(days: -10),
            ]),
          );
          expect(
            (await repository.listRules())
                .where((r) => r.enabled)
                .every((r) => r.delivery == ReminderDelivery.alarm),
            isTrue,
          );
        });
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
