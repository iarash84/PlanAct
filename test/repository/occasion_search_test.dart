import 'dart:io';

import 'package:planact/features/calendar/domain/calendar_visibility.dart';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/personal_occasions/application/personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/data/drift_personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/search/application/search_reader.dart';
import 'package:planact/features/search/data/drift_search_reader.dart';
import 'package:planact/features/search/domain/search.dart';

void main() {
  test('pure occasion matching uses localized type, title, description and independent kind', () {
    final value = PersonalOccasion(
      id: StableId.generate(),
      title: 'مریم',
      description: 'دوست قدیمی',
      type: PersonalOccasionType.birthday,
      month: 12,
      day: 30,
    );
    final document = occasionSearchDocument(value);
    expect(searchDocuments([document], 'تولد'), [document]);
    expect(
      searchDocuments([document], 'مریم قدیمی', kind: SearchKind.occasion),
      [document],
    );
    expect(searchDocuments([document], 'تولد', kind: SearchKind.note), isEmpty);
    expect(
      (document.target as OccasionSearchTarget).value.originalYear,
      isNull,
    );
  });

  test('production cold reopen reads all current heads once without writes or calendar projection', () async {
    final directory = await Directory.systemTemp.createTemp('occasion-search-');
    final file = File('${directory.path}/personal.sqlite');
    var database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      final repository = DriftPersonalOccasionRepository(database);
      await database.writeMetadata(
        'calendar_visibility_v1',
        const CalendarVisibility(occasions: false).storageValue,
      );
      final annual = await SavePersonalOccasion(repository)(
        id: StableId.generate(),
        title: 'مریم',
        type: PersonalOccasionType.birthday,
        month: 12,
        day: 30,
        expectedRevision: 0,
      );
      await SavePersonalOccasion(repository)(
        id: annual.id,
        title: 'مریم تازه',
        description: 'دوست قدیمی',
        type: annual.type,
        month: 12,
        day: 30,
        expectedRevision: 1,
      );
      await SavePersonalOccasion(repository)(
        id: StableId.generate(),
        title: 'یک‌باره دور',
        type: PersonalOccasionType.wedding,
        month: 1,
        day: 1,
        originalYear: 1500,
        annual: false,
        expectedRevision: 0,
      );
      final removed = await SavePersonalOccasion(repository)(
        id: StableId.generate(),
        title: 'حذف‌شده',
        type: PersonalOccasionType.birthday,
        month: 1,
        day: 1,
        expectedRevision: 0,
      );
      await DeletePersonalOccasion(repository)(removed);
      await database.close();
      database = AppDatabase.forTesting(NativeDatabase(file));
      final before = await database
          .customSelect('SELECT * FROM schema_metadata ORDER BY key')
          .get();
      final reader = DriftSearchReader(database);
      for (var i = 0; i < 2; i++) {
        final documents = await reader.read();
        expect(
          documents.where((d) => d.target.kind == SearchKind.occasion),
          hasLength(2),
        );
        expect(searchDocuments(documents, 'تولد').single.title, 'مریم تازه');
        expect(
          searchDocuments(documents, 'دوست قدیمی').single.target.id,
          annual.id.value,
        );
        expect(
          searchDocuments(documents, 'ازدواج').single.title,
          'یک‌باره دور',
        );
        expect(searchDocuments(documents, 'حذف‌شده'), isEmpty);
      }
      final after = await database
          .customSelect('SELECT * FROM schema_metadata ORDER BY key')
          .get();
      expect(
        after.map((r) => r.data).toList(),
        before.map((r) => r.data).toList(),
      );
      expect(
        await DriftPersonalOccasionRepository(database)
            .list(includeDeleted: true),
        hasLength(3),
      );
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
