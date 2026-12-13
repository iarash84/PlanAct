import 'package:drift/native.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/calendar/domain/calendar_visibility.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/personal_occasions/application/personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/data/drift_personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_editor.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_delete_dialog.dart';
import 'package:planact/features/search/presentation/search_page.dart';

import 'global_search_test.dart' show settleIo, query, queryKey, Reader;

import 'package:planact/features/search/application/search_reader.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/localization/planact_localizations.dart';

void main() {
  testWidgets(
    'shell occasion search: type, inert body, edit/delete cancellation and committed refresh',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftPersonalOccasionRepository(database);
      await database.writeMetadata(
        'calendar_visibility_v1',
        const CalendarVisibility(occasions: false).storageValue,
      );
      final today = JalaliDate.now();
      final value = await SavePersonalOccasion(repository)(
        id: StableId.generate(),
        title: 'مریم',
        description: 'شرح کامل دوست',
        type: PersonalOccasionType.birthday,
        month: today.month,
        day: today.day,
        expectedRevision: 0,
      );
      await tester.pumpWidget(
        PlanActApp(repository: DriftCommitmentRepository(database)),
      );
      await settleIo(tester);
      await tester.tap(find.byKey(const ValueKey('shell-search')));
      await settleIo(tester);
      await query(tester, 'تولد');
      await tester.tap(find.byKey(const ValueKey('search-filter-occasion')));
      await tester.pumpAndSettle();
      expect(find.text('۱ نتیجه'), findsOneWidget);
      expect(find.text('مریم'), findsOneWidget);
      expect(find.textContaining('سال مبدأ نامعلوم'), findsOneWidget);
      await tester.tap(find.text('مریم'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonalOccasionEditor), findsNothing);
      await tester.tap(find.byKey(const ValueKey('personal-occasion-edit')));
      await tester.pumpAndSettle();
      expect(find.byType(PersonalOccasionEditor), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('personal-occasion-title')),
        'لغوشده',
      );
      await tester.binding.handlePopRoute();
      await settleIo(tester);
      expect((await repository.list()).single.title, 'مریم');
      await tester.tap(find.byKey(const ValueKey('personal-occasion-delete')));
      await tester.pumpAndSettle();
      expect(find.byType(PersonalOccasionDeleteDialog), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settleIo(tester);
      expect((await repository.list()).single.revision, value.revision);
      await tester.tap(find.byKey(const ValueKey('personal-occasion-edit')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('personal-occasion-title')),
        'مریم تازه',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('personal-occasion-save')),
      );
      await tester.tap(find.byKey(const ValueKey('personal-occasion-save')));
      await settleIo(tester);
      expect(find.byType(PersonalOccasionEditor), findsNothing);
      expect(find.text('مریم تازه'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(queryKey)).controller!.text,
        'تولد',
      );
      expect(
        tester
            .widget<FilterChip>(
              find.byKey(const ValueKey('search-filter-occasion')),
            )
            .selected,
        isTrue,
      );
      expect((await repository.list()).single.revision, 2);
      await tester.binding.handlePopRoute();
      await settleIo(tester);
      expect(find.text('مریم تازه'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('shell-search')));
      await settleIo(tester);
      await query(tester, 'تولد');
      await tester.tap(find.byKey(const ValueKey('personal-occasion-delete')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('personal-occasion-confirm-delete')),
      );
      await settleIo(tester);
      expect(find.text('مریم تازه'), findsNothing);
      expect(await repository.list(), isEmpty);
      expect((await repository.list(includeDeleted: true)).single.revision, 3);
      await tester.binding.handlePopRoute();
      await settleIo(tester);
      expect(find.byType(SearchPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'committed edit refresh failure retries reading only and retains query/filter/scroll',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var failed = false;
      var edits = 0;
      var reads = 0;
      final documents = List.generate(
        20,
        (index) => occasionSearchDocument(
          PersonalOccasion(
            id: StableId.generate(),
            title: 'مورد $index',
            type: PersonalOccasionType.birthday,
            month: 1,
            day: 1,
          ),
        ),
      );
      final reader = Reader(() async {
        reads++;
        if (failed) throw StateError('read');
        return documents;
      });
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: PlanActTheme.light(),
          home: SearchPage(
            reader: reader,
            onOpenCommitment: (_) async {},
            onOpenNote: (_) async {},
            onOpenOccasion: (_) async {
              edits++;
              failed = true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await query(tester, 'تولد');
      await tester.tap(find.byKey(const ValueKey('search-filter-occasion')));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pumpAndSettle();
      final controller = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!;
      final offset = controller.offset;
      await tester.tap(
        find
            .byKey(const ValueKey('personal-occasion-edit'))
            .hitTestable()
            .first,
      );
      await tester.pumpAndSettle();
      expect(edits, 1);
      expect(controller.offset, offset);
      failed = false;
      // Retry through the app-bar read command, without invoking the committed action.
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();
      expect(reads, 3);
      expect(edits, 1);
      expect(controller.offset, offset);
      expect(
        tester.widget<TextField>(find.byKey(queryKey)).controller!.text,
        'تولد',
      );
      controller.jumpTo(0);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilterChip>(
              find.byKey(const ValueKey('search-filter-occasion')),
            )
            .selected,
        isTrue,
      );
    },
  );
}
