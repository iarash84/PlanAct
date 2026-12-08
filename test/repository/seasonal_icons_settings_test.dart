import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/app_settings.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/features/backup/data/sqlite_backup_snapshot.dart';
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:planact/features/seasonal_launcher/domain/seasonal_icons_preference.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  for (final enabled in [null, true, false]) {
    test(
      '$enabled survives cold reopen and strict backup validation',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'seasonal-icons-',
        );
        final file = File('${directory.path}/state.sqlite');
        var database = AppDatabase(NativeDatabase(file));
        try {
          final settings = AppSettings(database);
          expect(await settings.readSeasonalIconsEnabled(), isTrue);
          expect(
            await database.readMetadata(SeasonalIconsPreference.metadataKey),
            isNull,
          );
          if (enabled != null) {
            await settings.writeSeasonalIconsEnabled(enabled);
          }
          final version = database.schemaVersion;
          await database.close();
          database = AppDatabase(NativeDatabase(file));
          expect(
            await AppSettings(database).readSeasonalIconsEnabled(),
            enabled ?? true,
          );
          expect(
            await database.readMetadata(SeasonalIconsPreference.metadataKey),
            enabled?.toString(),
          );

          final backup = File('${directory.path}/backup.sqlite');
          final bytes = await sqliteBackupSnapshot(
            database: database,
            target: backup,
            redact: true,
          );
          await backup.writeAsBytes(bytes, flush: true);
          final sql = sqlite3.open(backup.path);
          final schema = SqliteBackupStorage.schema(sql);
          sql.close();
          final storage = SqliteBackupStorage(
            live: file,
            schemaVersion: version,
            expectedSchema: schema,
            snapshot: file.readAsBytes,
            closeLive: () async {},
          );
          storage.validateFile(backup);
          await storage.validatePayload(bytes);
          final restored = AppDatabase(NativeDatabase(backup));
          try {
            expect(
              await AppSettings(restored).readSeasonalIconsEnabled(),
              enabled ?? true,
            );
            expect(
              await restored.readMetadata(SeasonalIconsPreference.metadataKey),
              enabled?.toString(),
            );
          } finally {
            await restored.close();
          }
        } finally {
          await database.close();
          await directory.delete(recursive: true);
        }
      },
    );
  }

  for (final invalid in [
    '',
    'TRUE',
    'False',
    '1',
    '0',
    'null',
    ' true ',
    '{"enabled":true}',
  ]) {
    test(
      'invalid known preference $invalid is rejected live and in backup',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'seasonal-invalid-',
        );
        final file = File('${directory.path}/live.sqlite');
        final database = AppDatabase(NativeDatabase(file));
        try {
          final settings = AppSettings(database);
          await settings.writeSeasonalIconsEnabled(false);
          final backup = File('${directory.path}/invalid.sqlite');
          final bytes = await sqliteBackupSnapshot(
            database: database,
            target: backup,
            redact: true,
          );
          await backup.writeAsBytes(bytes, flush: true);
          final sql = sqlite3.open(backup.path);
          final schema = SqliteBackupStorage.schema(sql);
          sql.execute('UPDATE schema_metadata SET value = ? WHERE key = ?', [
            invalid,
            SeasonalIconsPreference.metadataKey,
          ]);
          sql.close();
          var closeCalls = 0;
          final storage = SqliteBackupStorage(
            live: file,
            schemaVersion: database.schemaVersion,
            expectedSchema: schema,
            snapshot: file.readAsBytes,
            closeLive: () async {
              closeCalls++;
            },
          );
          expect(
            () => storage.validateFile(backup),
            throwsA(isA<ValidationError>()),
          );
          await expectLater(
            storage.validatePayload(await backup.readAsBytes()),
            throwsA(isA<ValidationError>()),
          );
          expect(closeCalls, 0);
          expect(await settings.readSeasonalIconsEnabled(), isFalse);
          await database.writeMetadata(
            SeasonalIconsPreference.metadataKey,
            invalid,
          );
          await expectLater(
            settings.readSeasonalIconsEnabled(),
            throwsA(isA<ValidationError>()),
          );
          expect(
            await database.readMetadata(SeasonalIconsPreference.metadataKey),
            invalid,
          );
          // Explicit retry can repair invalid live metadata; reads never rewrite it.
          await settings.writeSeasonalIconsEnabled(true);
          expect(await settings.readSeasonalIconsEnabled(), isTrue);
        } finally {
          await database.close();
          await directory.delete(recursive: true);
        }
      },
    );
  }

  test('failed durable save propagates without changing prior choice', () async {
    final directory = await Directory.systemTemp.createTemp(
      'seasonal-failure-',
    );
    final database = AppDatabase(
      NativeDatabase(File('${directory.path}/live.sqlite')),
    );
    try {
      final settings = AppSettings(database);
      await settings.writeSeasonalIconsEnabled(false);
      await database.customStatement(
        "CREATE TRIGGER seasonal_test_failure BEFORE UPDATE ON schema_metadata "
        "WHEN NEW.key = '${SeasonalIconsPreference.metadataKey}' "
        "BEGIN SELECT RAISE(ABORT, 'injected failure'); END",
      );
      await expectLater(
        settings.writeSeasonalIconsEnabled(true),
        throwsA(anything),
      );
      expect(await settings.readSeasonalIconsEnabled(), isFalse);
      await database.customStatement('DROP TRIGGER seasonal_test_failure');
      await settings.writeSeasonalIconsEnabled(true);
      expect(await settings.readSeasonalIconsEnabled(), isTrue);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
