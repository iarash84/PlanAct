import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/features/actuals/data/drift_actual_repository.dart';
import 'package:planact/features/actuals/domain/actual.dart';
import 'package:planact/features/commitments/application/commitment_plan_use_case.dart';
import 'package:planact/features/commitments/data/drift_commitment_plan_repository.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/scheduling/application/occurrence_actions.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';
import 'package:planact/features/scheduling/presentation/actual_text_dialog.dart';
import 'package:planact/features/scheduling/presentation/occurrence_action_row.dart';

class _Writer extends DriftActualRepository {
  _Writer(super.database);

  bool fail = false;
  int attempts = 0;
  Completer<void>? pending;

  @override
  Future<Occurrence> recordOccurrenceActual({
    required Occurrence expected,
    required ActualOutcome outcome,
    required DateTime recordedAt,
    String? note,
  }) async {
    attempts++;
    await pending?.future;
    if (fail) throw StateError('test write failure');
    return super.recordOccurrenceActual(
      expected: expected,
      outcome: outcome,
      recordedAt: recordedAt,
      note: note,
    );
  }
}

class _Fixture {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  late final plans = DriftCommitmentPlanRepository(db);
  late final writer = _Writer(db);
  late CommitmentPlan plan;
  int refreshes = 0;

  Future<void> open(WidgetTester tester, Brightness brightness) async {
    await tester.runAsync(() async {
      plan = await CreateCommitmentPlan(
        commitments: DriftCommitmentRepository(db),
        plans: plans,
      )(title: 'ثبت انجام‌شدن', startAt: DateTime(2026, 12, 5, 10));
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: brightness == Brightness.light
            ? PlanActTheme.light()
            : PlanActTheme.dark(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SingleChildScrollView(
              child: OccurrenceActionRow(
                occurrence: plan.occurrences.single,
                executor: PersistedOccurrenceActionExecutor(
                  plans: plans,
                  actuals: writer,
                ),
                onChanged: () async {
                  refreshes++;
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.last);
  await tester.tap(finder.last);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    for (final note in ['', 'یادداشت نتیجه']) {
      testWidgets('one Save records completion ($brightness, note: $note)', (
        tester,
      ) async {
        final fixture = _Fixture();
        addTearDown(fixture.db.close);
        await fixture.open(tester, brightness);
        await _tap(tester, find.text('انجام شد / حضور داشت'));
        await tester.enterText(
          find.byKey(const ValueKey('actual-text-input')),
          note,
        );
        await _tap(tester, find.widgetWithText(FilledButton, 'ذخیره'));
        expect(find.text('تأیید ثبت'), findsNothing);
        expect(find.byType(ActualTextDialog), findsNothing);
        final results = (await tester.runAsync(fixture.writer.list))!;
        expect(results.single.outcome, ActualOutcome.completed);
        expect(results.single.note, note.isEmpty ? isNull : note);
        expect(fixture.refreshes, 1);
        expect(fixture.writer.attempts, 1);
        final saved = (await tester.runAsync(
          () => fixture.plans.findByCommitmentId(fixture.plan.commitment.id),
        ))!;
        expect(saved.occurrences.single.status, OccurrenceStatus.completed);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'cancel writes nothing; failure retains note and permits explicit retry',
    (tester) async {
      final fixture = _Fixture();
      addTearDown(fixture.db.close);
      await fixture.open(tester, Brightness.light);
      await _tap(tester, find.text('انجام شد / حضور داشت'));
      await tester.enterText(
        find.byKey(const ValueKey('actual-text-input')),
        'لغو',
      );
      await _tap(tester, find.widgetWithText(TextButton, 'انصراف'));
      expect((await tester.runAsync(fixture.writer.list))!, isEmpty);
      expect(fixture.writer.attempts, 0);
      await _tap(tester, find.text('انجام شد / حضور داشت'));
      await tester.enterText(
        find.byKey(const ValueKey('actual-text-input')),
        'پیش‌نویس',
      );
      fixture.writer.fail = true;
      await _tap(tester, find.widgetWithText(FilledButton, 'ذخیره'));
      expect(find.text('تأیید ثبت'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'پیش‌نویس',
      );
      expect(find.textContaining('ذخیره نشد'), findsOneWidget);
      expect((await tester.runAsync(fixture.writer.list))!, isEmpty);
      fixture.writer.fail = false;
      await _tap(tester, find.widgetWithText(FilledButton, 'ذخیره'));
      expect(
        (await tester.runAsync(fixture.writer.list))!.single.note,
        'پیش‌نویس',
      );
      expect(fixture.refreshes, 1);
    },
  );

  testWidgets('pending Save blocks Back, cancellation and repeated callback', (
    tester,
  ) async {
    final fixture = _Fixture();
    addTearDown(fixture.db.close);
    await fixture.open(tester, Brightness.light);
    await _tap(tester, find.text('انجام شد / حضور داشت'));
    fixture.writer.pending = Completer<void>();
    final save = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'ذخیره'))
        .onPressed!;
    save();
    save();
    await tester.pump();
    expect(fixture.writer.attempts, 1);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'ذخیره'))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'انصراف'))
          .onPressed,
      isNull,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(ActualTextDialog), findsOneWidget);
    fixture.writer.pending!.complete();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect((await tester.runAsync(fixture.writer.list))!, hasLength(1));
    expect(fixture.refreshes, 1);
  });

  testWidgets('other outcomes still require confirmation', (tester) async {
    final fixture = _Fixture();
    addTearDown(fixture.db.close);
    await fixture.open(tester, Brightness.light);
    final action = availableOccurrenceActions(fixture.plan.occurrences.single)
        .firstWhere((a) => a.type == OccurrenceActionType.providerCancelled);
    await _tap(tester, find.text(action.label));
    await _tap(tester, find.widgetWithText(FilledButton, 'ذخیره'));
    expect(find.text('تأیید ثبت'), findsOneWidget);
    expect(fixture.writer.attempts, 0);
    await _tap(tester, find.widgetWithText(TextButton, 'انصراف'));
    expect(find.byType(ActualTextDialog), findsOneWidget);
    expect((await tester.runAsync(fixture.writer.list))!, isEmpty);
  });
}
