import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/features/commitments/application/commitment_plan_use_case.dart';
import 'package:planact/features/commitments/data/drift_commitment_plan_repository.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/finance/data/drift_financial_expectation_repository.dart';
import 'package:planact/features/reminders/application/reminder_service.dart';
import 'package:planact/features/reminders/data/drift_reminder_repository.dart';
import 'package:planact/features/reminders/domain/reminder.dart';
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

Future<void> _settle(
  WidgetTester tester, {
  required bool Function() ready,
}) async {
  // SQLite and delayed repository reads need real event-loop time. Waiting only
  // in pumpAndSettle's fake clock can strand an indeterminate loading animation.
  final deadline = Stopwatch()..start();
  do {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    if (ready() && !tester.binding.hasScheduledFrame) return;
  } while (deadline.elapsed < const Duration(seconds: 10));
  fail('Details did not reach the expected idle state within 10 seconds.');
}

void main() {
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
            builder: (context, child) =>
                Directionality(textDirection: TextDirection.rtl, child: child!),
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
        await _settle(tester, ready: () => edit.evaluate().isNotEmpty);
        await tester.scrollUntilVisible(
          edit,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await _settle(tester, ready: () => edit.evaluate().isNotEmpty);
        await tester.ensureVisible(edit);
        await _settle(
          tester,
          ready: () => edit.hitTestable().evaluate().isNotEmpty,
        );
        await tester.tap(edit);
        await _settle(
          tester,
          ready: () => find.byType(AlertDialog).evaluate().isNotEmpty,
        );
        await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'آلارم'));
        await tester.tap(find.widgetWithText(ChoiceChip, 'آلارم'));
        await tester.pumpAndSettle();
        for (final label in ['۳ روز قبل', '۱۰ روز قبل']) {
          final chip = find.widgetWithText(ActionChip, label);
          await tester.ensureVisible(chip);
          await tester.tap(chip);
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('ذخیرهٔ یادآوری‌ها'));
        await _settle(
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
