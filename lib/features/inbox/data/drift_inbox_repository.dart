import 'package:planact/features/classification/application/primary_report_tag_repository.dart';
import 'package:planact/features/classification/data/drift_primary_report_tag_repository.dart';
import 'package:planact/features/classification/data/drift_tag_repository.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/core/localization/persian_copy.g.dart';

import 'dart:convert';

import 'package:planact/core/application/command_gate.dart';
import 'package:drift/drift.dart';
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/database/app_database.dart' as db;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/application/sms_ingestion.dart';
import 'package:planact/features/inbox/application/sms_detection_notifications.dart';
import 'package:planact/features/inbox/data/drift_sms_detection_notification_store.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';

part 'drift_sms_transfer_pair.dart';

class DriftInboxRepository
    implements
        CommandGateProvider,
        InboxRepository,
        SmsTransferRepository,
        AtomicInboxConfirmation,
        AtomicInboxStaging,
        AtomicInboxReview,
        SmsScanStore,
        AutomaticSmsScanStore,
        ManualSmsScanStore {
  DriftInboxRepository(this.database);

  @override
  CommandGate? get commandGate => CommandGate.forOwner(database);

  final db.AppDatabase database;

  @override
  Future<Set<String>> dismissedTransferPairs() =>
      _SmsTransferStore(this).dismissed();

  @override
  Future<void> dismissTransferPair(InboxSuggestion a, InboxSuggestion b) =>
      _SmsTransferStore(this).dismiss(a, b);

  @override
  Future<List<AccountEntry>> confirmTransferPair(SmsTransferRequest request) =>
      _SmsTransferStore(this).confirm(request);
  static const smsScanMetadataKey = 'sms_scan_v1';
  static const automaticSmsScanMetadataKey = 'sms_automatic_scan_v1';
  static const manualSmsScanMetadataKey = 'sms_manual_scan_v1';

  String _key(String id) => 'inbox_review_v1:$id';

  Future<Map<String, dynamic>> _metadata(String id) async {
    final value = await database.readMetadata(_key(id));
    if (value == null) {
      return {'version': 1, 'revision': 0, 'history': <dynamic>[]};
    }
    final result = jsonDecode(value) as Map<String, dynamic>;
    if (result['version'] != 1) throw StateError('Unsupported Inbox metadata');
    return result;
  }

  Future<void> _decision(
    String id,
    Map<String, dynamic> metadata,
    String action,
  ) async {
    metadata['revision'] = (metadata['revision'] as int) + 1;
    metadata['history'] = [
      ...metadata['history'] as List<dynamic>,
      {
        'revision': metadata['revision'],
        'action': action,
        'at': DateTime.now().toUtc().toIso8601String(),
        if (action == 'edited' || action == 'confirmed')
          'reviewed': metadata['reviewed'],
      },
    ];
    await database.writeMetadata(_key(id), jsonEncode(metadata));
  }

  @override
  Future<void> reviewAtomically(
    InboxSuggestion suggestion, {
    required bool recover,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await _admitScanWriter();
      final row = await (database.select(
        database.inboxSuggestions,
      )..where((t) => t.id.equals(suggestion.id.value))).getSingle();
      final metadata = await _metadata(row.id);
      if (metadata['revision'] != suggestion.revision ||
          row.status != suggestion.status.index) {
        throw const ValidationError(
          PersianCopy.driftInboxRepositoryReviewAtomicallyMessage,
        );
      }
      if (recover
          ? row.status != SuggestionStatus.rejected.index
          : row.status != SuggestionStatus.pending.index &&
                row.status != SuggestionStatus.edited.index) {
        throw const ValidationError(
          PersianCopy.driftInboxRepositoryReviewAtomicallyMessage2,
        );
      }
      await (database.update(
        database.inboxSuggestions,
      )..where((t) => t.id.equals(row.id))).write(
        db.InboxSuggestionsCompanion(
          status: Value(
            (recover ? SuggestionStatus.pending : SuggestionStatus.rejected)
                .index,
          ),
        ),
      );
      final staged = await (database.select(
        database.stagedImports,
      )..where((t) => t.id.equals(row.stagedImportId))).getSingle();
      await (database.update(
        database.stagedImports,
      )..where((t) => t.id.equals(staged.id))).write(
        db.StagedImportsCompanion(
          status: Value(
            (recover ? StagedItemStatus.rolledBack : StagedItemStatus.rejected)
                .index,
          ),
          retentionStatus: Value(
            staged.retentionStatus == RawTextRetentionStatus.expired.index
                ? staged.retentionStatus
                : (recover
                          ? RawTextRetentionStatus.pending
                          : RawTextRetentionStatus.rejected)
                      .index,
          ),
          lastDecisionAt: Value(DateTime.now().toUtc()),
        ),
      );
      await _decision(row.id, metadata, recover ? 'reopened' : 'rejected');
    }),
  );

  @override
  Future<String?> readSmsScan() =>
      CommandGate.runFor(this, () => database.readMetadata(smsScanMetadataKey));

  @override
  Future<void> writeSmsScan(String? expected, String value) =>
      _writeScan(smsScanMetadataKey, expected, value);

  @override
  Future<String?> readAutomaticSmsScan() => CommandGate.runFor(
    this,
    () => database.readMetadata(automaticSmsScanMetadataKey),
  );

  @override
  Future<void> writeAutomaticSmsScan(String? expected, String value) =>
      _writeScan(automaticSmsScanMetadataKey, expected, value);

  @override
  Future<String?> readManualSmsScan() => CommandGate.runFor(
    this,
    () => database.readMetadata(manualSmsScanMetadataKey),
  );

  @override
  Future<void> writeManualSmsScan(String? expected, String value) =>
      _writeScan(manualSmsScanMetadataKey, expected, value);

  @override
  Future<void> writeSmsSetup({
    required String? expectedHistory,
    required String? expectedManual,
    required String? expectedAutomatic,
    required String history,
    required String manual,
    required String? automatic,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await _admitScanWriter();
      final changes = [
        (smsScanMetadataKey, expectedHistory, history),
        (manualSmsScanMetadataKey, expectedManual, manual),
        (automaticSmsScanMetadataKey, expectedAutomatic, automatic),
      ];
      for (final (key, expected, _) in changes) {
        if (await database.readMetadata(key) != expected) {
          throw StateError('SMS consent changed; reload before retrying');
        }
      }
      for (final (key, _, value) in changes) {
        if (value != null) await database.writeMetadata(key, value);
      }
    }),
  );

  Future<void> _admitScanWriter() => database.customStatement(
    'UPDATE schema_metadata SET value = value WHERE key = ?',
    ['schema_version'],
  );

  Future<void> _writeScan(String key, String? expected, String value) =>
      CommandGate.runFor(
        this,
        () => database.transaction(() async {
          await _admitScanWriter();
          if (await database.readMetadata(key) != expected) {
            throw StateError('SMS scan changed; reload before retrying');
          }
          await database.writeMetadata(key, value);
        }),
      );

  @override
  Future<InboxSuggestion> stageAtomically({
    required StagedImport staged,
    required InboxSuggestion suggestion,
    DateTime? notificationDetectedAt,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await _admitScanWriter();
      final imports = await listImports();
      final sourceDuplicate = imports.where(
        (item) =>
            item.provenance.source == staged.provenance.source &&
            item.provenance.sourceKey == staged.provenance.sourceKey,
      );
      if (sourceDuplicate.isNotEmpty) {
        if (sourceDuplicate.first.fingerprint != staged.fingerprint) {
          throw const ValidationError(
            'Source key belongs to different content',
          );
        }
        final suggestions = await listSuggestions();
        return suggestions.firstWhere(
          (item) => item.stagedImportId == sourceDuplicate.first.id,
        );
      }
      if (imports.any(
        (item) =>
            item.fingerprint == staged.fingerprint &&
            !(item.provenance.source == ImportSource.sms &&
                staged.provenance.source == ImportSource.sms &&
                item.provenance.sourceKey != staged.provenance.sourceKey),
      )) {
        throw const DuplicateSmsImport();
      }
      await saveImport(staged);
      await saveSuggestion(suggestion);
      if (notificationDetectedAt != null) {
        final key = DriftSmsDetectionNotificationStore.metadataKey;
        final state = SmsDetectionNotificationState.decode(
          await database.readMetadata(key),
        );
        await database.writeMetadata(
          key,
          state.stage(suggestion.id.value, notificationDetectedAt).encode(),
        );
      }
      return suggestion;
    }),
  );

  @override
  Future<void> rejectAtomically(StableId suggestionId) async {
    final suggestion = (await listSuggestions()).firstWhere(
      (s) => s.id == suggestionId,
    );
    await reviewAtomically(suggestion, recover: false);
  }

  @override
  Future<AccountEntry> confirmAtomically({
    required StableId suggestionId,
    required AccountEntry entry,
    int? expectedRevision,
    SmsMoneyUnit? selectedUnit,
    Set<String> tags = const {},
    StableId? primaryReportTagId,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      // Acquire SQLite writer admission before reading the revision or evidence.
      if (selectedUnit != null && expectedRevision == null) {
        throw const ValidationError(PersianCopy.inboxCurrencyRevisionRequired);
      }
      await database.customStatement(
        'UPDATE schema_metadata SET value = value WHERE key = ?',
        ['schema_version'],
      );
      final suggestion =
          await (database.select(database.inboxSuggestions)
                ..where((table) => table.id.equals(suggestionId.value)))
              .getSingleOrNull();
      if (suggestion == null) throw StateError('Suggestion was not found');
      final staged =
          await (database.select(database.stagedImports)
                ..where((table) => table.id.equals(suggestion.stagedImportId)))
              .getSingleOrNull();
      if (staged == null) throw StateError('Import was not found');
      if (suggestion.status == SuggestionStatus.rejected.index ||
          staged.status == StagedItemStatus.rejected.index) {
        throw StateError('Rejected imports cannot be confirmed');
      }
      if (suggestion.status == SuggestionStatus.confirmed.index) {
        final entries = await DriftFinanceRepository(database).listEntries();
        final persisted = entries.where((item) => item.id == entry.id);
        if (persisted.isEmpty ||
            persisted.single.accountId != entry.accountId ||
            persisted.single.amount != entry.amount ||
            persisted.single.type != entry.type ||
            persisted.single.occurredAt != entry.occurredAt ||
            persisted.single.referenceId != entry.referenceId ||
            persisted.single.note != entry.note) {
          throw StateError('Import already confirmed with different details');
        }
        return persisted.single;
      }
      final metadata = await _metadata(suggestion.id);
      final fresh = (await listSuggestions()).firstWhere(
        (s) => s.id == suggestionId,
      );
      if (expectedRevision != null &&
          metadata['revision'] != expectedRevision) {
        throw const ValidationError(PersianCopy.inboxUseCasesEditMessage3);
      }
      final reviewed = selectedUnit == null
          ? fresh.draft
          : fresh.draft.selectUnresolvedCurrency(selectedUnit);
      reviewed.validateConfirmation(extractedEvidence: fresh.extractedEvidence);
      if (entry.type != AccountEntryType.income &&
          entry.type != AccountEntryType.expense) {
        throw const ValidationError(
          PersianCopy.driftInboxRepositoryConfirmAtomicallyMessage,
        );
      }
      metadata['reviewed'] = reviewed.toReviewJson();
      metadata['currencyEvidence'] = reviewed.currencyEvidence?.toJson();
      if (suggestion.status != SuggestionStatus.confirmed.index) {
        if (reviewed.amount != entry.amount ||
            suggestion.occurredAt.toUtc() != entry.occurredAt.toUtc() ||
            suggestion.reference != entry.referenceId ||
            suggestion.merchant != entry.note ||
            (suggestion.type == 'income') !=
                (entry.type == AccountEntryType.income)) {
          throw StateError('Suggestion changed; reload before confirming');
        }
        final account =
            await (database.select(database.financialAccounts)
                  ..where((table) => table.id.equals(entry.accountId.value)))
                .getSingleOrNull();
        if (account == null ||
            account.status != FinancialAccountStatus.active.index ||
            account.currency != entry.amount.currency) {
          throw StateError('Account is unavailable for this import');
        }
        await DriftFinanceRepository(database).saveEntry(entry);
        final evidence = fresh.extractedEvidence;
        final balanceAmount = evidence?.reportedBalanceAmount;
        final balanceUnit = evidence?.reportedBalanceUnit;
        if (balanceAmount != null) {
          await BankBalanceStore(database).observe(
            BankBalanceObservation(
              id: suggestionId.value,
              entryId: entry.id.value,
              accountId: entry.accountId.value,
              irr: balanceUnit == null
                  ? null
                  : balanceAmount == 0
                  ? 0
                  : balanceUnit.canonicalIrr(balanceAmount),
              sourceAmount: balanceAmount,
              sourceUnit: balanceUnit?.name,
              transactionTime: evidence!.occurredAt,
            ),
          );
        }
        final tagRepository = DriftTagRepository(database);
        for (final label in tags) {
          final tag = await tagRepository.getOrCreate(label);
          await tagRepository.attach(
            recordId: entry.id.value,
            tag: tag,
            type: TaggableType.accountEntry,
          );
        }
        if (primaryReportTagId != null) {
          await DriftPrimaryReportTagRepository(database).setPrimary(
            expected: PrimaryReportTagState(transactionId: entry.id),
            tagId: primaryReportTagId,
          );
        }
        await _decision(suggestion.id, metadata, 'confirmed');
        await (database.update(
          database.inboxSuggestions,
        )..where((table) => table.id.equals(suggestionId.value))).write(
          db.InboxSuggestionsCompanion(
            status: Value(SuggestionStatus.confirmed.index),
            minorUnits: Value(reviewed.amount.minorUnits),
            currency: Value(reviewed.amount.currency),
          ),
        );
        await (database.update(
          database.stagedImports,
        )..where((table) => table.id.equals(staged.id))).write(
          db.StagedImportsCompanion(
            status: Value(StagedItemStatus.confirmed.index),
          ),
        );
      }
      final entries = await DriftFinanceRepository(database).listEntries();
      return entries.firstWhere((item) => item.id == entry.id);
    }),
  );

  @override
  Future<List<StagedImport>> listImports() =>
      CommandGate.runFor(this, () async {
        final rows = await database.select(database.stagedImports).get();
        return rows
            .map(
              (row) => StagedImport(
                id: StableId.parse(row.id),
                rawText: row.rawText,
                fingerprint: row.fingerprint,
                retentionStatus:
                    RawTextRetentionStatus.values[row.retentionStatus],
                retentionUntil: row.retentionUntil?.toUtc(),
                lastDecisionAt: row.lastDecisionAt?.toUtc(),
                provenance: ImportProvenance(
                  source: ImportSource.values[row.source],
                  sourceKey: row.sourceKey,
                  importedAt: row.importedAt.toUtc(),
                  adapterVersion: row.adapterVersion,
                ),
                status: StagedItemStatus.values[row.status],
              ),
            )
            .toList(growable: false);
      });

  @override
  Future<List<InboxSuggestion>> listSuggestions() => CommandGate.runFor(
    this,
    () async {
      final rows = await database.select(database.inboxSuggestions).get();
      final metadataRows = await (database.select(
        database.schemaMetadata,
      )..where((t) => t.key.like('inbox_review_v1:%'))).get();
      final byId = {for (final row in metadataRows) row.key: row.value};
      final result = <InboxSuggestion>[];
      for (final row in rows) {
        final value = byId[_key(row.id)];
        final metadata = value == null
            ? <String, dynamic>{'version': 1, 'revision': 0}
            : jsonDecode(value) as Map<String, dynamic>;
        if (metadata['version'] != 1) {
          throw StateError('Unsupported Inbox metadata');
        }
        result.add(
          InboxSuggestion(
            id: StableId.parse(row.id),
            stagedImportId: StableId.parse(row.stagedImportId),
            status: SuggestionStatus.values[row.status],
            revision: metadata['revision'] as int,
            extractedEvidence: metadata['extractedEvidence'] == null
                ? null
                : SmsExtractionEvidence.fromJson(
                    metadata['extractedEvidence'] as Map<String, dynamic>,
                  ),
            draft: TransactionDraft(
              id: StableId.parse(row.draftId),
              stagedImportId: StableId.parse(row.stagedImportId),
              amount: Money(minorUnits: row.minorUnits, currency: row.currency),
              occurredAt: row.occurredAt.toUtc(),
              type: row.type,
              merchant: row.merchant,
              reference: row.reference,
              currencyEvidence: metadata['currencyEvidence'] == null
                  ? null
                  : SmsCurrencyEvidence.fromJson(
                      metadata['currencyEvidence'] as Map<String, dynamic>,
                    ),
              bank: metadata['bank'] as String?,
              sourceAddress: metadata['sourceAddress'] as String?,
              receivedAt: metadata['receivedAt'] == null
                  ? null
                  : DateTime.parse(metadata['receivedAt'] as String),
              direction: TransactionDirection.values.byName(
                metadata['direction'] as String? ?? 'unknown',
              ),
              quality: ParseQuality.values.byName(
                metadata['quality'] as String? ?? 'low',
              ),
              confidence: metadata['confidence'] as int? ?? 0,
              balance: metadata['balance'] == null
                  ? null
                  : Money(
                      minorUnits: metadata['balance'] as int,
                      currency: metadata['balanceCurrency'] as String,
                    ),
              accountHint: metadata['accountHint'] as String?,
              dateSource: TransactionDateSource.values.byName(
                metadata['dateSource'] as String? ?? 'unknown',
              ),
            ),
          ),
        );
      }
      return result;
    },
  );

  @override
  Future<void> saveImport(StagedImport item) =>
      CommandGate.runFor(this, () async {
        await database
            .into(database.stagedImports)
            .insertOnConflictUpdate(
              db.StagedImportsCompanion(
                id: Value(item.id.value),
                rawText: Value(item.rawText),
                fingerprint: Value(item.fingerprint),
                source: Value(item.provenance.source.index),
                sourceKey: Value(item.provenance.sourceKey),
                importedAt: Value(item.provenance.importedAt.toUtc()),
                adapterVersion: Value(item.provenance.adapterVersion),
                status: Value(item.status.index),
                retentionStatus: Value(item.retentionStatus.index),
                retentionUntil: Value(item.retentionUntil?.toUtc()),
                lastDecisionAt: Value(item.lastDecisionAt?.toUtc()),
              ),
            );
      });

  @override
  Future<void> saveSuggestion(InboxSuggestion suggestion) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await _admitScanWriter();
      final stored =
          await (database.select(database.inboxSuggestions)
                ..where((table) => table.id.equals(suggestion.id.value)))
              .getSingleOrNull();
      if (stored != null &&
          (stored.status == SuggestionStatus.confirmed.index ||
              stored.status == SuggestionStatus.rejected.index)) {
        throw const ValidationError(
          PersianCopy.driftInboxRepositorySaveSuggestionMessage,
        );
      }
      final metadata = await _metadata(suggestion.id.value);
      if (stored != null &&
          suggestion.revision != (metadata['revision'] as int) + 1) {
        throw const ValidationError(PersianCopy.inboxUseCasesEditMessage3);
      }
      if (stored != null &&
          (stored.draftId != suggestion.draft.id.value ||
              stored.stagedImportId != suggestion.stagedImportId.value ||
              suggestion.status != SuggestionStatus.edited)) {
        throw const ValidationError(
          PersianCopy.driftInboxRepositorySaveSuggestionMessage2,
        );
      }
      // Only staging establishes original evidence. Legacy absence stays unknown.
      if (stored == null) {
        metadata['extractedEvidence'] = suggestion.extractedEvidence?.toJson();
      }
      metadata['reviewed'] = suggestion.draft.toReviewJson();
      if (metadata['currencyEvidence'] != null &&
          suggestion.draft.currencyEvidence == null) {
        throw const ValidationError(PersianCopy.inboxUseCasesEditMessage2);
      }
      metadata.addAll({
        'currencyEvidence': suggestion.draft.currencyEvidence?.toJson(),
        'bank': suggestion.draft.bank,
        'sourceAddress': suggestion.draft.sourceAddress,
        'direction': suggestion.draft.direction.name,
        'quality': suggestion.draft.quality.name,
        'confidence': suggestion.draft.confidence,
        'accountHint': suggestion.draft.accountHint,
        'dateSource': suggestion.draft.dateSource.name,
        'receivedAt': suggestion.draft.receivedAt?.toIso8601String(),
        'balance': suggestion.draft.balance?.minorUnits,
        'balanceCurrency': suggestion.draft.balance?.currency,
      });
      if (stored == null) {
        await database.writeMetadata(
          _key(suggestion.id.value),
          jsonEncode(metadata),
        );
      } else {
        await _decision(suggestion.id.value, metadata, 'edited');
      }
      await database
          .into(database.inboxSuggestions)
          .insertOnConflictUpdate(
            db.InboxSuggestionsCompanion(
              id: Value(suggestion.id.value),
              stagedImportId: Value(suggestion.stagedImportId.value),
              draftId: Value(suggestion.draft.id.value),
              minorUnits: Value(suggestion.draft.amount.minorUnits),
              currency: Value(suggestion.draft.amount.currency),
              occurredAt: Value(suggestion.draft.occurredAt.toUtc()),
              type: Value(suggestion.draft.type),
              merchant: Value(suggestion.draft.merchant),
              reference: Value(suggestion.draft.reference),
              status: Value(suggestion.status.index),
            ),
          );
    }),
  );
}
