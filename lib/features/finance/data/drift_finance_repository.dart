import 'dart:convert';

import 'package:planact/features/finance/data/bank_comparison_store.dart';
import 'package:planact/features/finance/domain/bank_comparison_period.dart';
import 'package:planact/core/localization/persian_copy.g.dart';

import 'package:planact/features/finance/data/drift_finance_page_selection.dart';
import 'package:planact/features/finance/domain/finance_period.dart';
import 'package:planact/features/finance/domain/finance_reports.dart';

import 'package:planact/features/finance/application/finance_page_reader.dart';

import 'package:planact/features/classification/data/drift_primary_report_tag_repository.dart';
import 'package:planact/features/classification/application/primary_report_tag_repository.dart';

import 'package:planact/features/finance/domain/transaction_history.dart';

import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';

import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/database/undo_journal.dart';
import 'package:planact/core/application/undo_token.dart';
import 'package:planact/features/finance/domain/account_identifiers.dart';
import 'package:planact/core/application/command_gate.dart';
import 'package:drift/drift.dart';
import 'package:planact/core/database/app_database.dart' as db;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/data/drift_tag_repository.dart';

class DriftFinanceRepository
    implements
        CommandGateProvider,
        FinanceRepository,
        FinancePageReader,
        BankBalanceRepository,
        BankComparisonPeriodRepository,
        BatchBankBalanceRepository,
        BankRecoveryRepository,
        BankObservationReviewRepository,
        AtomicAccountEditing,
        AtomicFinanceCorrection,
        AtomicTransactionNoteEditing,
        AtomicFinanceReversal,
        AccountStatusUndoRepository,
        TaggedFinanceCreation,
        PrimaryTaggedFinanceCreation {
  DriftFinanceRepository(this.database);

  @override
  CommandGate? get commandGate => CommandGate.forOwner(database);
  final db.AppDatabase database;

  @override
  Future<BankRecoveryPreview> previewBankRecovery(Set<String> accountIds) =>
      CommandGate.runFor(
        this,
        () => database.transaction(() async {
          final entries = await listEntries();
          final accounts = (await listAccounts())
              .where((a) => accountIds.contains(a.id.value))
              .toList();
          if (accounts.length != accountIds.length || accounts.isEmpty) {
            throw const ValidationError('Recovery accounts changed');
          }
          final store = BankBalanceStore(database);
          final tokens = <String, String>{};
          final decisions = <BankRecoveryDecision>[];
          for (final account in accounts) {
            tokens[account.id.value] = (await store.snapshot(
              account.id.value,
              entries,
            )).token;
            for (final decision in await store.activeDecisions(
              account.id.value,
              entries,
            )) {
              decisions.add(
                BankRecoveryDecision(
                  entry: entries.singleWhere(
                    (e) => e.id.value == decision['entryId'],
                  ),
                  observationId: decision['observationId'] as String,
                  through: DateTime.parse(decision['through'] as String),
                  reason: BankReconciliationReason.values.byName(
                    decision['reason'] as String,
                  ),
                ),
              );
            }
          }
          decisions.sort((a, b) {
            final time = b.through.compareTo(a.through);
            return time != 0
                ? time
                : b.entry.id.value.compareTo(a.entry.id.value);
          });
          return BankRecoveryPreview(
            accounts: accounts,
            tokens: Map.unmodifiable(tokens),
            decisions: List.unmodifiable(decisions),
          );
        }),
      );

  @override
  Future<void> recoverBankReconciliations(BankRecoveryPreview expected) =>
      CommandGate.runFor(
        this,
        () => database.transaction(() async {
          final journal = UndoJournal(database);
          await journal.admitWriter();
          final fresh = await previewBankRecovery(expected.tokens.keys.toSet());
          if (jsonEncode(fresh.tokens) != jsonEncode(expected.tokens) ||
              fresh.decisions.isEmpty ||
              fresh.decisions.map((d) => d.entry.id.value).join(',') !=
                  expected.decisions.map((d) => d.entry.id.value).join(',')) {
            throw const ValidationError('Recovery preview changed');
          }
          for (final decision in fresh.decisions) {
            final reversals = prepareFinanceReversal(
              expected: decision.entry,
              accountId: decision.entry.accountId,
              entries: await listEntries(),
              accounts: await listAccounts(),
              occurredAt: DateTime.now().toUtc(),
            );
            for (final reversal in reversals) {
              await saveEntry(reversal);
            }
            await journal.append(
              owner: 'finance:${decision.entry.id.value}',
              before: [for (final e in reversals) e.referenceId],
              after: [for (final e in reversals) e.id.value],
            );
          }
        }),
      );

  @override
  Future<BankComparisonPeriodPreview> previewBankComparisonPeriod(
    String accountId,
  ) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final snapshot = await BankBalanceStore(database)
          .snapshot(accountId, await listEntries());
      return BankComparisonStore(database).preview(snapshot);
    }),
  );

  @override
  Future<void> startBankComparisonPeriod(
    BankComparisonPeriodPreview expected,
  ) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await UndoJournal(database).admitWriter();
      final fresh = await previewBankComparisonPeriod(
        expected.period.accountId,
      );
      if (fresh.token != expected.token) {
        throw const ValidationError(PersianCopy.bankBalanceStale);
      }
      await BankComparisonStore(database).append(fresh);
    }),
  );

  @override
  Future<BankBalanceSnapshot> bankBalance(String accountId) =>
      CommandGate.runFor(
        this,
        () => database.transaction(
          () async =>
              BankBalanceStore(database)
                  .snapshot(accountId, await listEntries()),
        ),
      );

  @override
  Future<void> reviewBankObservation({
    required BankBalanceObservation expected,
    required String accountId,
    required int sourceAmount,
    required String? sourceUnit,
    required DateTime? transactionTime,
    required bool active,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await UndoJournal(database).admitWriter();
      await BankBalanceStore(database).review(
        expected: expected,
        accountId: accountId,
        sourceAmount: sourceAmount,
        sourceUnit: sourceUnit,
        transactionTime: transactionTime,
        active: active,
        entries: await listEntries(),
      );
    }),
  );

  @override
  Future<AccountEntry> reconcileBankBalance(
    BankBalanceSnapshot expected,
    BankReconciliationReason reason,
  ) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await UndoJournal(database).admitWriter();
      final entry = await BankBalanceStore(database)
          .prepare(expected, reason, await listEntries());
      await saveEntry(entry);
      return entry;
    }),
  );

  @override
  Future<UndoToken?> accountStatusUndo(StableId id) =>
      CommandGate.runFor(this, () async {
        final event = await UndoJournal(database).latest('account:${id.value}');
        return event != null && event['undoOf'] == null
            ? UndoToken(event['id'] as String)
            : null;
      });

  @override
  Future<void> undoAccountStatus(StableId id, UndoToken expected) =>
      CommandGate.runFor(
        this,
        () => database.transaction(() async {
          final journal = UndoJournal(database);
          await journal.admitWriter();
          final row = await (database.select(
            database.financialAccounts,
          )..where((t) => t.id.equals(id.value))).getSingle();
          final event = await journal.latest('account:${id.value}');
          journal.requireCurrent(event, expected.id, row.status);
          await (database.update(
            database.financialAccounts,
          )..where((t) => t.id.equals(id.value))).write(
            db.FinancialAccountsCompanion(
              status: Value(event!['before'] as int),
            ),
          );
          await journal.append(
            owner: 'account:${id.value}',
            before: row.status,
            after: event['before'] as int,
            undoOf: expected.id,
          );
        }),
      );

  @override
  Future<AccountEntry> editEntryNote(AccountEntry expected, String? note) =>
      CommandGate.runFor(
        this,
        () => database.transaction(() async {
          final journal = UndoJournal(database);
          await journal.admitWriter();
          final edited = prepareEntryNoteEdit(
            expected: expected,
            note: note,
            entries: await listEntries(),
            accounts: await listAccounts(),
          );
          if (edited.noteRevision == expected.noteRevision) return edited;
          await (database.update(database.accountEntries)
                ..where((t) => t.id.equals(expected.id.value)))
              .write(db.AccountEntriesCompanion(note: Value(note)));
          await journal.append(
            owner: 'transaction-note:${expected.id.value}',
            before: {'note': expected.note, 'revision': expected.noteRevision},
            after: {'note': edited.note, 'revision': edited.noteRevision},
          );
          return edited;
        }),
      );

  @override
  Future<AccountEntry> reverseEntry({
    required AccountEntry expected,
    required StableId accountId,
    required DateTime occurredAt,
    AccountEntry? corrected,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final journal = UndoJournal(database);
      await journal.admitWriter();
      final reversals = prepareFinanceReversal(
        expected: expected,
        accountId: accountId,
        entries: await listEntries(),
        accounts: await listAccounts(),
        occurredAt: occurredAt,
        corrected: corrected,
      );
      for (final reversal in reversals) {
        await saveEntry(reversal);
      }
      if (corrected != null) {
        await saveEntry(corrected);
        final tags = await (database.select(
          database.accountEntryTags,
        )..where((row) => row.accountEntryId.equals(expected.id.value))).get();
        for (final tag in tags) {
          await database
              .into(database.accountEntryTags)
              .insert(
                db.AccountEntryTagsCompanion.insert(
                  accountEntryId: corrected.id.value,
                  tagId: tag.tagId,
                  lastUsedAt: Value(occurredAt.toUtc()),
                ),
              );
        }
      }
      if (corrected != null) {
        await DriftPrimaryReportTagRepository(database)
            .copyForCorrection(expected.id.value, corrected.id.value);
      }
      await journal.append(
        owner: 'finance:${expected.id.value}',
        before: [for (final e in reversals) e.referenceId],
        after: [
          for (final e in reversals) e.id.value,
          if (corrected != null) corrected.id.value,
        ],
      );
      return reversals.firstWhere((e) => e.referenceId == expected.id.value);
    }),
  );

  @override
  Future<void> createTaggedEntry(AccountEntry entry, Set<String> tags) =>
      CommandGate.runFor(
        this,
        () => database.transaction(() async {
          await saveEntry(entry);
          final repository = DriftTagRepository(database);
          for (final label in tags) {
            final tag = await repository.getOrCreate(label);
            await repository.attach(
              recordId: entry.id.value,
              tag: tag,
              type: TaggableType.accountEntry,
            );
          }
        }),
      );

  /// Explicit creation seam for authoring routes. The selected ID must already
  /// exist; selecting it explicitly also creates its direct membership.
  @override
  Future<void> createTaggedEntryWithPrimary(
    AccountEntry entry,
    Set<String> tags, {
    required StableId? primaryReportTagId,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await UndoJournal(database).admitWriter();
      final exists = await (database.select(
        database.accountEntries,
      )..where((t) => t.id.equals(entry.id.value))).getSingleOrNull();
      if (exists != null) {
        throw const ValidationError('Transaction already exists');
      }
      await createTaggedEntry(entry, tags);
      if (primaryReportTagId != null) {
        final tagRepository = DriftTagRepository(database);
        final tag = (await tagRepository.list())
            .where((t) => t.id == primaryReportTagId)
            .firstOrNull;
        if (tag == null) {
          throw const ValidationError('Primary report tag does not exist');
        }
        await tagRepository.attach(
          recordId: entry.id.value,
          tag: tag,
          type: TaggableType.accountEntry,
        );
        await DriftPrimaryReportTagRepository(database).setPrimary(
          expected: PrimaryReportTagState(transactionId: entry.id),
          tagId: primaryReportTagId,
        );
      }
    }),
  );

  @override
  Future<List<FinancialAccount>> listAccounts() =>
      CommandGate.runFor(this, () async {
        final rows =
            await (database.select(database.financialAccounts)..orderBy([
                  (table) => OrderingTerm.asc(table.displayOrder),
                  (table) => OrderingTerm.asc(table.id),
                ]))
                .get();
        return Future.wait(rows.map(_readAccount));
      });

  @override
  Future<void> reorderAccounts(List<StableId> orderedIds) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final rows = await database.select(database.financialAccounts).get();
      final existing = rows.map((row) => row.id).toSet();
      final ids = orderedIds.map((id) => id.value).toList(growable: false);
      if (ids.length != existing.length ||
          ids.toSet().length != ids.length ||
          !ids.every(existing.contains)) {
        throw const ValidationError('Account order is stale');
      }
      for (var index = 0; index < ids.length; index++) {
        await (database.update(database.financialAccounts)
              ..where((table) => table.id.equals(ids[index])))
            .write(db.FinancialAccountsCompanion(displayOrder: Value(index)));
      }
    }),
  );

  @override
  Future<Map<String, BankBalanceSnapshot>> bankBalances(
    Set<String> accountIds, {
    required List<AccountEntry> entries,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      if (accountIds.isEmpty) return const <String, BankBalanceSnapshot>{};
      final rows = await (database.select(
        database.financialAccounts,
      )..where((t) => t.id.isIn(accountIds))).get();
      if (rows.length != accountIds.length) {
        throw const ValidationError('Bank balance accounts changed');
      }
      final store = BankBalanceStore(database);
      final observations = await store.observations();
      final decisions = await store.reconciliationDecisions();
      return Map.unmodifiable({
        for (final row in rows)
          row.id: await store.snapshot(
            row.id,
            entries,
            reusedObservations: observations,
            reusedDecisions: decisions,
            accountRow: row,
          ),
      });
    }),
  );

  @override
  Future<FinancePageSnapshot> readFinancePage(
    FinancePageRequest request,
  ) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final accounts = await listAccounts();
      final selection = await DriftFinancePageSelection(database).read(
        request,
        readEvidence: (ids) =>
            _listEntries(includeHistoryTags: false, entryIds: ids),
      );
      // Deliberately separate remaining full-ledger summary/balance work. None
      // of these domain rows participate in page selection, count or clamping.
      final entries = await _listEntries(includeHistoryTags: false);
      final matches = request.tagId == null
          ? null
          : await DriftTagRepository(database)
                .recordsWithTag(request.tagId!, TaggableType.accountEntry);
      final banks = await bankBalances(
        accounts
            .where((a) => a.currency == 'IRR')
            .map((a) => a.id.value)
            .toSet(),
        entries: entries,
      );
      final byId = {for (final entry in entries) entry.id.value: entry};
      final selectedRows = selection.ids.isEmpty
          ? <AccountEntry>[]
          : await _listEntries(
              includeHistoryTags: false,
              entryIds: selection.ids.toSet(),
            );
      final selectedById = {
        for (final entry in selectedRows) entry.id.value: entry,
      };
      final visible = [
        for (final id in selection.ids)
          selectedById[id]!.withHistory(byId[id]!.history!),
      ];
      final references = visible.map((entry) => entry.referenceId).toSet();
      final groups = visible
          .map((entry) => entry.transferGroupId)
          .whereType<StableId>()
          .toSet();
      final visibleIds = selection.ids.toSet();
      final summaryEntries = financePageSummaryEntries(
        request: request,
        entries: entries,
        tagMatches: matches,
      );
      final page = FinancePageSnapshot(
        accounts: List.unmodifiable(accounts),
        entries: List.unmodifiable(visible),
        cardDependencies: List.unmodifiable(
          entries.where(
            (entry) =>
                visibleIds.contains(entry.id.value) ||
                references.contains(entry.id.value) ||
                (entry.type == AccountEntryType.reversal &&
                    visibleIds.contains(entry.referenceId)) ||
                (entry.transferGroupId != null &&
                    groups.contains(entry.transferGroupId)),
          ),
        ),
        totalCount: selection.count,
        page: selection.page,
        years: List.unmodifiable(
          financePeriodYears(
            entries.map((entry) => entry.occurredAt),
            selectedYear: request.period?.year,
          ),
        ),
        summaries: Map.unmodifiable({
          for (final currency in accounts.map((a) => a.currency).toSet())
            currency: cashFlowSummary(
              summaryEntries,
              currency,
              sourceEntries: entries,
            ),
        }),
        balances: Map.unmodifiable({
          for (final account in accounts)
            account.id.value: rebuildBalance(account, entries),
        }),
        bankBalances: Map.unmodifiable(banks),
      );
      final historyIds = {
        for (final entry in page.cardDependencies)
          for (final item in entry.history?.chain ?? <TransactionHistoryItem>[])
            item.entry.id.value,
      };
      if (historyIds.isEmpty) return page;
      final labels = <String, List<String>>{};
      // Bound SQLite parameters even for a long explicitly retained chain.
      final ids = historyIds.toList();
      for (var start = 0; start < ids.length; start += 400) {
        final batch = ids.skip(start).take(400);
        final links = await (database.select(database.accountEntryTags).join([
          innerJoin(
            database.tags,
            database.tags.id.equalsExp(database.accountEntryTags.tagId),
          ),
        ])..where(database.accountEntryTags.accountEntryId.isIn(batch))).get();
        for (final link in links) {
          (labels[link.readTable(database.accountEntryTags).accountEntryId] ??=
                  [])
              .add(link.readTable(database.tags).label);
        }
      }
      for (final names in labels.values) {
        names.sort();
      }
      AccountEntry hydrate(AccountEntry entry) {
        final history = entry.history;
        if (history == null || history.chain.isEmpty) return entry;
        return entry.withHistory(
          TransactionHistory(
            role: history.role,
            chain: List.unmodifiable([
              for (final item in history.chain)
                TransactionHistoryItem(
                  item.entry,
                  item.role,
                  tags: List.unmodifiable(labels[item.entry.id.value] ?? []),
                ),
            ]),
          ),
        );
      }

      return FinancePageSnapshot(
        accounts: page.accounts,
        entries: List.unmodifiable(page.entries.map(hydrate)),
        cardDependencies: List.unmodifiable(page.cardDependencies.map(hydrate)),
        totalCount: page.totalCount,
        page: page.page,
        years: page.years,
        summaries: page.summaries,
        balances: page.balances,
        bankBalances: page.bankBalances,
      );
    }),
  );

  @override
  Future<List<AccountEntry>> listEntries() => _listEntries();

  Future<List<AccountEntry>> _listEntries({
    bool includeHistoryTags = true,
    Set<String>? entryIds,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final rows = entryIds == null
          ? await database.select(database.accountEntries).get()
          : await database
                .customSelect(
                  'SELECT * FROM account_entries WHERE id IN '
                  '(SELECT value FROM json_each(?))',
                  variables: [Variable(jsonEncode(entryIds.toList()))],
                  readsFrom: {database.accountEntries},
                )
                .map((row) => database.accountEntries.map(row.data))
                .get();
      final revisionRows = await database
          .customSelect(
            "SELECT h.key AS owner_key, e.value AS event_value FROM schema_metadata h "
            "JOIN schema_metadata e ON e.key = 'undo_event_v1:' || h.value "
            "WHERE h.key LIKE 'undo_head_v1:transaction-note:%'",
            readsFrom: {database.schemaMetadata},
          )
          .get();
      final revisions = <String, int>{};
      for (final revisionRow in revisionRows) {
        final event = jsonDecode(
          revisionRow.read<String>('event_value'),
        ) as Map<String, dynamic>;
        if (event['version'] != 1) {
          throw const ValidationError('Unsupported transaction note history');
        }
        final id = revisionRow
            .read<String>('owner_key')
            .substring('undo_head_v1:transaction-note:'.length);
        revisions[id] =
            (event['after'] as Map<String, dynamic>)['revision'] as int;
      }
      final entries = rows
          .map(
            (row) => AccountEntry(
              id: StableId.parse(row.id),
              accountId: StableId.parse(row.accountId),
              type: AccountEntryType.values[row.type],
              amount: Money(minorUnits: row.minorUnits, currency: row.currency),
              occurredAt: row.occurredAt.toUtc(),
              referenceId: row.referenceId,
              note: row.note,
              noteRevision: revisions[row.id] ?? 0,
              category: row.category,
              source: AccountEntrySource.values[row.source],
              transferGroupId: row.transferGroupId == null
                  ? null
                  : StableId.parse(row.transferGroupId!),
            ),
          )
          .toList(growable: false);
      final events = await database
          .customSelect(
            "SELECT e.value AS event_value FROM schema_metadata h "
            "JOIN schema_metadata e ON e.key = 'undo_event_v1:' || h.value "
            "WHERE h.key LIKE 'undo_head_v1:finance:%'",
            readsFrom: {database.schemaMetadata},
          )
          .get();
      final operations = <FinanceHistoryOperation>[];
      for (final row in events) {
        final event =
            jsonDecode(row.read<String>('event_value')) as Map<String, dynamic>;
        final owner = event['owner'];
        final before = event['before'];
        final after = event['after'];
        if (event['version'] == 1 &&
            event['undoOf'] == null &&
            owner is String &&
            owner.startsWith('finance:') &&
            before is List &&
            after is List &&
            before.every((id) => id is String) &&
            after.every((id) => id is String) &&
            before.contains(owner.substring('finance:'.length))) {
          operations.add(
            FinanceHistoryOperation(
              before: before.cast<String>(),
              after: after.cast<String>(),
            ),
          );
        }
      }
      final tagsByEntry = <String, List<String>>{};
      if (includeHistoryTags && operations.isNotEmpty) {
        final links = await database.select(database.accountEntryTags).join([
          innerJoin(
            database.tags,
            database.tags.id.equalsExp(database.accountEntryTags.tagId),
          ),
        ]).get();
        for (final link in links) {
          final entryId = link
              .readTable(database.accountEntryTags)
              .accountEntryId;
          (tagsByEntry[entryId] ??= []).add(
            link.readTable(database.tags).label,
          );
        }
        for (final labels in tagsByEntry.values) {
          labels.sort();
        }
      }
      return projectTransactionHistory(
        entries,
        operations,
        tagsByEntry: tagsByEntry,
      );
    }),
  );

  Future<FinancialAccount> _readAccount(db.FinancialAccount row) async {
    final raw = await database.readMetadata('account_identifiers_v1:${row.id}');
    var identifiers = AccountIdentifiers.empty;
    if (raw != null) {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['version'] != 1) {
        throw const ValidationError('Unsupported account metadata');
      }
      identifiers = AccountIdentifiers(
        cardNumber: data['cardNumber'] as String?,
        iban: data['iban'] as String?,
        accountNumber: data['accountNumber'] as String?,
      );
    }
    return FinancialAccount(
      id: StableId.parse(row.id),
      name: row.name,
      currency: row.currency,
      type: FinancialAccountType.values[row.type],
      bank: IranianBank.fromCode(row.bankCode),
      status: FinancialAccountStatus.values[row.status],
      identifiers: identifiers,
    );
  }

  Future<void> _writeIdentifiers(FinancialAccount account) =>
      database.writeMetadata(
        'account_identifiers_v1:${account.id.value}',
        jsonEncode({
          'version': 1,
          'cardNumber': account.identifiers.cardNumber,
          'iban': account.identifiers.iban,
          'accountNumber': account.identifiers.accountNumber,
        }),
      );

  @override
  Future<void> editAccount({
    required FinancialAccount original,
    required FinancialAccount replacement,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final row = await (database.select(
        database.financialAccounts,
      )..where((t) => t.id.equals(original.id.value))).getSingleOrNull();
      if (row == null || original.id != replacement.id) {
        throw const ValidationError('Account missing');
      }
      final fresh = await _readAccount(row);
      if (!fresh.sameEditableFields(original)) {
        throw const ValidationError('Account edit conflict');
      }
      await (database.update(
        database.financialAccounts,
      )..where((t) => t.id.equals(row.id))).write(
        db.FinancialAccountsCompanion(
          name: Value(replacement.name),
          type: Value(replacement.type.index),
          bankCode: Value(replacement.bank?.code),
        ),
      );
      await _writeIdentifiers(replacement);
    }),
  );

  @override
  Future<void> setAccountStatus(StableId id, FinancialAccountStatus status) =>
      CommandGate.runFor(
        this,
        () => database.transaction(() async {
          final journal = UndoJournal(database);
          await journal.admitWriter();
          final fresh = await (database.select(
            database.financialAccounts,
          )..where((t) => t.id.equals(id.value))).getSingleOrNull();
          if (fresh == null || fresh.status == status.index) {
            throw const ValidationError('Account status changed; reload first');
          }
          final count =
              await (database.update(
                database.financialAccounts,
              )..where((t) => t.id.equals(id.value))).write(
                db.FinancialAccountsCompanion(status: Value(status.index)),
              );
          if (count != 1) throw const ValidationError('Account missing');
          await journal.append(
            owner: 'account:${id.value}',
            before: fresh.status,
            after: status.index,
          );
        }),
      );

  @override
  Future<void> deleteAccount(StableId id) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final journal = UndoJournal(database);
      await journal.admitWriter();
      final row = await (database.select(
        database.financialAccounts,
      )..where((t) => t.id.equals(id.value))).getSingleOrNull();
      if (row == null) throw const ValidationError('Account missing');

      final entryCount =
          await (database.select(database.accountEntries)
                ..where((t) => t.accountId.equals(id.value)))
              .get()
              .then((rows) => rows.length);
      final expectationCount =
          await (database.select(database.financialExpectations)
                ..where((t) => t.accountId.equals(id.value)))
              .get()
              .then((rows) => rows.length);
      final comparisonHistory = await BankComparisonStore(database)
          .latest(id.value);
      if (entryCount != 0 ||
          expectationCount != 0 ||
          comparisonHistory != null) {
        throw const ValidationError('Account has financial history');
      }
      await database.delete(database.financialAccounts).delete(row);
      await database.deleteMetadata('account_identifiers_v1:${id.value}');
    }),
  );

  @override
  Future<void> saveAccount(FinancialAccount account) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final row = await (database.select(
        database.financialAccounts,
      )..where((t) => t.id.equals(account.id.value))).getSingleOrNull();
      if (row != null) {
        throw const ValidationError(
          'Existing accounts require fresh edit admission',
        );
      }
      final maxOrder =
          await (database.selectOnly(database.financialAccounts)
                ..addColumns([database.financialAccounts.displayOrder.max()]))
              .map(
                (row) =>
                    row.read(database.financialAccounts.displayOrder.max()),
              )
              .getSingle();
      await database
          .into(database.financialAccounts)
          .insert(
            _accountCompanion(account)
                .copyWith(displayOrder: Value((maxOrder ?? -1) + 1)),
          );
      await _writeIdentifiers(account);
    }),
  );

  @override
  Future<void> createAccount(
    FinancialAccount account, {
    AccountEntry? openingBalance,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final maxOrder =
          await (database.selectOnly(database.financialAccounts)
                ..addColumns([database.financialAccounts.displayOrder.max()]))
              .map(
                (row) =>
                    row.read(database.financialAccounts.displayOrder.max()),
              )
              .getSingle();
      await database
          .into(database.financialAccounts)
          .insert(
            _accountCompanion(account)
                .copyWith(displayOrder: Value((maxOrder ?? -1) + 1)),
          );
      await _writeIdentifiers(account);
      if (openingBalance != null) {
        await database
            .into(database.accountEntries)
            .insert(_entryCompanion(openingBalance));
      }
    }),
  );

  @override
  Future<void> saveTransfer({
    required AccountEntry outgoing,
    required AccountEntry incoming,
    AccountEntry? fee,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await saveEntry(outgoing);
      await saveEntry(incoming);
      if (fee != null) await saveEntry(fee);
    }),
  );

  @override
  Future<void> saveCorrection({
    required AccountEntry reversal,
    required AccountEntry corrected,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await saveEntry(reversal);
      await saveEntry(corrected);
    }),
  );

  @override
  Future<void> saveEntry(AccountEntry entry) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      await UndoJournal(database).admitWriter();
      final existing = await (database.select(
        database.accountEntries,
      )..where((table) => table.id.equals(entry.id.value))).getSingleOrNull();
      if (existing != null) {
        final same =
            existing.accountId == entry.accountId.value &&
            existing.type == entry.type.index &&
            existing.minorUnits == entry.amount.minorUnits &&
            existing.currency == entry.amount.currency &&
            existing.occurredAt.toUtc() == entry.occurredAt.toUtc() &&
            existing.referenceId == entry.referenceId &&
            existing.note == entry.note &&
            existing.category == entry.category &&
            existing.source == entry.source.index &&
            existing.transferGroupId == entry.transferGroupId?.value;
        if (!same) {
          throw StateError('Financial ledger entries are immutable');
        }
        return;
      }
      final account =
          await (database.select(database.financialAccounts)
                ..where((table) => table.id.equals(entry.accountId.value)))
              .getSingleOrNull();
      if (account == null ||
          account.currency != entry.amount.currency ||
          (account.status != FinancialAccountStatus.active.index &&
              entry.type != AccountEntryType.reversal &&
              entry.type != AccountEntryType.refund)) {
        throw StateError('Account is unavailable for this entry');
      }
      await BankBalanceStore(database).guardWrite(entry, await listEntries());
      await database
          .into(database.accountEntries)
          .insert(_entryCompanion(entry));
    }),
  );

  db.FinancialAccountsCompanion _accountCompanion(FinancialAccount account) =>
      db.FinancialAccountsCompanion(
        id: Value(account.id.value),
        name: Value(account.name),
        currency: Value(account.currency),
        type: Value(account.type.index),
        bankCode: Value(account.bank?.code),
        status: Value(account.status.index),
      );

  db.AccountEntriesCompanion _entryCompanion(AccountEntry entry) =>
      db.AccountEntriesCompanion(
        id: Value(entry.id.value),
        accountId: Value(entry.accountId.value),
        type: Value(entry.type.index),
        minorUnits: Value(entry.amount.minorUnits),
        currency: Value(entry.amount.currency),
        occurredAt: Value(entry.occurredAt.toUtc()),
        referenceId: Value(entry.referenceId),
        note: Value(entry.note),
        category: Value(entry.category),
        source: Value(entry.source.index),
        transferGroupId: Value(entry.transferGroupId?.value),
      );
}
