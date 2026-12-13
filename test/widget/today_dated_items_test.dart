import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/app_settings.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/calendar/domain/calendar_visibility.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/commitments/domain/commitment_color.dart';
import 'package:planact/features/notes/application/calendar_note_repository.dart';
import 'package:planact/features/notes/data/drift_calendar_note_repository.dart';
import 'package:planact/features/notes/presentation/calendar_note_editor.dart';

import 'package:planact/features/personal_occasions/application/personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/data/drift_personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_editor.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/today/presentation/today_page.dart';

class FailingReadOccasions implements PersonalOccasionRepository {
  FailingReadOccasions(this.delegate);
  final PersonalOccasionRepository delegate;
  int saves = 0;
  bool failRead = false;
  @override
  Future<List<PersonalOccasion>> list({bool includeDeleted = false}) =>
      delegate.list(includeDeleted: includeDeleted);
  @override
  Future<List<PersonalOccasionOccurrence>> loadRange(
    LocalDate start,
    LocalDate endExclusive,
  ) {
    if (failRead) throw StateError('injected read failure');
    return delegate.loadRange(start, endExclusive);
  }

  @override
  Future<void> save(
    PersonalOccasion value, {
    required int expectedRevision,
  }) async {
    await delegate.save(value, expectedRevision: expectedRevision);
    saves++;
    failRead = true;
  }
}

Future<void> settleIo(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pumpAndSettle();
}

Finder todayText(String value) =>
    find.descendant(of: find.byType(TodayPage), matching: find.text(value));

void main() {
  testWidgets(
    'committed occasion survives refresh failure; root retry reads without saving again',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = FailingReadOccasions(
        DriftPersonalOccasionRepository(db),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: PlanActTheme.light(),
          home: HomeShell(
            repository: DriftCommitmentRepository(db),
            occasionRepository: repository,
          ),
        ),
      );
      await settleIo(tester);
      await tester.tap(find.byKey(const ValueKey('shell-quick-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('quick-add-occasion')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('personal-occasion-title')),
        'ذخیرهٔ قطعی',
      );
      await tester.tap(find.byKey(const ValueKey('personal-occasion-date')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأیید تاریخ'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('personal-occasion-save')));
      await settleIo(tester);
      expect(repository.saves, 1);
      expect((await repository.list()).single.title, 'ذخیرهٔ قطعی');
      final page = tester.widget<TodayPage>(find.byType(TodayPage));
      expect(page.error, isNotNull);
      repository.failRead = false;
      await tester.tap(
        find
            .descendant(
              of: find.byType(TodayPage),
              matching: find.text('تلاش دوباره'),
            )
            .first,
      );
      await settleIo(tester);
      expect(todayText('ذخیرهٔ قطعی'), findsOneWidget);
      expect(repository.saves, 1);
      expect(tester.widget<TodayPage>(find.byType(TodayPage)).error, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'root Global Add note -> Today -> edit, hidden Calendar does not suppress either kind',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await AppSettings(db).writeCalendarVisibility(
        const CalendarVisibility(notes: false, occasions: false),
      );
      await tester.pumpWidget(
        PlanActApp(repository: DriftCommitmentRepository(db)),
      );
      await settleIo(tester);
      await tester.tap(find.byKey(const ValueKey('shell-quick-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('quick-add-note')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('calendar-note-title')),
        'یادداشت امروز',
      );
      await tester.tap(find.byKey(const ValueKey('calendar-note-date')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأیید تاریخ'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('calendar-note-save')));
      await settleIo(tester);
      expect(todayText('یادداشت امروز'), findsOneWidget);
      await tester.ensureVisible(todayText('یادداشت امروز'));
      await tester.tap(find.byKey(const ValueKey('calendar-note-edit')).first);
      await tester.pumpAndSettle();
      expect(find.byType(CalendarNoteEditor), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('calendar-note-title')),
        'یادداشت ویرایش‌شده',
      );
      await tester.tap(find.byKey(const ValueKey('calendar-note-save')));
      await settleIo(tester);
      expect(todayText('یادداشت امروز'), findsNothing);
      expect(todayText('یادداشت ویرایش‌شده'), findsOneWidget);
      expect((await DriftCalendarNoteRepository(db).list()).single.revision, 2);
      final noteDelete = find.byKey(const ValueKey('calendar-note-delete'));
      await tester.ensureVisible(noteDelete);
      await tester.tap(noteDelete);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('calendar-note-confirm-delete')),
      );
      await settleIo(tester);
      expect(await DriftCalendarNoteRepository(db).list(), isEmpty);
      expect(todayText('یادداشت ویرایش‌شده'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('shell-quick-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('quick-add-occasion')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('personal-occasion-title')),
        'مناسبت امروز',
      );
      await tester.tap(find.byKey(const ValueKey('personal-occasion-date')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأیید تاریخ'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('personal-occasion-save')));
      await settleIo(tester);
      expect(todayText('مناسبت امروز'), findsOneWidget);
      await tester.ensureVisible(todayText('مناسبت امروز'));
      await tester.tap(todayText('مناسبت امروز'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonalOccasionEditor), findsNothing);
      await tester.tap(find.byKey(const ValueKey('personal-occasion-edit')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('personal-occasion-title')),
        'مناسبت ویرایش‌شده',
      );
      await tester.tap(find.byKey(const ValueKey('personal-occasion-save')));
      await settleIo(tester);
      expect(find.byType(PersonalOccasionEditor), findsNothing);
      expect(todayText('مناسبت ویرایش‌شده'), findsOneWidget);
      await tester.ensureVisible(todayText('مناسبت ویرایش‌شده'));
      await tester.tap(todayText('مناسبت ویرایش‌شده'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('personal-occasion-delete')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('personal-occasion-confirm-delete')),
      );
      await settleIo(tester);
      expect(todayText('مناسبت ویرایش‌شده'), findsNothing);
      expect(await DriftPersonalOccasionRepository(db).list(), isEmpty);
      expect(await db.select(db.occurrences).get(), isEmpty);
      expect(await db.select(db.accountEntries).get(), isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'root day seven upcoming opens both editors, day eight excluded, RTL large text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final start = LocalDate.fromDateTime(DateTime.now());
      for (final offset in [7, 8, -1]) {
        await SaveCalendarNote(DriftCalendarNoteRepository(db))(
          id: StableId.generate(),
          title: 'یادداشت $offset',
          description: '',
          date: start.addDays(offset),
          color: CommitmentColor.values.first,
          expectedRevision: 0,
        );
        final date = start.addDays(offset);
        final jalali = JalaliDate.fromDateTime(
          DateTime(date.year, date.month, date.day),
        );
        await SavePersonalOccasion(DriftPersonalOccasionRepository(db))(
          id: StableId.generate(),
          title: 'مناسبت $offset',
          type: PersonalOccasionType.wedding,
          month: jalali.month,
          day: jalali.day,
          originalYear: jalali.year,
          annual: false,
          expectedRevision: 0,
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          theme: PlanActTheme.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
          ),
          home: HomeShell(repository: DriftCommitmentRepository(db)),
        ),
      );
      await settleIo(tester);
      expect(todayText('یادداشت 7'), findsOneWidget);
      // Let the unrelated native-reminder failure feedback expire before
      // exercising the narrow viewport's actual scroll/tap targets.
      ScaffoldMessenger.of(tester.element(find.byType(TodayPage)))
          .clearSnackBars();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        todayText('مناسبت 7'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(TodayPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(todayText('مناسبت 7'), findsOneWidget);
      expect(todayText('یادداشت 8'), findsNothing);
      expect(todayText('مناسبت 8'), findsNothing);
      expect(todayText('یادداشت -1'), findsNothing);
      expect(todayText('مناسبت -1'), findsNothing);
      await tester.ensureVisible(todayText('یادداشت 7'));
      final noteEdit = find.byKey(const ValueKey('calendar-note-edit')).last;
      await tester.ensureVisible(noteEdit);
      await tester.pumpAndSettle();
      await tester.tap(noteEdit);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('calendar-note-title')),
        'آیندهٔ ویرایش‌شده',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('calendar-note-save')),
      );
      await tester.tap(find.byKey(const ValueKey('calendar-note-save')));
      await settleIo(tester);
      expect(todayText('آیندهٔ ویرایش‌شده'), findsOneWidget);
      ScaffoldMessenger.of(tester.element(find.byType(TodayPage)))
          .clearSnackBars();
      await tester.pumpAndSettle();
      await tester.ensureVisible(todayText('مناسبت 7'));
      final edit = find.byKey(const ValueKey('personal-occasion-edit'));
      await tester.ensureVisible(edit);
      await tester.drag(find.byType(TodayPage), const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(edit.hitTestable(), findsOneWidget);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.byType(PersonalOccasionEditor), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settleIo(tester);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
