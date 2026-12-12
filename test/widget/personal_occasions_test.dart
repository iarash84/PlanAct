import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/calendar/domain/calendar_visibility.dart';
import 'package:planact/features/calendar/presentation/calendar_page.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/personal_occasions/application/personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/data/drift_personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_details.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_editor.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_widgets.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';

Future<void> settleIo(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pumpAndSettle();
}

PersonalOccasion sample() => PersonalOccasion(
  id: StableId.generate(),
  title: 'زادروز دوست',
  type: PersonalOccasionType.birthday,
  month: 1,
  day: 1,
);

Widget harness(Widget home, {double scale = 1, bool dark = false}) =>
    MaterialApp(
      theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
      home: home,
    );

void main() {
  testWidgets(
    'date picker tolerates invalid draft and cancellation preserves it',
    (tester) async {
      final repo = ControlledOccasions();
      final value = PersonalOccasion(
        id: StableId.generate(),
        title: 'اسفند سی',
        type: PersonalOccasionType.birthday,
        month: 12,
        day: 30,
      );
      await tester.pumpWidget(
        harness(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    PersonalOccasionEditor.show(context, repo, occasion: value),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      for (final year in ['۱۴۰۴', '۹۹۹۹۹۹']) {
        await tester.ensureVisible(
          find.byKey(const ValueKey('personal-occasion-year')),
        );
        await tester.enterText(
          find.byKey(const ValueKey('personal-occasion-year')),
          year,
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('personal-occasion-date')),
        );
        await tester.tap(find.byKey(const ValueKey('personal-occasion-date')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(
                find.byKey(const ValueKey('personal-occasion-year')),
              )
              .controller!
              .text,
          year,
        );
        expect(repo.saves, 0);
      }
      await tester.tap(find.byKey(const ValueKey('personal-occasion-save')));
      await tester.pumpAndSettle();
      expect(repo.saves, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('production Global Add -> Month -> Week -> details/edit/delete', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = DriftPersonalOccasionRepository(db);
    await tester.pumpWidget(
      PlanActApp(repository: DriftCommitmentRepository(db)),
    );
    await settleIo(tester);
    await tester.tap(find.byKey(const ValueKey('shell-quick-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick-add-occasion')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('personal-occasion-save')));
    await tester.pumpAndSettle();
    expect(await repository.list(), isEmpty);
    await tester.enterText(
      find.byKey(const ValueKey('personal-occasion-title')),
      'خاطرهٔ امروز',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('personal-occasion-date')),
    );
    await tester.tap(find.byKey(const ValueKey('personal-occasion-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأیید تاریخ'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('personal-occasion-year')),
    );
    // Explicitly clear the original year: no fabricated current year is saved.
    await tester.enterText(
      find.byKey(const ValueKey('personal-occasion-year')),
      '',
    );
    await tester.tap(find.byKey(const ValueKey('personal-occasion-save')));
    await settleIo(tester);
    expect(find.byType(PersonalOccasionEditor), findsNothing);
    final saved = (await repository.list()).single;
    expect(saved.originalYear, isNull);
    expect(saved.annual, isTrue);
    await tester.tap(find.widgetWithText(NavigationDestination, 'تقویم'));
    await settleIo(tester);
    expect(
      find.byKey(
        ValueKey('month-occasion-${JalaliDate.now().day}-${saved.id.value}'),
      ),
      findsOneWidget,
    );
    final tile = find.byType(PersonalOccasionTile);
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.byType(PersonalOccasionDetails), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('personal-occasion-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('personal-occasion-title')),
      'خاطرهٔ ویرایش‌شده',
    );
    await tester.tap(find.byKey(const ValueKey('personal-occasion-save')));
    await settleIo(tester);
    expect((await repository.list()).single.revision, 2);
    await tester.binding.handlePopRoute();
    await settleIo(tester);
    await tester.tap(find.text('هفته'));
    await settleIo(tester);
    expect(find.text('خاطرهٔ ویرایش‌شده'), findsOneWidget);
    await tester.ensureVisible(find.byType(PersonalOccasionTile));
    await tester.tap(find.byType(PersonalOccasionTile));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('personal-occasion-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('انصراف'));
    await tester.pumpAndSettle();
    expect((await repository.list()).single.revision, 2);
    await tester.tap(find.byKey(const ValueKey('personal-occasion-delete')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-occasion-confirm-delete')),
    );
    await settleIo(tester);
    expect(await repository.list(), isEmpty);
    expect((await repository.list(includeDeleted: true)).single.revision, 3);
    expect(find.byType(PersonalOccasionTile), findsNothing);
    for (final rows in [
      await db.select(db.commitments).get(),
      await db.select(db.occurrences).get(),
      await db.select(db.accountEntries).get(),
      await db.select(db.reminderInstances).get(),
      await db.select(db.entitlementLedgerEntries).get(),
    ]) {
      expect(rows, isEmpty);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final dark in [false, true]) {
    testWidgets(
      'RTL narrow large-text form cancellation and Month/Week type icons dark=$dark',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final repo = ControlledOccasions();
        final value = sample();
        await tester.pumpWidget(
          harness(
            Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => PersonalOccasionEditor.show(
                    context,
                    repo,
                    occasion: value,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
            scale: 2,
            dark: dark,
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('personal-occasion-description')),
        );
        await tester.enterText(
          find.byKey(const ValueKey('personal-occasion-description')),
          'پیش‌نویس',
        );
        await tester.tap(find.text('انصراف'));
        await tester.pumpAndSettle();
        expect(repo.saves, 0);
        await tester.pumpWidget(
          harness(
            Scaffold(
              body: CalendarPage(
                commitments: const [],
                scheduledDates: const {},
                initialDate: const JalaliDate(1405, 1, 1),
                occasionLoader: (start, end) async =>
                    projectPersonalOccasions([value], start, end),
              ),
            ),
            scale: 2,
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('month-occasion-1-${value.id.value}')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<Semantics>(find.byKey(const ValueKey('calendar-day-1')))
              .properties
              .label,
          contains(value.title),
        );
        await tester.tap(find.text('هفته'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(PersonalOccasionTile));
        expect(find.byIcon(personalOccasionIcon(value.type)), findsOneWidget);
        expect(find.text(value.title), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'save failure retains draft, pending blocks Back, retry commits only once',
    (tester) async {
      final repo = ControlledOccasions();
      final value = sample();
      await tester.pumpWidget(
        harness(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    PersonalOccasionEditor.show(context, repo, occasion: value),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('personal-occasion-title')),
        'عنوان تازه',
      );
      await tester.tap(find.byKey(const ValueKey('personal-occasion-save')));
      await tester.pumpAndSettle();
      expect(repo.saves, 1);
      expect(find.text('عنوان تازه'), findsOneWidget);
      repo.fail = false;
      repo.pending = Completer<void>();
      await tester.tap(find.byKey(const ValueKey('personal-occasion-save')));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(PersonalOccasionEditor), findsOneWidget);
      expect(repo.saves, 2);
      repo.pending!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(PersonalOccasionEditor), findsNothing);
      expect(repo.saves, 2);
    },
  );

  testWidgets('stale edit retains draft and stale delete requires reopening', (
    tester,
  ) async {
    final repo = ControlledOccasions()..stale = true;
    await tester.pumpWidget(
      harness(PersonalOccasionDetails(repository: repo, occasion: sample())),
    );
    await tester.tap(find.byKey(const ValueKey('personal-occasion-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('personal-occasion-title')),
      'پیش‌نویس کهنه',
    );
    await tester.tap(find.byKey(const ValueKey('personal-occasion-save')));
    await tester.pumpAndSettle();
    expect(find.text('پیش‌نویس کهنه'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('personal-occasion-save')),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('انصراف'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('personal-occasion-delete')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('personal-occasion-confirm-delete')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PersonalOccasionDetails), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(
            find.byKey(const ValueKey('personal-occasion-delete')),
          )
          .onPressed,
      isNull,
    );
    expect(repo.saves, 2);
    expect(tester.takeException(), isNull);
  });

  test('occasion visibility missing defaults on, explicit off round-trips independently', () {
    const value = CalendarVisibility(occasions: false);
    expect(CalendarVisibility.parse(value.storageValue).occasions, isFalse);
    expect(
      CalendarVisibility.parse(
        '{"version":1,"commitments":true,"notes":false,"income":false,"expense":false,"transfers":false}',
      ).occasions,
      isTrue,
    );
    expect(CalendarVisibility.parse(value.storageValue).notes, isTrue);
  });
}

class ControlledOccasions implements PersonalOccasionRepository {
  int saves = 0;
  bool fail = true;
  bool stale = false;
  Completer<void>? pending;
  @override
  Future<List<PersonalOccasion>> list({bool includeDeleted = false}) async =>
      [];
  @override
  Future<List<PersonalOccasionOccurrence>> loadRange(
    LocalDate start,
    LocalDate endExclusive,
  ) async => [];
  @override
  Future<void> save(
    PersonalOccasion occasion, {
    required int expectedRevision,
  }) async {
    saves++;
    if (stale) throw const StalePersonalOccasion();
    if (fail) throw StateError('injected save failure');
    await pending?.future;
  }
}
