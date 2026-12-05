part of 'drift_inbox_repository.dart';

/// SQLite admission, evidence comparison and both legs share one transaction.
class _SmsTransferStore {
  _SmsTransferStore(this.owner);
  final DriftInboxRepository owner;
  db.AppDatabase get database => owner.database;
  static const prefix = 'sms_transfer_pair_v1:';

  Future<Set<String>> dismissed() => CommandGate.runFor(owner, () async {
    final rows = await (database.select(
      database.schemaMetadata,
    )..where((t) => t.key.like('$prefix%'))).get();
    return {
      for (final row in rows)
        if ((jsonDecode(row.value) as Map<String, dynamic>)['action'] ==
            'dismissed')
          row.key.substring(prefix.length),
    };
  });

  Future<List<InboxSuggestion>> _fresh(List<InboxSuggestion> expected) async {
    final all = await owner.listSuggestions();
    final result = <InboxSuggestion>[];
    for (final item in expected) {
      final fresh = all.where((s) => s.id == item.id).firstOrNull;
      if (fresh == null ||
          !SmsTransferPairing.eligible(fresh) ||
          SmsTransferPairing.snapshot(fresh) !=
              SmsTransferPairing.snapshot(item)) {
        throw const ValidationError(PersianCopy.smsTransferStale);
      }
      final source = (await owner.listImports())
          .where((s) => s.id == fresh.stagedImportId)
          .firstOrNull;
      if (source == null ||
          source.provenance.source != ImportSource.sms ||
          source.status == StagedItemStatus.confirmed ||
          source.status == StagedItemStatus.rejected) {
        throw const ValidationError(PersianCopy.smsTransferStale);
      }
      result.add(fresh);
    }
    return result;
  }

  Future<void> dismiss(InboxSuggestion a, InboxSuggestion b) =>
      CommandGate.runFor(
        owner,
        () => database.transaction(() async {
          await owner._admitScanWriter();
          final key = '$prefix${SmsTransferPairing.key(a, b)}';
          final existing = await database.readMetadata(key);
          if (existing != null) {
            if ((jsonDecode(existing) as Map<String, dynamic>)['action'] ==
                'dismissed') {
              return;
            }
            throw const ValidationError(PersianCopy.smsTransferStale);
          }
          await _fresh([a, b]);
          if (!SmsTransferPairing.counterparts(a, b)) {
            throw const ValidationError(PersianCopy.smsTransferInvalid);
          }
          await database.writeMetadata(
            key,
            jsonEncode({
              'version': 1,
              'action': 'dismissed',
              'suggestions': [a.id.value, b.id.value]..sort(),
              'at': DateTime.now().toUtc().toIso8601String(),
            }),
          );
        }),
      );

  Future<List<AccountEntry>> confirm(
    SmsTransferRequest request,
  ) => CommandGate.runFor(
    owner,
    () => database.transaction(() async {
      await owner._admitScanWriter();
      final key = '$prefix${request.pairKey}';
      final previous = await database.readMetadata(key);
      final finance = DriftFinanceRepository(database);
      if (previous != null) {
        final record = jsonDecode(previous) as Map<String, dynamic>;
        if (record['action'] == 'confirmed' &&
            record['outgoingSnapshot'] ==
                SmsTransferPairing.snapshot(request.outgoing) &&
            record['incomingSnapshot'] ==
                SmsTransferPairing.snapshot(request.incoming) &&
            record['fromAccountId'] == request.fromAccountId.value &&
            record['toAccountId'] == request.toAccountId.value) {
          final ids = (record['entries'] as List).cast<String>();
          final entries = (await finance.listEntries())
              .where((e) => ids.contains(e.id.value))
              .toList();
          if (entries.length != 2) throw StateError('Missing transfer legs');
          return entries; // Includes cancelled transfers: never post again.
        }
        // A dismissed pair may still be deliberately selected manually.
        if (record['action'] != 'dismissed') {
          throw const ValidationError(PersianCopy.smsTransferStale);
        }
      }
      await _fresh([
        request.expectedOutgoing ?? request.outgoing,
        request.expectedIncoming ?? request.incoming,
      ]);
      SmsTransferPairing.validate(request);
      final accounts = await finance.listAccounts();
      for (final id in [request.fromAccountId, request.toAccountId]) {
        final account = accounts.where((a) => a.id == id).firstOrNull;
        if (account == null ||
            account.status != FinancialAccountStatus.active ||
            account.currency != request.outgoing.draft.amount.currency) {
          throw const ValidationError(PersianCopy.smsTransferStale);
        }
      }
      final group = request.outgoing.id;
      final entries = <AccountEntry>[];
      for (final (item, account, type) in [
        (request.outgoing, request.fromAccountId, AccountEntryType.transferOut),
        (request.incoming, request.toAccountId, AccountEntryType.transferIn),
      ]) {
        final entry = AccountEntry(
          id: item.draft.id,
          accountId: account,
          type: type,
          amount: item.draft.amount,
          occurredAt: SmsTransferPairing.reviewedTime(item)!,
          source: AccountEntrySource.sms,
          transferGroupId: group,
          referenceId: item.stagedImportId.value,
          note: item.draft.merchant,
        );
        await finance.saveEntry(entry);
        entries.add(entry);
        final evidence = item.extractedEvidence;
        if (evidence?.reportedBalanceAmount case final amount?) {
          final unit = evidence!.reportedBalanceUnit;
          await BankBalanceStore(database).observe(
            BankBalanceObservation(
              id: item.id.value,
              entryId: entry.id.value,
              accountId: account.value,
              irr: unit == null
                  ? null
                  : amount == 0
                  ? 0
                  : unit.canonicalIrr(amount),
              sourceAmount: amount,
              sourceUnit: unit?.name,
              transactionTime: evidence.occurredAt,
            ),
          );
        }
        final metadata = await owner._metadata(item.id.value);
        metadata['reviewed'] = item.draft.toReviewJson();
        metadata.addAll({
          'currencyEvidence': item.draft.currencyEvidence?.toJson(),
          'bank': item.draft.bank,
          'sourceAddress': item.draft.sourceAddress,
          'direction': item.draft.direction.name,
          'quality': item.draft.quality.name,
          'confidence': item.draft.confidence,
          'accountHint': item.draft.accountHint,
          'dateSource': item.draft.dateSource.name,
          'receivedAt': item.draft.receivedAt?.toIso8601String(),
          'balance': item.draft.balance?.minorUnits,
          'balanceCurrency': item.draft.balance?.currency,
        });
        await owner._decision(item.id.value, metadata, 'confirmed');
        await (database.update(
          database.inboxSuggestions,
        )..where((t) => t.id.equals(item.id.value))).write(
          db.InboxSuggestionsCompanion(
            minorUnits: Value(item.draft.amount.minorUnits),
            currency: Value(item.draft.amount.currency),
            occurredAt: Value(item.draft.occurredAt.toUtc()),
            type: Value(item.draft.type),
            merchant: Value(item.draft.merchant),
            reference: Value(item.draft.reference),
            status: Value(SuggestionStatus.confirmed.index),
          ),
        );
        final source = (await owner.listImports()).singleWhere(
          (s) => s.id == item.stagedImportId,
        );
        await (database.update(
          database.stagedImports,
        )..where((t) => t.id.equals(item.stagedImportId.value))).write(
          db.StagedImportsCompanion(
            status: Value(StagedItemStatus.confirmed.index),
            retentionStatus: Value(
              source.retentionStatus == RawTextRetentionStatus.expired
                  ? RawTextRetentionStatus.expired.index
                  : RawTextRetentionStatus.confirmed.index,
            ),
            lastDecisionAt: Value(DateTime.now().toUtc()),
          ),
        );
      }
      await database.writeMetadata(
        key,
        jsonEncode({
          'version': 1,
          'action': 'confirmed',
          'suggestions': [request.outgoing.id.value, request.incoming.id.value]
            ..sort(),
          'at': DateTime.now().toUtc().toIso8601String(),
          'outgoingSnapshot': SmsTransferPairing.snapshot(request.outgoing),
          'incomingSnapshot': SmsTransferPairing.snapshot(request.incoming),
          'fromAccountId': request.fromAccountId.value,
          'toAccountId': request.toAccountId.value,
          'groupId': group.value,
          'entries': entries.map((e) => e.id.value).toList(),
          'priorDismissal': previous == null ? null : jsonDecode(previous),
        }),
      );
      return entries;
    }),
  );
}
