import 'package:drift/drift.dart';
import 'package:planact/core/application/command_gate.dart';
import 'package:planact/core/database/app_database.dart' as db;
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/features/personal_occasions/application/personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/data/personal_occasion_metadata.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';

final class DriftPersonalOccasionRepository
    implements PersonalOccasionRepository, CommandGateProvider {
  DriftPersonalOccasionRepository(this.database);
  final db.AppDatabase database;
  @override
  CommandGate? get commandGate => CommandGate.forOwner(database);

  Future<Map<String, String>> _metadata() async => {
    for (final row
        in await (database.select(database.schemaMetadata)..where(
              (t) =>
                  t.key.isBiggerOrEqualValue(
                    PersonalOccasionMetadata.namespace,
                  ) &
                  t.key.isSmallerThanValue('personal_occasion`'),
            ))
            .get())
      row.key: row.value,
  };

  @override
  Future<List<PersonalOccasion>> list({bool includeDeleted = false}) =>
      CommandGate.runFor(this, () async {
        final metadata = await _metadata();
        PersonalOccasionMetadata.validate(metadata);
        return [
            for (final entry in metadata.entries)
              if (entry.key.startsWith(PersonalOccasionMetadata.headPrefix))
                PersonalOccasionMetadata.decode(entry.value),
          ].where((value) => includeDeleted || !value.deleted).toList()
          ..sort((a, b) => a.id.value.compareTo(b.id.value));
      });

  @override
  Future<List<PersonalOccasionOccurrence>> loadRange(
    LocalDate start,
    LocalDate endExclusive,
  ) => CommandGate.runFor(
    this,
    () async => projectPersonalOccasions(await list(), start, endExclusive),
  );

  @override
  Future<void> save(
    PersonalOccasion occasion, {
    required int expectedRevision,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      // Writer admission precedes every decision read, across repository owners.
      await database.customStatement(
        'UPDATE schema_metadata SET value = value WHERE key = ?',
        ['schema_version'],
      );
      final metadata = await _metadata();
      PersonalOccasionMetadata.validate(metadata);
      final key = '${PersonalOccasionMetadata.headPrefix}${occasion.id.value}';
      final raw = metadata[key];
      final previous = raw == null
          ? null
          : PersonalOccasionMetadata.decode(raw);
      if (expectedRevision < 0 ||
          (previous?.revision ?? 0) != expectedRevision ||
          occasion.revision != expectedRevision + 1 ||
          previous?.deleted == true) {
        throw const StalePersonalOccasion();
      }
      if (occasion.deleted &&
          (previous == null ||
              PersonalOccasionMetadata.encode(occasion) !=
                  PersonalOccasionMetadata.encode(previous.tombstone()))) {
        throw const ValidationError('Invalid occasion deletion');
      }
      final encoded = PersonalOccasionMetadata.encode(occasion);
      final historyKey =
          '${PersonalOccasionMetadata.historyPrefix}'
          '${occasion.id.value}:${occasion.revision}';
      PersonalOccasionMetadata.validate({
        ...metadata,
        key: encoded,
        historyKey: encoded,
      });
      await database
          .into(database.schemaMetadata)
          .insert(
            db.SchemaMetadataCompanion.insert(key: historyKey, value: encoded),
          );
      await database.writeMetadata(key, encoded);
    }),
  );
}
