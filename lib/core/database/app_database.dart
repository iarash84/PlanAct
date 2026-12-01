import 'package:planact/features/classification/data/primary_report_tag_schema.dart';
import 'package:drift/drift.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/classification/domain/tag.dart'
    show normalizeTagLabel, normalizeTagKey;

part 'app_database.g.dart';

class SchemaMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class Commitments extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get status => integer()();
  IntColumn get kind => integer().withDefault(const Constant(0))();
  IntColumn get priority => integer().withDefault(const Constant(1))();
  TextColumn get colorKey => text().nullable().customConstraint(
    "NULL CHECK (color_key IN ('teal','blue','indigo','violet','rose','amber','olive','cyan'))",
  )();
  TextColumn get description => text().nullable()();
  TextColumn get tags => text().withDefault(const Constant(''))();
  TextColumn get attachmentIds => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class CommitmentCycles extends Table {
  TextColumn get id => text()();
  TextColumn get commitmentId => text().references(Commitments, #id)();
  IntColumn get cycleType => integer()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get plannedEndDate => dateTime().nullable()();
  DateTimeColumn get actualEndDate => dateTime().nullable()();
  IntColumn get targetUnits => integer().nullable()();
  IntColumn get consumedUnits => integer()();
  IntColumn get completionRule => integer()();
  IntColumn get status => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ScheduleDefinitions extends Table {
  TextColumn get id => text()();
  TextColumn get cycleId => text().references(CommitmentCycles, #id)();
  IntColumn get mode => integer()();
  IntColumn get timeSemantics => integer()();
  TextColumn get startDate => text()();
  TextColumn get localTime => text().nullable()();
  TextColumn get timeZoneId => text().nullable()();
  DateTimeColumn get fixedInstant => dateTime().nullable()();
  TextColumn get recurrenceRule => text().nullable()();
  TextColumn get endDate => text().nullable()();
  IntColumn get occurrenceCount => integer().nullable()();
  IntColumn get version => integer()();
  TextColumn get effectiveFrom => text()();
  IntColumn get generationHorizonDays => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Occurrences extends Table {
  TextColumn get id => text()();
  TextColumn get cycleId => text().references(CommitmentCycles, #id)();
  TextColumn get scheduleDefinitionId =>
      text().references(ScheduleDefinitions, #id)();
  TextColumn get occurrenceKey => text()();
  IntColumn get timeSemantics => integer()();
  TextColumn get originalScheduledValue => text()();
  TextColumn get currentScheduledValue => text()();
  IntColumn get status => integer()();
  BoolColumn get isManualOverride => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {scheduleDefinitionId, occurrenceKey},
  ];
}

class EntitlementPlans extends Table {
  TextColumn get id => text()();
  TextColumn get cycleId => text().references(CommitmentCycles, #id)();
  IntColumn get totalUnits => integer()();
  IntColumn get unitType => integer()();
  DateTimeColumn get validFrom => dateTime()();
  DateTimeColumn get plannedExpiry => dateTime().nullable()();
  BoolColumn get autoExtend => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class EntitlementLedgerEntries extends Table {
  TextColumn get id => text()();
  TextColumn get planId => text().references(EntitlementPlans, #id)();
  IntColumn get type => integer()();
  IntColumn get units => integer()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get referenceId => text().nullable()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SessionPolicies extends Table {
  TextColumn get id => text()();
  TextColumn get cycleId => text().references(CommitmentCycles, #id)();
  BoolColumn get providerCancellationConsumes => boolean()();
  IntColumn get userCancellationNoticeHours => integer()();
  BoolColumn get lateCancellationConsumes => boolean()();
  BoolColumn get noShowConsumes => boolean()();
  IntColumn get freeAbsenceQuota => integer()();
  BoolColumn get holidayConsumes => boolean()();
  BoolColumn get makeupRequired => boolean()();
  BoolColumn get autoExtendUntilUnitsConsumed => boolean()();
  DateTimeColumn get maxExtensionDate => dateTime().nullable()();
  BoolColumn get partialUnitAllowed => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ReplacementOccurrences extends Table {
  TextColumn get id => text()();
  TextColumn get originalOccurrenceId => text()();
  TextColumn get parentReplacementId => text().nullable()();
  DateTimeColumn get scheduledAt => dateTime()();
  IntColumn get reason => integer()();
  IntColumn get status => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ReminderRules extends Table {
  TextColumn get id => text()();
  TextColumn get occurrenceId => text().references(Occurrences, #id)();
  IntColumn get anchor => integer()();
  IntColumn get offsetSeconds => integer()();
  DateTimeColumn get absoluteAt => dateTime().nullable()();
  TextColumn get title => text().nullable()();
  TextColumn get body => text().nullable()();
  BoolColumn get enabled => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ReminderInstances extends Table {
  TextColumn get id => text()();
  TextColumn get ruleId => text().references(ReminderRules, #id)();
  TextColumn get occurrenceId => text().references(Occurrences, #id)();
  DateTimeColumn get scheduledAt => dateTime()();
  IntColumn get status => integer()();
  DateTimeColumn get snoozedUntil => dateTime().nullable()();
  TextColumn get platformNotificationId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {ruleId, occurrenceId, scheduledAt},
  ];
}

class Actuals extends Table {
  TextColumn get id => text()();
  TextColumn get occurrenceId => text().references(Occurrences, #id)();
  IntColumn get outcome => integer()();
  DateTimeColumn get recordedAt => dateTime()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Evidences extends Table {
  TextColumn get id => text()();
  TextColumn get actualId => text().references(Actuals, #id)();
  IntColumn get type => integer()();
  TextColumn get value => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class FinancialAccounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get currency => text()();
  IntColumn get type => integer()();
  TextColumn get bankCode => text().nullable()();
  IntColumn get status => integer()();
  IntColumn get displayOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class AccountEntries extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text().references(FinancialAccounts, #id)();
  IntColumn get type => integer()();
  IntColumn get minorUnits => integer()();
  TextColumn get currency => text()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get referenceId => text().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get category => text().nullable()();
  IntColumn get source => integer().withDefault(const Constant(0))();
  TextColumn get transferGroupId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class TransactionMatches extends Table {
  TextColumn get id => text()();
  TextColumn get transactionId => text().references(AccountEntries, #id)();
  IntColumn get minorUnits => integer()();
  TextColumn get currency => text()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get status => integer()();
  TextColumn get correctedMatchId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class MatchAllocations extends Table {
  TextColumn get id => text()();
  TextColumn get matchId => text().references(TransactionMatches, #id)();
  TextColumn get occurrenceId => text().references(Occurrences, #id)();
  IntColumn get minorUnits => integer()();
  TextColumn get currency => text()();
  IntColumn get type => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(
  name: 'relationship_reviews_transaction_revision',
  columns: {#transactionId, #revision},
  unique: true,
)
class RelationshipReviews extends Table {
  TextColumn get id => text()();
  TextColumn get transactionId => text().references(AccountEntries, #id)();
  // ignore: recursive_getters
  IntColumn get revision => integer().check(revision.isBiggerThanValue(0))();
  // ignore: recursive_getters
  IntColumn get decision => integer().check(decision.isBetweenValues(0, 1))();
  // ignore: recursive_getters
  IntColumn get minorUnits =>
      // ignore: recursive_getters
      integer().check(minorUnits.isBiggerThanValue(0))();
  TextColumn get currency => text()();
  TextColumn get allocationFingerprint => text()();
  TextColumn get allocationHistoryFingerprint => text()();
  // ignore: recursive_getters
  IntColumn get remainderMinorUnits => integer().check(
    // ignore: recursive_getters
    remainderMinorUnits.isBiggerThanValue(0) &
        // ignore: recursive_getters
        remainderMinorUnits.isSmallerOrEqual(minorUnits),
  )();
  DateTimeColumn get recordedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class FinancialExpectations extends Table {
  TextColumn get id => text()();
  TextColumn get occurrenceId => text().references(Occurrences, #id)();
  IntColumn get direction => integer()();
  IntColumn get minorUnits => integer()();
  TextColumn get currency => text().nullable()();
  TextColumn get accountId =>
      text().nullable().references(FinancialAccounts, #id)();
  IntColumn get status => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {occurrenceId},
  ];
}

class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get label => text()();
  TextColumn get normalizedLabel => text().unique()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class CommitmentTags extends Table {
  TextColumn get commitmentId => text().references(Commitments, #id)();
  TextColumn get tagId => text().references(Tags, #id)();
  DateTimeColumn get lastUsedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {commitmentId, tagId};
}

class AccountEntryTags extends Table {
  TextColumn get accountEntryId => text().references(AccountEntries, #id)();
  TextColumn get tagId => text().references(Tags, #id)();
  DateTimeColumn get lastUsedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {accountEntryId, tagId};
}

class StagedImports extends Table {
  TextColumn get id => text()();
  TextColumn get rawText => text()();
  TextColumn get fingerprint => text()();
  IntColumn get retentionStatus => integer().withDefault(const Constant(0))();
  DateTimeColumn get retentionUntil => dateTime().nullable()();
  DateTimeColumn get lastDecisionAt => dateTime().nullable()();
  IntColumn get source => integer()();
  TextColumn get sourceKey => text()();
  DateTimeColumn get importedAt => dateTime()();
  TextColumn get adapterVersion => text()();
  IntColumn get status => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class InboxSuggestions extends Table {
  TextColumn get id => text()();
  TextColumn get stagedImportId => text().references(StagedImports, #id)();
  TextColumn get draftId => text()();
  IntColumn get minorUnits => integer()();
  TextColumn get currency => text()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get type => text()();
  TextColumn get merchant => text().nullable()();
  TextColumn get reference => text().nullable()();
  IntColumn get status => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    SchemaMetadata,
    Commitments,
    CommitmentCycles,
    ScheduleDefinitions,
    Occurrences,
    EntitlementPlans,
    EntitlementLedgerEntries,
    SessionPolicies,
    ReplacementOccurrences,
    ReminderRules,
    ReminderInstances,
    Actuals,
    Evidences,
    FinancialAccounts,
    AccountEntries,
    TransactionMatches,
    MatchAllocations,
    RelationshipReviews,
    FinancialExpectations,
    Tags,
    CommitmentTags,
    AccountEntryTags,
    StagedImports,
    InboxSuggestions,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Test-only constructor. Production code must create one instance in its
  /// composition root and pass it to repositories.
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 22;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _createPrimaryReportTags();
      await _createReviewHistoryGuards();
      await _writeSchemaMetadata();
      await _createWriterGuards();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from > to) {
        throw StateError('Database downgrade is not supported');
      }
      if (from < 2) {
        await m.createTable(commitments);
        await m.createTable(commitmentCycles);
      }
      if (from < 3) {
        await m.createTable(scheduleDefinitions);
        await m.createTable(occurrences);
      }
      if (from < 4) {
        await m.createTable(entitlementPlans);
        await m.createTable(entitlementLedgerEntries);
        await m.createTable(sessionPolicies);
        await m.createTable(replacementOccurrences);
      }
      if (from < 5) {
        await m.createTable(reminderRules);
        await m.createTable(reminderInstances);
      }
      if (from < 6) {
        await customStatement(
          'ALTER TABLE commitments ADD COLUMN kind INTEGER NOT NULL DEFAULT 0',
        );
        await customStatement(
          'ALTER TABLE commitments ADD COLUMN priority INTEGER NOT NULL DEFAULT 1',
        );
        await customStatement(
          'ALTER TABLE commitments ADD COLUMN description TEXT',
        );
        await customStatement(
          "ALTER TABLE commitments ADD COLUMN tags TEXT NOT NULL DEFAULT ''",
        );
        await customStatement(
          "ALTER TABLE commitments ADD COLUMN attachment_ids TEXT NOT NULL DEFAULT ''",
        );
      }
      if (from < 7) {
        await m.createTable(actuals);
        await m.createTable(evidences);
      }
      if (from < 8) {
        await m.createTable(financialAccounts);
        await m.createTable(accountEntries);
      }
      if (from < 9) {
        await m.createTable(transactionMatches);
        await m.createTable(matchAllocations);
      }
      if (from < 10) {
        await m.createTable(stagedImports);
        await m.createTable(inboxSuggestions);
      }
      if (from < 11) {
        await m.createTable(financialExpectations);
      }
      if (from < 12) {
        await customStatement(
          'ALTER TABLE account_entries ADD COLUMN category TEXT',
        );
        await customStatement(
          'ALTER TABLE account_entries ADD COLUMN source INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (from < 13) {
        await customStatement(
          'ALTER TABLE staged_imports ADD COLUMN retention_status INTEGER NOT NULL DEFAULT 0',
        );
        await customStatement(
          'ALTER TABLE staged_imports ADD COLUMN retention_until INTEGER',
        );
        await customStatement(
          'ALTER TABLE staged_imports ADD COLUMN last_decision_at INTEGER',
        );
      }
      if (from < 14) {
        // These indexes make logical reminder identity and reconciliation child
        // replacement efficient. Existing rows are preserved; FK declarations
        // are enforced for databases created with the current schema.
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS reminder_instances_logical_identity '
          'ON reminder_instances(rule_id, occurrence_id, scheduled_at)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS match_allocations_match_id '
          'ON match_allocations(match_id)',
        );
      }
      // The schema-15 tag tables must be repaired for any database still at v15 or
      // older so the 15→16 upgrade does not silently skip a partially migrated tag
      // setup.
      if (from <= 15) {
        await customStatement(
          'CREATE TABLE IF NOT EXISTS tags ('
          'id TEXT NOT NULL PRIMARY KEY, '
          'label TEXT NOT NULL, '
          'normalized_label TEXT NOT NULL UNIQUE, '
          'created_at INTEGER NOT NULL)',
        );
        await customStatement(
          'CREATE TABLE IF NOT EXISTS commitment_tags ('
          'commitment_id TEXT NOT NULL REFERENCES commitments(id), '
          'tag_id TEXT NOT NULL REFERENCES tags(id), '
          'PRIMARY KEY (commitment_id, tag_id))',
        );
        await customStatement(
          'CREATE TABLE IF NOT EXISTS account_entry_tags ('
          'account_entry_id TEXT NOT NULL REFERENCES account_entries(id), '
          'tag_id TEXT NOT NULL REFERENCES tags(id), '
          'PRIMARY KEY (account_entry_id, tag_id))',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS tags_normalized_label ON tags(normalized_label)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS commitment_tags_tag_id ON commitment_tags(tag_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS account_entry_tags_tag_id ON account_entry_tags(tag_id)',
        );
        final legacyCommitments = await customSelect(
          'SELECT id, tags FROM commitments WHERE tags <> \'\'',
        ).get();
        for (final row in legacyCommitments) {
          final commitmentId = row.read<String>('id');
          final legacyTags = row.read<String>('tags').split('\\n');
          for (final label in legacyTags) {
            final normalized = normalizeTagLabel(label);
            if (normalized.isEmpty) continue;
            final key = normalizeTagKey(label);
            await customStatement(
              'INSERT OR IGNORE INTO tags(id, label, normalized_label, created_at) VALUES (?, ?, ?, ?)',
              [
                StableId.generate().value,
                normalized,
                key,
                DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000,
              ],
            );
            final stored = await customSelect(
              'SELECT id FROM tags WHERE normalized_label = ?',
              variables: [Variable.withString(key)],
            ).getSingle();
            await customStatement(
              'INSERT OR IGNORE INTO commitment_tags(commitment_id, tag_id) VALUES (?, ?)',
              [commitmentId, stored.read<String>('id')],
            );
          }
        }
      }
      if (from < 16) {
        await customStatement(
          'ALTER TABLE financial_accounts ADD COLUMN bank_code TEXT',
        );
      }
      if (from < 19) {
        await customStatement(
          'ALTER TABLE financial_accounts ADD COLUMN display_order INTEGER NOT NULL DEFAULT 0',
        );
        await customStatement(
          'UPDATE financial_accounts SET display_order = rowid - 1',
        );
      }
      if (from < 20) {
        if (!await _hasColumn('commitment_tags', 'last_used_at')) {
          await customStatement(
            'ALTER TABLE commitment_tags ADD COLUMN last_used_at INTEGER',
          );
        }
        if (!await _hasColumn('account_entry_tags', 'last_used_at')) {
          await customStatement(
            'ALTER TABLE account_entry_tags ADD COLUMN last_used_at INTEGER',
          );
        }
        await customStatement(
          'UPDATE commitment_tags SET last_used_at = '
          '(SELECT created_at FROM tags WHERE tags.id = commitment_tags.tag_id) '
          'WHERE last_used_at IS NULL',
        );
        await customStatement(
          'UPDATE account_entry_tags SET last_used_at = '
          '(SELECT created_at FROM tags WHERE tags.id = account_entry_tags.tag_id) '
          'WHERE last_used_at IS NULL',
        );
      }
      if (from < 17) {
        await m.createTable(relationshipReviews);
        await customStatement(
          'CREATE UNIQUE INDEX relationship_reviews_transaction_revision ON relationship_reviews(transaction_id, revision)',
        );
        await _createReviewHistoryGuards();
      }
      if (from < 18) {
        await m.addColumn(commitments, commitments.colorKey);
      }
      if (from < 22) {
        await _createPrimaryReportTags();
        for (final name in [
          'writer_version_no_update',
          'writer_version_no_delete',
          'writer_version_no_insert',
        ]) {
          await customStatement('DROP TRIGGER IF EXISTS $name');
        }
      }
      await _writeSchemaMetadata();
      await _createWriterGuards();
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _createPrimaryReportTags() async {
    for (final sql in PrimaryReportTagSchema.declarations) {
      await customStatement(sql);
    }
  }

  Future<void> _createWriterGuards() async {
    for (final sql in writerGuardSql) {
      await customStatement(sql);
    }
  }

  // Persisted guards execute even inside unaware previous binaries.
  static const writerGuardSql = [
    "CREATE TRIGGER writer_version_no_update BEFORE UPDATE ON schema_metadata WHEN OLD.key = 'schema_version' AND (NEW.key <> OLD.key OR NEW.value <> '22') BEGIN SELECT RAISE(ABORT, 'Unsupported database writer'); END",
    "CREATE TRIGGER writer_version_no_delete BEFORE DELETE ON schema_metadata WHEN OLD.key = 'schema_version' BEGIN SELECT RAISE(ABORT, 'Unsupported database writer'); END",
    "CREATE TRIGGER writer_version_no_insert BEFORE INSERT ON schema_metadata WHEN NEW.key = 'schema_version' AND NEW.value <> '22' BEGIN SELECT RAISE(ABORT, 'Unsupported database writer'); END",
  ];

  Future<bool> _hasColumn(String table, String column) async {
    final rows = await customSelect('PRAGMA table_info($table)').get();
    return rows.any((row) => row.read<String>('name') == column);
  }

  Future<void> _createReviewHistoryGuards() async {
    await customStatement(
      "CREATE TRIGGER relationship_reviews_no_update BEFORE UPDATE ON relationship_reviews BEGIN SELECT RAISE(ABORT, 'Relationship review history is append-only'); END",
    );
    await customStatement(
      "CREATE TRIGGER relationship_reviews_no_delete BEFORE DELETE ON relationship_reviews BEGIN SELECT RAISE(ABORT, 'Relationship review history is append-only'); END",
    );
  }

  Future<void> _writeSchemaMetadata() async {
    await into(schemaMetadata).insertOnConflictUpdate(
      SchemaMetadataCompanion.insert(
        key: 'schema_version',
        value: schemaVersion.toString(),
      ),
    );
  }

  Future<void> writeMetadata(String key, String value) async {
    await into(schemaMetadata).insertOnConflictUpdate(
      SchemaMetadataCompanion.insert(key: key, value: value),
    );
  }

  Future<String?> readMetadata(String key) async {
    final row = await (select(
      schemaMetadata,
    )..where((table) => table.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> deleteMetadata(String key) async {
    await (delete(
      schemaMetadata,
    )..where((table) => table.key.equals(key))).go();
  }
}
