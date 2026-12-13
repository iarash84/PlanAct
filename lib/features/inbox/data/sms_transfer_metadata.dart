import 'dart:convert';

import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_balance_acceptance.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';

/// Strict logical validation, shared by backup admission and regression tests.
abstract final class SmsTransferMetadata {
  static const prefix = 'sms_transfer_pair_v1:';
  static void validate({
    required Map<String, String> metadata,
    required Map<String, Map<String, Object?>> suggestions,
    required Map<String, Map<String, Object?>> entries,
    required Map<String, Map<String, Object?>> imports,
  }) {
    for (final record in metadata.entries.where(
      (e) => e.key.startsWith('inbox_review_v1:'),
    )) {
      final review = jsonDecode(record.value) as Map<String, dynamic>;
      if (review.containsKey('balanceAcceptance')) {
        SmsBalanceAcceptance.fromJson(
          review['balanceAcceptance'] as Map<String, dynamic>,
        );
      }
      for (final decision in review['history'] as List? ?? const []) {
        if ((decision as Map).containsKey('balanceAcceptance')) {
          SmsBalanceAcceptance.fromJson(
            decision['balanceAcceptance'] as Map<String, dynamic>,
          );
        }
      }
    }
    final used = <String>{};
    if (metadata.keys.any(
      (key) => key.startsWith('sms_transfer_pair_') && !key.startsWith(prefix),
    )) {
      throw const FormatException('Unsupported transfer metadata version');
    }
    for (final record in metadata.entries.where(
      (e) => e.key.startsWith(prefix),
    )) {
      final data = jsonDecode(record.value) as Map<String, dynamic>;
      if (data['version'] != 1) {
        throw const FormatException('Transfer metadata version');
      }
      final ids = (data['suggestions'] as List).cast<String>();
      if (ids.length != 2 ||
          ids[0].compareTo(ids[1]) >= 0 ||
          record.key != '$prefix${ids.join(':')}') {
        throw const FormatException('Transfer pair identity');
      }
      DateTime.parse(data['at'] as String);
      for (final id in ids) {
        StableId.parse(id);
        final suggestion = suggestions[id];
        if (suggestion == null ||
            imports[suggestion['staged_import_id']]?['source'] !=
                ImportSource.sms.index) {
          throw const FormatException('Transfer source missing');
        }
      }
      if (data['action'] == 'dismissed') continue;
      if (data['action'] != 'confirmed') {
        throw const FormatException('Transfer action');
      }
      final outgoing = _snapshot(data['outgoingSnapshot'] as String);
      final incoming = _snapshot(data['incomingSnapshot'] as String);
      final request = SmsTransferRequest(
        outgoing: outgoing,
        incoming: incoming,
        fromAccountId: StableId.parse(data['fromAccountId'] as String),
        toAccountId: StableId.parse(data['toAccountId'] as String),
      );
      SmsTransferPairing.validate(request);
      if (request.pairKey != ids.join(':') ||
          data['groupId'] != outgoing.id.value) {
        throw const FormatException('Transfer group mismatch');
      }
      final legs = (data['entries'] as List).cast<String>();
      if (legs.length != 2 ||
          legs[0] != outgoing.draft.id.value ||
          legs[1] != incoming.draft.id.value) {
        throw const FormatException('Transfer leg identity');
      }
      for (final (item, account, type) in [
        (outgoing, request.fromAccountId, AccountEntryType.transferOut),
        (incoming, request.toAccountId, AccountEntryType.transferIn),
      ]) {
        if (!used.add(item.id.value)) {
          throw const FormatException('Duplicate transfer source');
        }
        final row = suggestions[item.id.value]!;
        final entry = entries[item.draft.id.value];
        if (imports[item.stagedImportId.value]?['status'] !=
                StagedItemStatus.confirmed.index ||
            row['draft_id'] != item.draft.id.value ||
            row['status'] != SuggestionStatus.confirmed.index ||
            row['staged_import_id'] != item.stagedImportId.value ||
            entry == null ||
            entry['account_id'] != account.value ||
            entry['type'] != type.index ||
            entry['minor_units'] != item.draft.amount.minorUnits ||
            entry['currency'] != item.draft.amount.currency ||
            entry['source'] != AccountEntrySource.sms.index ||
            entry['transfer_group_id'] != data['groupId'] ||
            entry['reference_id'] != item.stagedImportId.value ||
            entry['occurred_at'] !=
                SmsTransferPairing.reviewedTime(item)!.millisecondsSinceEpoch ~/
                    1000) {
          throw const FormatException('Transfer durable evidence mismatch');
        }
        final review = jsonDecode(
          metadata['inbox_review_v1:${item.id.value}']!,
        ) as Map<String, dynamic>;
        final history = review['history'] as List;
        if (!history.any((e) => e['action'] == 'confirmed') ||
            jsonEncode(review['extractedEvidence']) !=
                jsonEncode(item.extractedEvidence?.toJson())) {
          throw const FormatException('Transfer original or decision missing');
        }
      }
      final prior = data['priorDismissal'];
      if (prior != null &&
          (prior['action'] != 'dismissed' ||
              jsonEncode(prior['suggestions']) != jsonEncode(ids))) {
        throw const FormatException('Transfer dismissal history');
      }
    }
    for (final row in suggestions.values) {
      if (row['status'] == SuggestionStatus.confirmed.index) {
        final entry = entries[row['draft_id']];
        if (entry != null &&
            entry['source'] == AccountEntrySource.sms.index &&
            (entry['type'] == AccountEntryType.transferOut.index ||
                entry['type'] == AccountEntryType.transferIn.index) &&
            !used.contains(row['id'])) {
          throw const FormatException('Missing SMS transfer decision');
        }
      }
    }
  }

  static InboxSuggestion _snapshot(String value) {
    final data = jsonDecode(value) as Map<String, dynamic>;
    return InboxSuggestion(
      id: StableId.parse(data['id'] as String),
      stagedImportId: StableId.parse(
        (data['draft'] as Map)['stagedImportId'] as String,
      ),
      status: SuggestionStatus.values.byName(data['status'] as String),
      revision: data['revision'] as int,
      draft: TransactionDraft.fromReviewJson(
        data['draft'] as Map<String, dynamic>,
      ),
      extractedEvidence: data['extracted'] == null
          ? null
          : SmsExtractionEvidence.fromJson(
              data['extracted'] as Map<String, dynamic>,
            ),
    );
  }
}
