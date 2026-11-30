import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../fixtures/previous_writer/app_database.dart' as previous;
import 'sms_transfer_pair_test.dart' show stagePair;
import 'sqlite_backup_schema_compatibility_test.dart'
    show fixtures, createHistorical;

void main() {
  late Directory directory;
  late File file;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('writer-boundary-');
    file = File('${directory.path}/planact.sqlite');
  });
  tearDown(() async => directory.delete(recursive: true));

  test(
    'old writer rejection preserves paired money and replay evidence',
    () async {
      final current = AppDatabase(NativeDatabase(file));
      final request = await stagePair(current);
      await DriftInboxRepository(current).confirmTransferPair(request);
      await current.close();
      final before = await file.readAsBytes();
      final old = previous.AppDatabase(NativeDatabase(file));
      await expectLater(old.customSelect('SELECT 1').get(), throwsA(anything));
      await old.close();
      expect(await file.readAsBytes(), before);
      final reopened = AppDatabase(NativeDatabase(file));
      await DriftInboxRepository(reopened).confirmTransferPair(request);
      expect(
        await DriftFinanceRepository(reopened).listEntries(),
        hasLength(2),
      );
      expect(await BankBalanceStore(reopened).observations(), hasLength(2));
      expect(
        await DriftInboxRepository(reopened).listSuggestions(),
        hasLength(2),
      );
      await reopened.close();
    },
  );

  test(
    'backup preserves guards in fresh and trusted migrated layouts',
    () async {
      final current = AppDatabase(NativeDatabase(file));
      await current.customSelect('SELECT 1').get();
      await current.close();
      final raw = sqlite.sqlite3.open(file.path);
      final expected = SqliteBackupStorage.schema(raw);
      raw.close();
      final storage = SqliteBackupStorage(
        live: file,
        schemaVersion: 21,
        expectedSchema: expected,
        snapshot: file.readAsBytes,
        closeLive: () async {},
      );
      storage.validateFile(file);
      for (final fixture in fixtures) {
        final historical = File('${directory.path}/$fixture.sqlite');
        await createHistorical(historical, fixture);
        final migrated = AppDatabase(NativeDatabase(historical));
        expect(await migrated.readMetadata('schema_version'), '21');
        await migrated.close();
        storage.validateFile(historical);
        final stripped = sqlite.sqlite3.open(historical.path);
        stripped.execute('DROP TRIGGER writer_version_no_insert');
        stripped.close();
        expect(() => storage.validateFile(historical), throwsA(anything));
      }
      for (final name in [
        'writer_version_no_update',
        'writer_version_no_delete',
        'writer_version_no_insert',
      ]) {
        final candidate = File('${directory.path}/$name.sqlite');
        await file.copy(candidate.path);
        final stripped = sqlite.sqlite3.open(candidate.path);
        stripped.execute('DROP TRIGGER $name');
        stripped.close();
        expect(() => storage.validateFile(candidate), throwsA(anything));
      }
    },
  );

  test(
    'actual previous writer silently downgrades a version-only bump',
    () async {
      final old = previous.AppDatabase(NativeDatabase(file));
      await old.writeMetadata('retained', 'source-and-decisions');
      await old.close();
      final raw = sqlite.sqlite3.open(file.path);
      raw.execute('PRAGMA user_version = 21');
      raw.execute(
        "UPDATE schema_metadata SET value='21' WHERE key='schema_version'",
      );
      raw.close();
      final unaware = previous.AppDatabase(NativeDatabase(file));
      expect(await unaware.readMetadata('schema_version'), '20');
      await unaware.writeMetadata('unaware-write', 'admitted');
      await unaware.close();
      final check = sqlite.sqlite3.open(file.path);
      expect(check.userVersion, 20);
      check.close();
    },
  );

  test(
    'actual v20 fixture migrates without row loss; old writer rejected',
    () async {
      final old = previous.AppDatabase(NativeDatabase(file));
      await old.writeMetadata('retained', 'source-and-decisions');
      await old.customStatement(
        "INSERT INTO financial_accounts(id,name,currency,type,status,display_order) VALUES ('a','wallet','IRR',0,0,0)",
      );
      await old.customStatement(
        "INSERT INTO account_entries(id,account_id,type,minor_units,currency,occurred_at) VALUES ('e','a',0,12345,'IRR',0)",
      );
      await old.close();
      final current = AppDatabase(NativeDatabase(file));
      expect(await current.readMetadata('schema_version'), '21');
      expect(await current.readMetadata('retained'), 'source-and-decisions');
      expect(
        (await current.select(current.accountEntries).get()).single.minorUnits,
        12345,
      );
      await current.close();

      final before = await file.readAsBytes();
      final unaware = previous.AppDatabase(NativeDatabase(file));
      await expectLater(
        unaware.writeMetadata('unaware-write', 'must-not-exist'),
        throwsA(
          predicate(
            (e) => e.toString().contains('Unsupported database writer'),
          ),
        ),
      );
      await unaware.close();
      expect(await file.readAsBytes(), before);
      final reopened = AppDatabase(NativeDatabase(file));
      expect(await reopened.readMetadata('schema_version'), '21');
      expect(await reopened.readMetadata('unaware-write'), isNull);
      expect(await reopened.readMetadata('retained'), 'source-and-decisions');
      expect(
        (await reopened.select(reopened.accountEntries).get())
            .single
            .minorUnits,
        12345,
      );
      await reopened.close();
    },
  );

  test(
    'new writer rejects future version without lowering either version',
    () async {
      final current = AppDatabase(NativeDatabase(file));
      await current.customSelect('SELECT 1').get();
      await current.close();
      final raw = sqlite.sqlite3.open(file.path);
      raw.execute('PRAGMA user_version = 22');
      raw.close();
      final before = await file.readAsBytes();
      final future = AppDatabase(NativeDatabase(file));
      await expectLater(
        future.customSelect('SELECT 1').get(),
        throwsStateError,
      );
      await future.close();
      expect(await file.readAsBytes(), before);
    },
  );

  test(
    'guards reject replace, deletion and key renaming but allow admission',
    () async {
      final current = AppDatabase(NativeDatabase(file));
      await current.customSelect('SELECT 1').get();
      for (final statement in [
        "INSERT OR REPLACE INTO schema_metadata(key,value) VALUES ('schema_version','20')",
        "DELETE FROM schema_metadata WHERE key='schema_version'",
        "UPDATE schema_metadata SET key='removed' WHERE key='schema_version'",
      ]) {
        await expectLater(
          current.customStatement(statement),
          throwsA(isA<Exception>()),
        );
      }
      await current.customStatement(
        "UPDATE schema_metadata SET value=value WHERE key='schema_version'",
      );
      expect(await current.readMetadata('schema_version'), '21');
      await current.close();
    },
  );
}
