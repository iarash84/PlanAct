import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/commitments/domain/commitment_color.dart';
import 'package:planact/features/notes/application/calendar_note_repository.dart';
import 'package:planact/features/notes/domain/calendar_note.dart';
import 'package:planact/features/notes/presentation/calendar_note_delete_dialog.dart';
import 'package:planact/features/notes/presentation/calendar_note_tile.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';

class ControlledDeleteNotes implements CalendarNoteRepository {
  final delegate = InMemoryCalendarNoteRepository();
  @override
  Future<List<CalendarNote>> list() => delegate.list();
  @override
  Future<List<CalendarNote>> loadRange(LocalDate start, LocalDate end) =>
      delegate.loadRange(start, end);
  int writes = 0;
  Object? failure;
  Completer<void>? pending;

  @override
  Future<void> save(CalendarNote note, {required int expectedRevision}) async {
    writes++;
    await pending?.future;
    if (failure != null) throw failure!;
    return delegate.save(note, expectedRevision: expectedRevision);
  }
}

void main() {
  final note = CalendarNote(
    id: StableId.generate(),
    title: 'یادداشت مستقل',
    description:
        'توضیح کامل یادداشت با چند خط متن بدون کوتاه‌سازی یا حذف جزئیات',
    date: LocalDate(2026, 12, 13),
    color: CommitmentColor.rose,
    revision: 1,
  );
  const confirm = ValueKey('calendar-note-confirm-delete');

  Future<void> host(
    WidgetTester tester,
    ControlledDeleteNotes repository, {
    Brightness brightness = Brightness.light,
  }) async {
    await repository.save(note, expectedRevision: 0);
    repository.writes = 0;
    await tester.binding.setSurfaceSize(const Size(320, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: brightness == Brightness.light
            ? PlanActTheme.light()
            : PlanActTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(2)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: SingleChildScrollView(
              child: CalendarNoteTile(
                note: note,
                onEdit: () {},
                onDelete: () =>
                    CalendarNoteDeleteDialog.show(context, repository, note),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> open(WidgetTester tester) async {
    final action = find.byKey(const ValueKey('calendar-note-delete'));
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'inert full card and cancel then delete at 320dp scale 2 RTL $brightness',
      (tester) async {
        final repository = ControlledDeleteNotes();
        await host(tester, repository, brightness: brightness);
        expect(find.byType(Card), findsOneWidget);
        final description = find.text(note.description);
        expect(description, findsOneWidget);
        expect(tester.widget<Text>(description).maxLines, isNull);
        await tester.tap(find.text(note.title));
        await tester.pumpAndSettle();
        expect(find.byType(CalendarNoteDeleteDialog), findsNothing);
        await open(tester);
        await tester.tap(find.text('انصراف'));
        await tester.pumpAndSettle();
        expect(repository.writes, 0);
        expect(await repository.list(), hasLength(1));
        await open(tester);
        await tester.tap(find.byKey(confirm));
        await tester.pumpAndSettle();
        expect(repository.writes, 1);
        expect(await repository.list(), isEmpty);
        expect(find.byType(CalendarNoteDeleteDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'pending deletion blocks Back and duplicates; failure can retry',
    (tester) async {
      final repository = ControlledDeleteNotes();
      await host(tester, repository);
      repository.pending = Completer<void>();
      repository.failure = StateError('injected');
      await open(tester);
      await tester.tap(find.byKey(confirm));
      await tester.pump();
      await tester.tap(find.byKey(confirm));
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(repository.writes, 1);
      expect(find.byType(CalendarNoteDeleteDialog), findsOneWidget);
      repository.pending!.complete();
      await tester.pumpAndSettle();
      expect(find.text('یادداشت حذف نشد. دوباره تلاش کنید.'), findsOneWidget);
      expect(await repository.list(), hasLength(1));
      repository.failure = null;
      await tester.tap(find.byKey(confirm));
      await tester.pumpAndSettle();
      expect(repository.writes, 2);
      expect(await repository.list(), isEmpty);
    },
  );

  testWidgets('stale deletion requires reopening instead of blind retry', (
    tester,
  ) async {
    final repository = ControlledDeleteNotes();
    await host(tester, repository);
    repository.failure = const StaleCalendarNote();
    await open(tester);
    await tester.tap(find.byKey(confirm));
    await tester.pumpAndSettle();
    expect(tester.widget<TextButton>(find.byKey(confirm)).onPressed, isNull);
    expect(repository.writes, 1);
    expect(await repository.list(), hasLength(1));
  });
}
