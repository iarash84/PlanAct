import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:planact/features/classification/application/primary_report_tag_repository.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/data/drift_primary_report_tag_repository.dart';
import 'package:planact/features/classification/data/drift_tag_repository.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  late Directory directory;
  late File file;
  late AppDatabase database;
  late DriftFinanceRepository finance;
  late FinanceUseCases commands;
  late DriftTagRepository tags;
  late DriftPrimaryReportTagRepository primary;
  late FinancialAccount account;

  Future<void> open() async {
    database = AppDatabase.forTesting(NativeDatabase(file));
    finance = DriftFinanceRepository(database);
    commands = FinanceUseCases(finance);
    tags = DriftTagRepository(database);
    primary = DriftPrimaryReportTagRepository(database);
  }

  Future<AccountEntry> record() => commands.record(
    account: account,
    type: AccountEntryType.expense,
    amount: const Money(minorUnits: 100, currency: 'IRR'),
    occurredAt: DateTime.utc(2026, 12),
    tags: {'one', 'two'},
    category: 'legacy',
  );
  Future<PrimaryReportTagState> state(AccountEntry entry) async =>
      (await primary.loadMany([entry.id.value]))[entry.id.value]!;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('primary-report-tag-');
    file = File('${directory.path}/data.sqlite');
    await open();
    account = FinancialAccount(
      id: StableId.generate(),
      name: 'wallet',
      currency: 'IRR',
      type: FinancialAccountType.cash,
    );
    await commands.createAccount(account);
  });
  test('atomic creation selects existing stable ID and preserves supplemental tags', () async {
    final chosen = await tags.getOrCreate('chosen');
    final entry = AccountEntry(
      id: StableId.generate(),
      accountId: account.id,
      type: AccountEntryType.income,
      amount: const Money(minorUnits: 300, currency: 'IRR'),
      occurredAt: DateTime.utc(2026, 12),
    );
    await finance.createTaggedEntryWithPrimary(entry, {
      'supplemental',
    }, primaryReportTagId: chosen.id);
    expect((await state(entry)).tagId, chosen.id);
    expect(
      (await tags.tagsFor(entry.id.value, TaggableType.accountEntry)).length,
      2,
    );
    final rejected = AccountEntry(
      id: StableId.generate(),
      accountId: account.id,
      type: AccountEntryType.expense,
      amount: const Money(minorUnits: 200, currency: 'IRR'),
      occurredAt: DateTime.utc(2026, 12),
    );
    await expectLater(
      finance.createTaggedEntryWithPrimary(rejected, {
        'must roll back',
      }, primaryReportTagId: StableId.generate()),
      throwsA(anything),
    );
    expect((await finance.listEntries()).length, 1);
    expect(
      (await tags.list()).any((t) => t.label == 'must roll back'),
      isFalse,
    );
  });

  test(
    'schema 21 upgrades without inferring primary from direct memberships',
    () async {
      final entry = await record();
      await database.close();
      final raw = sqlite.sqlite3.open(file.path);
      final triggers = raw.select(
        "SELECT name FROM sqlite_master WHERE type='trigger' AND name LIKE 'primary_report_tag_%'",
      );
      for (final row in triggers) {
        raw.execute('DROP TRIGGER ${row['name']}');
      }
      raw.execute('DROP TABLE primary_report_tags');
      raw.execute('DROP TABLE primary_report_tag_history');
      for (final name in [
        'writer_version_no_insert',
        'writer_version_no_update',
        'writer_version_no_delete',
      ]) {
        raw.execute('DROP TRIGGER $name');
      }
      for (final ddl in AppDatabase.writerGuardSql) {
        raw.execute(ddl.replaceAll("'22'", "'21'"));
      }
      raw.execute('PRAGMA user_version=21');
      raw.execute(
        "UPDATE schema_metadata SET value='21' WHERE key='schema_version'",
      );
      raw.close();
      await open();
      expect(await database.readMetadata('schema_version'), '22');
      expect((await state(entry)).revision, 0);
      expect((await state(entry)).tagId, isNull);
      expect(
        (await tags.tagsFor(entry.id.value, TaggableType.accountEntry)).length,
        2,
      );
      await expectLater(
        database.customStatement(
          "UPDATE schema_metadata SET value='21' WHERE key='schema_version'",
        ),
        throwsA(anything),
      );
    },
  );

  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });

  test('explicit selection, no inference, supplemental preservation, ABA conflicts and cold reopen', () async {
    final entry = await record();
    final original = await state(entry);
    expect(original.tagId, isNull);
    expect(original.revision, 0);
    final direct = await tags.tagsFor(
      entry.id.value,
      TaggableType.accountEntry,
    );
    final first = direct.first;
    final selected = await primary.setPrimary(expected: original, tagId: first);
    expect(
      (await primary.setPrimary(expected: selected, tagId: first)).revision,
      1,
    );
    final clear = await primary.setPrimary(expected: selected, tagId: null);
    expect(clear.revision, 2);
    await expectLater(
      primary.setPrimary(expected: original, tagId: first),
      throwsA(isA<PrimaryReportTagConflict>()),
    );
    final external = await tags.getOrCreate('not direct');
    await expectLater(
      primary.setPrimary(expected: clear, tagId: external.id),
      throwsA(anything),
    );
    final finalState = await primary.setPrimary(expected: clear, tagId: first);
    expect(
      await tags.tagsFor(entry.id.value, TaggableType.accountEntry),
      direct,
    );
    await database.close();
    await open();
    expect((await state(entry)).tagId, finalState.tagId);
    expect((await state(entry)).revision, 3);
    expect(
      (await database
              .customSelect('SELECT * FROM primary_report_tag_history')
              .get())
          .length,
      3,
    );
    expect((await finance.listEntries()).single.category, 'legacy');
  });

  test('ordinary membership edits cannot erase primary designation', () async {
    final entry = await record();
    final all = await tags.list();
    final selected = await primary.setPrimary(
      expected: await state(entry),
      tagId: all.first.id,
    );
    await expectLater(
      tags.detach(
        recordId: entry.id.value,
        tag: all.first,
        type: TaggableType.accountEntry,
      ),
      throwsA(isA<ValidationError>()),
    );
    await expectLater(
      tags.remove(all.first.id),
      throwsA(isA<ValidationError>()),
    );
    expect((await state(entry)).tagId, selected.tagId);
    expect((await state(entry)).revision, selected.revision);
    expect(
      await tags.tagsFor(entry.id.value, TaggableType.accountEntry),
      all.map((tag) => tag.id).toSet(),
    );
    final extra = await tags.getOrCreate('extra');
    await tags.attach(
      recordId: entry.id.value,
      tag: extra,
      type: TaggableType.accountEntry,
    );
    await tags.detach(
      recordId: entry.id.value,
      tag: all.last,
      type: TaggableType.accountEntry,
    );
    await database.close();
    await open();
    expect((await state(entry)).tagId, selected.tagId);
    expect((await state(entry)).revision, selected.revision);
    expect(await tags.tagsFor(entry.id.value, TaggableType.accountEntry), {
      all.first.id,
      extra.id,
    });
  });

  test(
    'schema membership trigger retains history and rejects stale edits',
    () async {
      final entry = await record();
      final all = await tags.list();
      final selected = await primary.setPrimary(
        expected: await state(entry),
        tagId: all.first.id,
      );
      await database.customStatement(
        'DELETE FROM account_entry_tags WHERE account_entry_id = ? AND tag_id = ?',
        [entry.id.value, all.first.id.value],
      );
      expect((await state(entry)).tagId, isNull);
      expect((await state(entry)).revision, 2);
      await expectLater(
        primary.setPrimary(expected: selected, tagId: null),
        throwsA(isA<PrimaryReportTagConflict>()),
      );
      await primary.setPrimary(
        expected: await state(entry),
        tagId: all.last.id,
      );
      await database.customStatement(
        'DELETE FROM account_entry_tags WHERE account_entry_id = ? AND tag_id = ?',
        [entry.id.value, all.last.id.value],
      );
      await tags.remove(all.last.id);
      expect((await state(entry)).revision, 4);
      expect((await state(entry)).tagId, isNull);
      expect(
        (await database
                .customSelect('SELECT * FROM primary_report_tag_history')
                .get())
            .length,
        4,
      );
      await expectLater(
        database.customStatement('DELETE FROM primary_report_tag_history'),
        throwsA(anything),
      );
    },
  );

  test('correction copies fresh primary and direct memberships atomically; failure rolls back', () async {
    final original = await record();
    final all = await tags.tagsFor(
      original.id.value,
      TaggableType.accountEntry,
    );
    await primary.setPrimary(expected: await state(original), tagId: all.last);
    Future<AccountEntry> correct() => commands.correctEntry(
      original: original,
      account: account,
      type: AccountEntryType.expense,
      amount: const Money(minorUnits: 200, currency: 'IRR'),
      occurredAt: original.occurredAt,
      note: null,
    );
    await database.customStatement(
      "CREATE TRIGGER fail_primary BEFORE INSERT ON primary_report_tag_history WHEN NEW.reason = 'correction' BEGIN SELECT RAISE(ABORT, 'injected'); END",
    );
    await expectLater(correct(), throwsA(anything));
    expect((await finance.listEntries()).length, 1);
    await database.customStatement('DROP TRIGGER fail_primary');
    final replacement = await correct();
    expect((await state(replacement)).tagId, all.last);
    expect((await state(original)).tagId, all.last);
    expect(
      await tags.tagsFor(replacement.id.value, TaggableType.accountEntry),
      all,
    );
    await expectLater(
      primary.setPrimary(expected: await state(original), tagId: null),
      throwsA(anything),
    );
  });

  test('strict backup validates heads/history, preserves deleted tag IDs and rejects tampering', () async {
    final entry = await record();
    final tag = (await tags.list()).first;
    await primary.setPrimary(expected: await state(entry), tagId: tag.id);
    await primary.setPrimary(expected: await state(entry), tagId: null);
    await tags.remove(tag.id);
    await database.close();
    final raw = sqlite.sqlite3.open(file.path);
    final schema = SqliteBackupStorage.schema(raw);
    raw.close();
    final storage = SqliteBackupStorage(
      live: file,
      schemaVersion: 22,
      expectedSchema: schema,
      snapshot: () async => Uint8List.fromList(await file.readAsBytes()),
      closeLive: () async {},
    );
    storage.validateFile(file);
    final bad = sqlite.sqlite3.open(file.path);
    bad.execute('DROP TRIGGER primary_report_tag_head_update');
    bad.execute('UPDATE primary_report_tags SET revision = 99');
    // Restore exact DDL, so rejection tests content, not only schema matching.
    final declaration = schema
        .singleWhere(
          (s) => s.startsWith('trigger|primary_report_tag_head_update|'),
        )
        .split('|')
        .skip(3)
        .join('|');
    bad.execute(declaration);
    bad.close();
    expect(() => storage.validateFile(file), throwsA(anything));
    await open();
  });
}
