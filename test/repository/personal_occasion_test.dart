import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/application/command_gate.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/backup/application/backup_service.dart';
import 'package:planact/features/backup/data/secure_backup_keys.dart';
import 'package:planact/features/backup/domain/backup_encryption.dart';
import 'package:planact/features/backup/domain/backup_package.dart';
import 'package:planact/features/backup/data/sqlite_backup_snapshot.dart';
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:planact/features/personal_occasions/application/personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/data/drift_personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/data/personal_occasion_metadata.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sqlite_backup_restore_test.dart' show Keys, Rebuild;

LocalDate civil(int year, int month, int day) {
  final g = Jalali(year, month, day).toGregorian();
  return LocalDate(g.year, g.month, g.day);
}

PersonalOccasion occasion({
  StableId? id,
  int? year,
  bool annual = true,
  int month = 12,
  int day = 30,
  int revision = 1,
  String title = 'تولد',
}) => PersonalOccasion(
  id: id ?? StableId.generate(),
  title: title,
  type: PersonalOccasionType.birthday,
  month: month,
  day: day,
  originalYear: year,
  annual: annual,
  revision: revision,
);

void main() {
  test(
    'encrypted backup restore retains unknown year, tombstone and full history',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'occasion-encrypted-',
      );
      final live = File('${directory.path}/live.sqlite');
      var database = AppDatabase.forTesting(NativeDatabase(live));
      try {
        final repository = DriftPersonalOccasionRepository(database);
        final first = occasion();
        await repository.save(first, expectedRevision: 0);
        await DeletePersonalOccasion(repository)(first);
        await repository.save(occasion(), expectedRevision: 0);
        final expected = {
          for (final row
              in await database.select(database.schemaMetadata).get())
            row.key: row.value,
        };
        final bytes = await sqliteBackupSnapshot(
          database: database,
          target: File('${directory.path}/temporary.sqlite'),
          redact: true,
        );
        await database.close();
        final sql = sqlite3.open(live.path);
        final schema = SqliteBackupStorage.schema(sql);
        sql.close();
        final storage = SqliteBackupStorage(
          live: live,
          schemaVersion: 22,
          expectedSchema: schema,
          snapshot: live.readAsBytes,
          closeLive: () async {},
        );
        final service = BackupService(
          storage: storage,
          validator: BackupValidator(currentSchemaVersion: 22),
          rebuildHook: Rebuild(),
          keyStorage: Keys(),
          encryptor: AesGcmBackupEncryptor(),
          nonceGenerator: SecureBackupNonce(),
        );
        final package = await service.create(
          payload: bytes,
          appVersion: 'test',
          createdAt: DateTime.utc(2026, 12, 12),
        );
        final mutate = sqlite3.open(live.path);
        mutate.execute(
          "DELETE FROM schema_metadata WHERE key LIKE 'personal_occasion_%'",
        );
        mutate.close();
        await service.restore(BackupPackage.decode(package.encode()));
        database = AppDatabase.forTesting(NativeDatabase(live));
        expect({
          for (final row
              in await database.select(database.schemaMetadata).get())
            row.key: row.value,
        }, expected);
        final restored = DriftPersonalOccasionRepository(database);
        expect((await restored.list()).single.originalYear, isNull);
        expect(
          (await restored.list(includeDeleted: true)).where((e) => e.deleted),
          hasLength(1),
        );
        storage.validateFile(live);
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );
  test(
    'explicit Jalali anchors, unknown year, one-time and original lower bound',
    () {
      expect(() => occasion(title: ' '), throwsA(isA<ValidationError>()));
      expect(
        () => occasion(month: 7, day: 31),
        throwsA(isA<ValidationError>()),
      );
      expect(() => occasion(year: 1404), throwsA(isA<ValidationError>()));
      expect(() => occasion(annual: false), throwsA(isA<ValidationError>()));
      expect(() => occasion(year: 999999), throwsA(isA<ValidationError>()));
      final unknown = occasion();
      expect(unknown.originalYear, isNull);
      expect(unknown.annual, isTrue);
      final projected = projectPersonalOccasions(
        [unknown],
        civil(1403, 1, 1),
        civil(1406, 1, 1),
      );
      expect(projected.map((e) => e.date), [
        civil(1403, 12, 30),
        civil(1404, 12, 29),
        civil(1405, 12, 29),
      ]);
      expect(unknown.day, 30);
      final known = occasion(year: 1403);
      expect(
        projectPersonalOccasions(
          [known],
          civil(1400, 1, 1),
          civil(1403, 12, 30),
        ),
        isEmpty,
      );
      expect(
        projectPersonalOccasions(
          [known],
          civil(1403, 12, 30),
          civil(1404, 1, 1),
        ),
        hasLength(1),
      );
      expect(
        projectPersonalOccasions(
          [occasion(year: 1403, annual: false)],
          civil(1400, 1, 1),
          civil(1406, 1, 1),
        ),
        hasLength(1),
      );
      expect(
        projectPersonalOccasions(
          [unknown],
          civil(1403, 1, 1),
          civil(1403, 1, 1),
        ),
        isEmpty,
      );
      expect(
        () => projectPersonalOccasions(
          [unknown],
          civil(1404, 1, 1),
          civil(1403, 1, 1),
        ),
        throwsA(isA<ValidationError>()),
      );
      expect(
        projectPersonalOccasions(
          [unknown.tombstone()],
          civil(1403, 1, 1),
          civil(1406, 1, 1),
        ),
        isEmpty,
      );
      expect(PersonalOccasionType.values, hasLength(5));
    },
  );

  test(
    'strict shared codec rejects malformed fields and incoherent histories',
    () {
      final first = occasion();
      final raw = PersonalOccasionMetadata.encode(first);
      final head = '${PersonalOccasionMetadata.headPrefix}${first.id.value}';
      final history =
          '${PersonalOccasionMetadata.historyPrefix}${first.id.value}:1';
      final valid = {head: raw, history: raw};
      PersonalOccasionMetadata.validate(valid);
      PersonalOccasionMetadata.validate({});
      for (final change in <String, Object?>{
        'version': 1.0,
        'annual': 1,
        'deleted': 'false',
        'originalYear': 1403.0,
        'revision': 1.0,
        'month': 12.0,
        'day': 0,
        'title': ' padded ',
        'id': 'invalid',
        'type': 'invalid',
        'description': null,
      }.entries) {
        final value = jsonDecode(raw) as Map<String, dynamic>;
        value[change.key] = change.value;
        expect(
          () => PersonalOccasionMetadata.decode(jsonEncode(value)),
          throwsA(isA<ValidationError>()),
          reason: change.key,
        );
      }
      for (final corrupt in [
        {head: raw},
        {history: raw},
        {...valid, 'personal_occasion_head_v2:x': raw},
        {...valid, '$history-extra': raw},
        {
          ...valid,
          head: PersonalOccasionMetadata.encode(
            occasion(id: first.id, revision: 2),
          ),
        },
        {
          ...valid,
          '${PersonalOccasionMetadata.historyPrefix}${first.id.value}:3':
              PersonalOccasionMetadata.encode(
                occasion(id: first.id, revision: 3),
              ),
        },
      ]) {
        expect(
          () => PersonalOccasionMetadata.validate(corrupt),
          throwsA(isA<ValidationError>()),
        );
      }
      final deleted = first.tombstone();
      final deletedRaw = PersonalOccasionMetadata.encode(deleted);
      final chain = {
        ...valid,
        head: deletedRaw,
        '${PersonalOccasionMetadata.historyPrefix}${first.id.value}:2':
            deletedRaw,
      };
      PersonalOccasionMetadata.validate(chain);
      final resurrected = occasion(id: first.id, revision: 3);
      expect(
        () => PersonalOccasionMetadata.validate({
          ...chain,
          head: PersonalOccasionMetadata.encode(resurrected),
          '${PersonalOccasionMetadata.historyPrefix}${first.id.value}:3':
              PersonalOccasionMetadata.encode(resurrected),
        }),
        throwsA(isA<ValidationError>()),
      );
    },
  );

  test('SQLite revision competition, atomic failure, tombstone, cold reopen and gate', () async {
    final directory = await Directory.systemTemp.createTemp('occasion-');
    final file = File('${directory.path}/live.sqlite');
    var database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      var repository = DriftPersonalOccasionRepository(database);
      final first = await SavePersonalOccasion(repository)(
        id: StableId.generate(),
        title: 'تولد',
        type: PersonalOccasionType.birthday,
        month: 12,
        day: 30,
        expectedRevision: 0,
      );
      final next = occasion(id: first.id, revision: 2, title: 'تازه');
      final competing = DriftPersonalOccasionRepository(database);
      final results = await Future.wait([
        repository
            .save(next, expectedRevision: 1)
            .then((_) => true, onError: (_) => false),
        competing
            .save(next, expectedRevision: 1)
            .then((_) => true, onError: (_) => false),
      ]);
      expect(results.where((e) => e), hasLength(1));
      await expectLater(
        DeletePersonalOccasion(repository)(first),
        throwsA(isA<StalePersonalOccasion>()),
      );
      await database.customStatement(
        "CREATE TEMP TRIGGER fail_occasion BEFORE UPDATE ON schema_metadata WHEN NEW.key LIKE 'personal_occasion_head_v1:%' BEGIN SELECT RAISE(ABORT, 'injected'); END",
      );
      await expectLater(
        DeletePersonalOccasion(repository)(next),
        throwsA(anything),
      );
      expect(
        await database.readMetadata(
          '${PersonalOccasionMetadata.historyPrefix}${first.id.value}:3',
        ),
        isNull,
      );
      expect((await repository.list()).single.revision, 2);
      await database.customStatement('DROP TRIGGER fail_occasion');
      await DeletePersonalOccasion(repository)(next);
      expect(await repository.list(), isEmpty);
      await expectLater(
        repository.save(
          occasion(id: first.id, revision: 4),
          expectedRevision: 3,
        ),
        throwsA(isA<StalePersonalOccasion>()),
      );
      await database.close();
      database = AppDatabase.forTesting(NativeDatabase(file));
      repository = DriftPersonalOccasionRepository(database);
      expect(await repository.list(), isEmpty);
      final retained = (await repository.list(includeDeleted: true)).single;
      expect(retained.deleted, isTrue);
      expect(retained.revision, 3);
      expect(retained.originalYear, isNull);
      expect(
        await repository.loadRange(civil(1403, 1, 1), civil(1406, 1, 1)),
        isEmpty,
      );
      final firstRaw = await database.readMetadata(
        '${PersonalOccasionMetadata.historyPrefix}${first.id.value}:1',
      );
      expect(PersonalOccasionMetadata.decode(firstRaw!).title, first.title);
      for (final table in [
        'commitments',
        'occurrences',
        'reminder_rules',
        'reminder_instances',
        'account_entries',
        'entitlement_ledger_entries',
      ]) {
        expect(
          (await database
                  .customSelect('SELECT COUNT(*) AS n FROM $table')
                  .getSingle())
              .read<int>('n'),
          0,
        );
      }
      final gate = CommandGate();
      CommandGate.bind(database, gate);
      await gate.retire();
      await expectLater(
        repository.list(),
        throwsA(isA<StaleApplicationCommand>()),
      );
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test('real redacted snapshot preserves all heads/history; strict backup rejects tampering', () async {
    final directory = await Directory.systemTemp.createTemp('occasion-backup-');
    final live = File('${directory.path}/live.sqlite');
    final snapshot = File('${directory.path}/snapshot.sqlite');
    final database = AppDatabase.forTesting(NativeDatabase(live));
    try {
      final repository = DriftPersonalOccasionRepository(database);
      final first = occasion();
      await repository.save(first, expectedRevision: 0);
      await DeletePersonalOccasion(repository)(first);
      final active = occasion(year: 1403, annual: false);
      await repository.save(active, expectedRevision: 0);
      final before = {
        for (final row in await database.select(database.schemaMetadata).get())
          row.key: row.value,
      };
      final bytes = await sqliteBackupSnapshot(
        database: database,
        target: snapshot,
        redact: true,
      );
      await snapshot.writeAsBytes(bytes, flush: true);
      final sql = sqlite3.open(snapshot.path);
      final schema = SqliteBackupStorage.schema(sql);
      final storage = SqliteBackupStorage(
        live: live,
        schemaVersion: 22,
        expectedSchema: schema,
        snapshot: live.readAsBytes,
        closeLive: () async {},
      );
      try {
        storage.validateFile(snapshot);
        final after = {
          for (final row in sql.select(
            "SELECT key,value FROM schema_metadata WHERE key LIKE 'personal_occasion_%'",
          ))
            row['key']: row['value'],
        };
        expect(after, {
          for (final e in before.entries)
            if (e.key.startsWith(PersonalOccasionMetadata.namespace))
              e.key: e.value,
        });
        final restored = AppDatabase.forTesting(NativeDatabase(snapshot));
        try {
          final reader = DriftPersonalOccasionRepository(restored);
          expect(await reader.list(includeDeleted: true), hasLength(2));
          expect(
            (await reader.loadRange(
              civil(1403, 1, 1),
              civil(1404, 1, 1),
            )).single.occasion.id,
            active.id,
          );
        } finally {
          await restored.close();
        }
        final key =
            '${PersonalOccasionMetadata.historyPrefix}${first.id.value}:1';
        sql.execute('DELETE FROM schema_metadata WHERE key = ?', [key]);
        expect(
          () => storage.validateFile(snapshot),
          throwsA(isA<ValidationError>()),
        );
        sql.execute('INSERT INTO schema_metadata(key,value) VALUES (?,?)', [
          key,
          before[key],
        ]);
        sql.execute('UPDATE schema_metadata SET value = ? WHERE key = ?', [
          '{}',
          key,
        ]);
        expect(
          () => storage.validateFile(snapshot),
          throwsA(isA<ValidationError>()),
        );
      } finally {
        sql.close();
      }
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
