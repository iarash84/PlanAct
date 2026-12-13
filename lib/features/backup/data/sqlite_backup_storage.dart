import 'dart:convert';

import 'package:planact/features/notes/data/calendar_note_metadata.dart';

import 'package:planact/features/personal_occasions/data/personal_occasion_metadata.dart';

import 'package:planact/features/finance/data/bank_comparison_metadata.dart';
import 'package:planact/features/seasonal_launcher/domain/seasonal_icons_preference.dart';

import 'package:planact/features/inbox/data/sms_transfer_metadata.dart';

import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/actuals/domain/actual.dart';
import 'package:planact/features/actuals/data/actual_evidence_metadata.dart';

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/features/backup/application/backup_service.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:planact/features/reconciliation/data/commitment_association_metadata.dart';
import 'package:planact/features/finance/domain/finance.dart';

/// File operations run only while the owning application scope is suspended.
/// Recovery always chooses the old snapshot until the marker is committed.
class SqliteBackupStorage implements BackupStorage, BackupPayloadValidation {
  SqliteBackupStorage({
    required this.live,
    required this.schemaVersion,
    required this.expectedSchema,
    required this.snapshot,
    required this.closeLive,
    this.beforeReplace,
    this.afterCommit,
  });

  final Future<void> Function()? beforeReplace;
  final Future<void> Function()? afterCommit;
  final File live;
  final int schemaVersion;
  final List<String> expectedSchema;
  final Future<Uint8List> Function() snapshot;
  final Future<void> Function() closeLive;
  File get safety => File('${live.path}.restore-safety');
  File get temporary => File('${live.path}.restore-new');
  File get marker => File('${live.path}.restore-marker');

  static List<String> schema(Database db) => db
      .select(
        "SELECT type, name, tbl_name, sql FROM sqlite_master "
        "WHERE name NOT LIKE 'sqlite_%' ORDER BY type, name",
      )
      .map(
        (row) =>
            '${row['type']}|${row['name']}|${row['tbl_name']}|'
            '${(row['sql'] as String? ?? '').replaceAll(RegExp(r'\s+'), ' ').replaceAll('IF NOT EXISTS ', '').trim()}',
      )
      .toList();

  // Exact sqlite_master signatures from committed historical Drift schemas,
  // upgraded by AppDatabase's real migrations. Full declarations live in
  // test/fixtures/backup_schema; never add a signature from an incoming payload.
  // These approve whole historical constraint sets, not arbitrary missing FKs,
  // CHECKs, indexes, or a mixture of individually permitted table variants.
  static const _trustedMigratedV18 = {
    '63b0c34a0dc5b31bb0cdcac8403a3b404c64f16b9b8f7f99762d15b14395c003',
    '8e760670c56a003913b1d6c35da25c11758a927f01148d1e1cb941ba6fedd925',
    '9fc49d7aacd528bceecbd38570ed6025743cb1e9c5b3709b8a708be359ef596a',
    'c8b0652045cbad8cb92099320e39e8be32d135b3a2b7cce0982694a14dd7eba4',
    'dd3600cc3391af9887b9029ff38df789ef83f9df2d3133786cb64a55b5795261',
    'fa1e95043f6062b6346fddd66823b407ee9e0c156fcb28a961b29c7346727b7e',
  };
  static const _trustedMigratedV19 = {
    'ca24709e1128f0d837ed373a0b421bde62f6583d1e92f77d49cb292d0a5e1853',
    'cf875cb5ab9c54b058d135a2525239082c783a4c7ccb6209cb891f47583ada51',
    '1602c6bc3aa8eca6685f592d5f059626f3a010d972859f10e04f108b7075bc88',
    'c4fad531af2ced628d068e73101539fa9f31ad2088fc3d6eb91a9d2a88a38809',
    'a7907d566f89ab2133281c142a78a55316ea4a1f25f6cf95a405c76614344d54',
    '742a4ff85d8fa0141bceaa2b72629d537d66cf47b9d984bc532a8472cfa065b8',
  };

  static const _trustedMigratedV20 = {
    'f71566247016ea4c4745d7ea09d2a12892443ffd3e8ab26c378488434c667632',
    '31b858f0641c8b9f9a9bc66e3c555f8906506e97de02ce4d91099a34adc839b0',
    '657f2961b4100423830df2e9ba15aee91451b6a554667b5d5a676a84004d5a14',
    '75460d6a1d59098871a794f36f93e65658e99b39ac4967d7393bac50be9a10a3',
    '4f9e29b7700537d8e3b3003ce71d1e730202a50381cd60c3061f5a1d9a85d781',
    '8ef807322a8fce2c50db0662623c9ebecde45733dbd2b7914bd63c253b4df242',
    // Fresh v18/v19 installs upgraded to v20 retain their original column
    // order, quoted bank_code and generated relationship-review index SQL.
    '252f15681890899c45bb7641d893af52d63a1ee777b09f6195246fd284c3f0c8',
    'e9bcf1a9e2a665eab11dc93f675ba6b9eb05ae1d402b0bf00812e80465a414d1',
  };

  bool _matchesSchema(Database db) {
    final declarations = schema(db).join('\n');
    if (declarations == expectedSchema.join('\n')) return true;
    // Only exact writer guards plus a previously trusted whole v20 layout
    // qualify. Missing guards or unrelated schema changes remain rejected.
    if (schemaVersion == 21 || schemaVersion == 22) {
      final guards = expectedSchema
          .where((s) => s.startsWith('trigger|writer_version_'))
          .toSet();
      final actual = schema(db);
      if (guards.length != 3 || !actual.toSet().containsAll(guards)) {
        return false;
      }
      final extensions = expectedSchema
          .where(
            (s) =>
                s.contains('|primary_report_tag_history|') ||
                s.contains('|primary_report_tags|') ||
                s.startsWith('trigger|primary_report_tag_'),
          )
          .toSet();
      if (schemaVersion == 22 &&
          (extensions.isEmpty || !actual.toSet().containsAll(extensions))) {
        return false;
      }
      final prior = actual
          .where((s) => !guards.contains(s) && !extensions.contains(s))
          .join('\n');
      return _trustedMigratedV20.contains(
        sha256.convert(utf8.encode(prior)).toString(),
      );
    }
    final fingerprint = sha256.convert(utf8.encode(declarations)).toString();
    return switch (schemaVersion) {
      18 => _trustedMigratedV18.contains(fingerprint),
      19 => _trustedMigratedV19.contains(fingerprint),
      20 => _trustedMigratedV20.contains(fingerprint),
      _ => false,
    };
  }

  /// Legacy migrations retained some tables without current FK declarations.
  /// Copy logical rows into an isolated trusted current schema to enforce all
  /// current CHECK/NOT NULL/unique/FK constraints too. Never modify the payload.
  void _validateLegacyRows(Database source) {
    final reference = sqlite3.openInMemory();
    try {
      // sqlite_master is type-sorted: indexes precede their tables.
      for (final declaration in [
        ...expectedSchema.where((s) => s.startsWith('table|')),
        ...expectedSchema.where((s) => !s.startsWith('table|')),
      ]) {
        final parts = declaration.split('|');
        reference.execute(parts.skip(3).join('|'));
      }
      reference.execute('PRAGMA foreign_keys = OFF');
      reference.execute('BEGIN');
      for (final row in reference.select(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name NOT LIKE 'sqlite_%'",
      )) {
        final table = (row['name'] as String).replaceAll('"', '""');
        final rows = source.select('SELECT * FROM "$table"');
        final columns = rows.columnNames
            .map((name) => '"${name.replaceAll('"', '""')}"')
            .join(',');
        final parameters = List.filled(rows.columnNames.length, '?').join(',');
        final insert = reference.prepare(
          'INSERT INTO "$table" ($columns) VALUES ($parameters)',
        );
        try {
          for (final data in rows) {
            insert.execute(data.values.toList());
          }
        } finally {
          insert.close();
        }
      }
      if (reference.select('PRAGMA foreign_key_check').isNotEmpty) {
        throw const ValidationError('Backup database has invalid references');
      }
    } on SqliteException {
      throw const ValidationError(
        'Backup database violates schema constraints',
      );
    } finally {
      reference.close();
    }
  }

  void validateFile(File file) {
    final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
    try {
      if (db.select('PRAGMA user_version').single.values.single !=
              schemaVersion ||
          !_matchesSchema(db) ||
          db.select('PRAGMA integrity_check').single.values.single != 'ok' ||
          db.select('PRAGMA foreign_key_check').isNotEmpty) {
        throw const ValidationError(
          'Backup database is incompatible or damaged',
        );
      }
      if (schema(db).join('\n') != expectedSchema.join('\n')) {
        _validateLegacyRows(db);
      }
      if (schemaVersion >= 22) _validatePrimaryReportTags(db);
      CalendarNoteMetadata.validate({
        for (final row in db.select('SELECT key, value FROM schema_metadata'))
          row['key'] as String: row['value'] as String,
      });
      PersonalOccasionMetadata.validate({
        for (final row in db.select('SELECT key, value FROM schema_metadata'))
          row['key'] as String: row['value'] as String,
      });
      final seasonalPreference = db.select(
        'SELECT value FROM schema_metadata WHERE key = ?',
        [SeasonalIconsPreference.metadataKey],
      );
      SeasonalIconsPreference.parse(
        seasonalPreference.isEmpty
            ? null
            : seasonalPreference.single['value'] as String,
      );
      final hasActualMetadata = db.select(
        'SELECT key FROM schema_metadata WHERE key = ? OR key LIKE ? OR key LIKE ?',
        [
          ActualEvidenceMetadata.orderKey,
          '${ActualEvidenceMetadata.historyPrefix}%',
          '${ActualEvidenceMetadata.headPrefix}%',
        ],
      ).isNotEmpty;
      if (hasActualMetadata) {
        ActualEvidenceMetadata.validate(
          metadata: {
            for (final row in db.select(
              'SELECT key, value FROM schema_metadata',
            ))
              row['key'] as String: row['value'] as String,
          },
          actualIds: [
            for (final row in db.select(
              'SELECT id FROM actuals ORDER BY rowid',
            ))
              row['id'] as String,
          ],
          originals: [
            for (final row in db.select(
              'SELECT * FROM evidences ORDER BY rowid',
            ))
              Evidence(
                id: StableId.parse(row['id'] as String),
                actualId: StableId.parse(row['actual_id'] as String),
                type: EvidenceType.values[row['type'] as int],
                value: row['value'] as String,
                createdAt: DateTime.fromMillisecondsSinceEpoch(
                  (row['created_at'] as int) * 1000,
                  isUtc: true,
                ),
              ),
          ],
        );
      }
      CommitmentAssociationMetadata.validate(
        metadata: {
          for (final row in db.select('SELECT key, value FROM schema_metadata'))
            row['key'] as String: row['value'] as String,
        },
        eligibleTransactionIds: {
          for (final row in db.select(
            'SELECT id FROM account_entries WHERE type IN (?, ?)',
            [AccountEntryType.income.index, AccountEntryType.expense.index],
          ))
            row['id'] as String,
        },
        commitmentIds: {
          for (final row in db.select('SELECT id FROM commitments'))
            row['id'] as String,
        },
      );
      SmsTransferMetadata.validate(
        metadata: {
          for (final row in db.select('SELECT key, value FROM schema_metadata'))
            row['key'] as String: row['value'] as String,
        },
        suggestions: {
          for (final row in db.select('SELECT * FROM inbox_suggestions'))
            row['id'] as String: Map<String, Object?>.from(row),
        },
        entries: {
          for (final row in db.select('SELECT * FROM account_entries'))
            row['id'] as String: Map<String, Object?>.from(row),
        },
        imports: {
          for (final row in db.select('SELECT * FROM staged_imports'))
            row['id'] as String: Map<String, Object?>.from(row),
        },
      );
      BankComparisonMetadata.validate(
        metadata: {
          for (final row in db.select('SELECT key, value FROM schema_metadata'))
            row['key'] as String: row['value'] as String,
        },
        accountIds: {
          for (final row in db.select('SELECT id FROM financial_accounts'))
            row['id'] as String,
        },
      );
      final metadata = db.select(
        "SELECT value FROM schema_metadata WHERE key = 'schema_version'",
      );
      if (metadata.length != 1 ||
          metadata.single['value'] != '$schemaVersion') {
        throw const ValidationError(
          'Backup database schema metadata is invalid',
        );
      }
    } finally {
      db.close();
    }
  }

  void _validatePrimaryReportTags(Database db) {
    Never invalid() =>
        throw const ValidationError('Invalid primary report tag history');
    final heads = {
      for (final row in db.select('SELECT * FROM primary_report_tags'))
        row['transaction_id'] as String: row,
    };
    final previous = <String, (int, String?)>{};
    for (final row in db.select(
      'SELECT * FROM primary_report_tag_history ORDER BY transaction_id, revision',
    )) {
      final id = row['transaction_id'] as String;
      final revision = row['revision'] as int;
      final prior = previous[id];
      if (revision != (prior?.$1 ?? 0) + 1 ||
          row['before_tag_id'] != prior?.$2 ||
          !{
            'selection',
            'membership_removed',
            'correction',
          }.contains(row['reason'])) {
        invalid();
      }
      for (final tag in [row['before_tag_id'], row['after_tag_id']]) {
        if (tag != null) StableId.parse(tag as String);
      }
      final owner = db.select('SELECT type FROM account_entries WHERE id = ?', [
        id,
      ]);
      if (owner.length != 1 ||
          ![
            AccountEntryType.income.index,
            AccountEntryType.expense.index,
          ].contains(owner.single['type'])) {
        invalid();
      }
      previous[id] = (revision, row['after_tag_id'] as String?);
    }
    if (heads.length != previous.length) invalid();
    for (final entry in previous.entries) {
      final head = heads[entry.key];
      if (head == null ||
          head['revision'] != entry.value.$1 ||
          head['tag_id'] != entry.value.$2) {
        invalid();
      }
      if (head['tag_id'] != null &&
          db.select(
                'SELECT 1 FROM account_entry_tags WHERE account_entry_id = ? AND tag_id = ?',
                [entry.key, head['tag_id']],
              ).length !=
              1) {
        invalid();
      }
    }
  }

  @override
  Future<void> validatePayload(Uint8List payload) async {
    // Candidate validation can run before exclusive replacement admission.
    // Give each caller its own file so concurrent previews cannot overwrite or
    // delete one another's candidate (including SQLite sidecar files).
    final directory = await live.parent.createTemp('.restore-validation-');
    final file = File.fromUri(directory.uri.resolve('candidate.sqlite'));
    try {
      await file.writeAsBytes(payload, flush: true);
      validateFile(file);
    } finally {
      await directory.delete(recursive: true);
    }
  }

  @override
  Future<Uint8List> readCurrent() => snapshot();

  @override
  Future<void> writeSafetySnapshot(Uint8List payload) async {
    // Validate before overwriting the previous recovery artifact.
    await validatePayload(payload);
    await safety.writeAsBytes(payload, flush: true);
    validateFile(safety);
  }

  @override
  Future<void> writeTemporary(Uint8List payload) async {
    await temporary.writeAsBytes(payload, flush: true);
    validateFile(temporary);
  }

  @override
  Future<void> flushTemporary() async {
    final handle = await temporary.open(mode: FileMode.append);
    try {
      await handle.flush();
    } finally {
      await handle.close();
    }
  }

  @override
  Future<void> writeRecoveryMarker() async {
    final digest = sha256.convert(await safety.readAsBytes()).toString();
    await marker.writeAsString(digest, flush: true);
  }

  Future<void> _replace(File source) async {
    await closeLive();
    await beforeReplace?.call();
    // No SQLite connection may retain a journal for the replaced database.
    for (final suffix in ['-wal', '-shm', '-journal']) {
      final sidecar = File('${live.path}$suffix');
      if (await sidecar.exists()) await sidecar.delete();
    }
    await source.rename(live.path);
  }

  @override
  Future<void> replaceTemporary() => _replace(temporary);

  @override
  Future<void> restoreSafetySnapshot() async {
    validateFile(safety);
    if (await marker.exists() &&
        await marker.readAsString() !=
            sha256.convert(await safety.readAsBytes()).toString()) {
      throw const ValidationError('Recovery snapshot checksum is invalid');
    }
    final rollback = File('${live.path}.restore-rollback');
    await safety.copy(rollback.path);
    final handle = await rollback.open(mode: FileMode.append);
    await handle.flush();
    await handle.close();
    await _replace(rollback);
  }

  @override
  Future<void> clearRecoveryMarker() async {
    if (await marker.exists()) await marker.delete();
    await afterCommit?.call();
  }

  @override
  Future<void> recoverIfNeeded() async {
    if (!await marker.exists()) return;
    await restoreSafetySnapshot();
    await clearRecoveryMarker();
  }
}
