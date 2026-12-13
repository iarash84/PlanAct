import 'package:drift/drift.dart';
import 'package:planact/core/application/command_gate.dart';
import 'package:planact/core/database/app_database.dart' as db;
import 'package:planact/features/notes/application/calendar_note_repository.dart';
import 'package:planact/features/notes/data/calendar_note_metadata.dart';
import 'package:planact/features/notes/domain/calendar_note.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';

final class DriftCalendarNoteRepository
    implements CalendarNoteRepository, CommandGateProvider {
  DriftCalendarNoteRepository(this.database);
  final db.AppDatabase database;
  @override
  CommandGate? get commandGate => CommandGate.forOwner(database);

  Future<Map<String, String>> _metadata() async => {
    for (final row
        in await (database.select(database.schemaMetadata)..where(
              (t) =>
                  t.key.isBiggerOrEqualValue(CalendarNoteMetadata.namespace) &
                  t.key.isSmallerThanValue('calendar_note`'),
            ))
            .get())
      row.key: row.value,
  };

  @override
  Future<List<CalendarNote>> list() => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final metadata = await _metadata();
      CalendarNoteMetadata.validate(metadata);
      return [
          for (final entry in metadata.entries)
            if (entry.key.startsWith(CalendarNoteMetadata.headPrefix))
              CalendarNoteMetadata.decode(entry.value),
        ].where((note) => !note.deleted).toList()
        ..sort((a, b) => a.id.value.compareTo(b.id.value));
    }),
  );

  @override
  Future<List<CalendarNote>> loadRange(
    LocalDate start,
    LocalDate endExclusive,
  ) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final rows =
          await (database.select(database.schemaMetadata)
                ..where(
                  (t) =>
                      t.key.isBiggerOrEqualValue(
                        '${CalendarNoteMetadata.dayPrefix}${CalendarNoteMetadata.dateKey(start)}:',
                      ) &
                      t.key.isSmallerThanValue(
                        '${CalendarNoteMetadata.dayPrefix}${CalendarNoteMetadata.dateKey(endExclusive)}:',
                      ),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.key)]))
              .get();
      final notes = <CalendarNote>[];
      for (final row in rows) {
        final raw = await database.readMetadata(
          '${CalendarNoteMetadata.headPrefix}${row.value}',
        );
        if (raw == null) throw StateError('Missing calendar note head');
        final note = CalendarNoteMetadata.decode(raw);
        if (note.deleted ||
            CalendarNoteMetadata.index(note) != row.key ||
            note.id.value != row.value) {
          throw StateError('Invalid calendar note day index');
        }
        notes.add(note);
      }
      return notes;
    }),
  );

  @override
  Future<void> save(
    CalendarNote note, {
    required int expectedRevision,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      // Gate admission excludes backup; this write obtains SQLite serialization
      // before any decision reads, including across repository connections.
      await database.customStatement(
        'UPDATE schema_metadata SET value = value WHERE key = ?',
        ['schema_version'],
      );
      final metadata = await _metadata();
      CalendarNoteMetadata.validate(metadata);
      final key = '${CalendarNoteMetadata.headPrefix}${note.id.value}';
      final raw = metadata[key];
      final previous = raw == null ? null : CalendarNoteMetadata.decode(raw);
      if (previous?.deleted == true ||
          (previous == null && note.deleted) ||
          (previous?.revision ?? 0) != expectedRevision ||
          note.revision != expectedRevision + 1) {
        throw const StaleCalendarNote();
      }
      if (note.deleted &&
          CalendarNoteMetadata.encode(note) !=
              CalendarNoteMetadata.encode(previous!.tombstone())) {
        throw const StaleCalendarNote();
      }
      final encoded = CalendarNoteMetadata.encode(note);
      final historyKey =
          '${CalendarNoteMetadata.historyPrefix}${note.id.value}:${note.revision}';
      final next = {...metadata, key: encoded, historyKey: encoded};
      if (previous != null) next.remove(CalendarNoteMetadata.index(previous));
      if (!note.deleted) next[CalendarNoteMetadata.index(note)] = note.id.value;
      CalendarNoteMetadata.validate(next);
      // Plain insert prevents replacement of retained historical revisions.
      await database
          .into(database.schemaMetadata)
          .insert(
            db.SchemaMetadataCompanion.insert(key: historyKey, value: encoded),
          );
      if (previous != null) {
        await (database.delete(
              database.schemaMetadata,
            )..where((t) => t.key.equals(CalendarNoteMetadata.index(previous))))
            .go();
      }
      await database.writeMetadata(key, encoded);
      if (!note.deleted) {
        await database.writeMetadata(
          CalendarNoteMetadata.index(note),
          note.id.value,
        );
      }
    }),
  );
}
