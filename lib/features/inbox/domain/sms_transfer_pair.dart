import 'sms_balance_acceptance.dart';

import 'dart:convert';

import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/finance/domain/account_identifiers.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/domain/inbox.dart';

/// A pair is evidence for explicit review, never permission to post money.
abstract final class SmsTransferPairing {
  static bool eligible(InboxSuggestion item) =>
      item.status == SuggestionStatus.pending ||
      item.status == SuggestionStatus.edited;

  static String key(InboxSuggestion a, InboxSuggestion b) {
    final ids = [a.id.value, b.id.value]..sort();
    return '${ids[0]}:${ids[1]}';
  }

  static DateTime? sourceTime(InboxSuggestion item) =>
      item.draft.dateSource == TransactionDateSource.reviewer
      ? item.draft.occurredAt
      : item.extractedEvidence?.occurredAt;

  static DateTime? reviewedTime(InboxSuggestion item) =>
      item.draft.dateSource == TransactionDateSource.receipt
      ? item.draft.occurredAt
      : sourceTime(item);

  static bool resolved(InboxSuggestion item) {
    final evidence = item.draft.currencyEvidence;
    return evidence != null &&
        evidence.effectiveUnit != null &&
        item.draft.amount.currency == 'IRR' &&
        evidence.effectiveUnit!.canonicalIrr(evidence.sourceAmount) ==
            item.draft.amount.minorUnits;
  }

  static bool counterparts(InboxSuggestion a, InboxSuggestion b) =>
      a.id != b.id &&
      a.stagedImportId != b.stagedImportId &&
      eligible(a) &&
      eligible(b) &&
      a.draft.direction != TransactionDirection.unknown &&
      b.draft.direction != TransactionDirection.unknown &&
      a.draft.direction != b.draft.direction;

  /// Manual browsing shares amount admission, but not automatic time/account rules.
  static bool manualCounterparts(InboxSuggestion a, InboxSuggestion b) =>
      counterparts(a, b) &&
      resolved(a) &&
      resolved(b) &&
      a.draft.amount == b.draft.amount &&
      a.draft.amount.minorUnits > 0;

  static FinancialAccount? exactAccount(
    InboxSuggestion item,
    Iterable<FinancialAccount> accounts,
  ) {
    final hint = AccountIdentifiers.normalize(item.draft.accountHint);
    // A suffix or masked hint is deliberately not full account evidence.
    if (hint == null ||
        hint.length <= 4 ||
        hint.contains('•') ||
        hint.contains('*')) {
      return null;
    }
    final matches = accounts.where(
      (account) =>
          account.status == FinancialAccountStatus.active &&
          account.currency == item.draft.amount.currency &&
          [
            account.identifiers.cardNumber,
            account.identifiers.iban,
            account.identifiers.accountNumber,
          ].contains(hint),
    );
    return matches.length == 1 ? matches.single : null;
  }

  static List<(InboxSuggestion, InboxSuggestion)> automatic({
    required Iterable<InboxSuggestion> suggestions,
    required Iterable<FinancialAccount> accounts,
    required Set<String> dismissed,
  }) {
    final items = suggestions.where(eligible).toList();
    final possible = <(InboxSuggestion, InboxSuggestion)>[];
    for (final a in items.where(
      (s) => s.draft.direction == TransactionDirection.outgoing,
    )) {
      for (final b in items) {
        if (!counterparts(a, b) ||
            dismissed.contains(key(a, b)) ||
            !resolved(a) ||
            !resolved(b) ||
            a.draft.amount != b.draft.amount ||
            a.draft.amount.minorUnits <= 0) {
          continue;
        }
        final at = a.extractedEvidence?.occurredAt;
        final bt = b.extractedEvidence?.occurredAt;
        if (at == null ||
            bt == null ||
            at.difference(bt).abs() > const Duration(minutes: 10)) {
          continue;
        }
        final from = exactAccount(a, accounts);
        final to = exactAccount(b, accounts);
        if (from == null || to == null || from.id == to.id) continue;
        possible.add((a, b));
      }
    }
    return possible
        .where(
          (pair) =>
              possible
                  .where(
                    (other) =>
                        other.$1.id == pair.$1.id || other.$2.id == pair.$2.id,
                  )
                  .length ==
              1,
        )
        .toList();
  }

  static String snapshot(InboxSuggestion item) => jsonEncode({
    'id': item.id.value,
    'revision': item.revision,
    'status': item.status.name,
    'draft': item.draft.toReviewJson(),
    'extracted': item.extractedEvidence?.toJson(),
  });

  static void validate(SmsTransferRequest request) {
    final a = request.outgoing;
    final b = request.incoming;
    for (final (expected, reviewed) in [
      (request.expectedOutgoing ?? a, a),
      (request.expectedIncoming ?? b, b),
    ]) {
      if (expected.id != reviewed.id ||
          expected.stagedImportId != reviewed.stagedImportId ||
          expected.draft.id != reviewed.draft.id ||
          expected.draft.stagedImportId != reviewed.draft.stagedImportId ||
          expected.draft.receivedAt != reviewed.draft.receivedAt ||
          expected.revision != reviewed.revision ||
          expected.status != reviewed.status ||
          expected.draft.direction != reviewed.draft.direction ||
          jsonEncode(expected.extractedEvidence?.toJson()) !=
              jsonEncode(reviewed.extractedEvidence?.toJson())) {
        throw const ValidationError(PersianCopy.smsTransferStale);
      }
    }
    if (!counterparts(a, b) ||
        a.draft.direction != TransactionDirection.outgoing ||
        b.draft.direction != TransactionDirection.incoming ||
        !resolved(a) ||
        !resolved(b) ||
        a.draft.amount != b.draft.amount ||
        a.draft.amount.minorUnits <= 0 ||
        reviewedTime(a) == null ||
        reviewedTime(b) == null ||
        request.fromAccountId == request.toAccountId) {
      throw const ValidationError(PersianCopy.smsTransferInvalid);
    }
  }
}

class SmsTransferRequest {
  const SmsTransferRequest({
    required this.outgoing,
    required this.incoming,
    required this.fromAccountId,
    required this.toAccountId,
    this.expectedOutgoing,
    this.expectedIncoming,
    this.outgoingBalanceAcceptance,
    this.incomingBalanceAcceptance,
  });
  // Original durable snapshots are compared after writer admission; reviewed
  // snapshots are local proposals, committed only with both transfer legs.
  final SmsBalanceAcceptance? outgoingBalanceAcceptance;
  final SmsBalanceAcceptance? incomingBalanceAcceptance;
  final InboxSuggestion? expectedOutgoing;
  final InboxSuggestion? expectedIncoming;
  final InboxSuggestion outgoing;
  final InboxSuggestion incoming;
  final StableId fromAccountId;
  final StableId toAccountId;
  String get pairKey => SmsTransferPairing.key(outgoing, incoming);
}

/// Pure, transient proposals. No clock or import-time fallback is permitted.
abstract final class SmsTransferReviewDraft {
  static InboxSuggestion withDraft(
    InboxSuggestion item,
    TransactionDraft draft,
  ) => InboxSuggestion(
    id: item.id,
    stagedImportId: item.stagedImportId,
    draft: draft,
    status: item.status,
    revision: item.revision,
    extractedEvidence: item.extractedEvidence,
  );

  static InboxSuggestion propose(
    InboxSuggestion item,
    SmsMoneyUnit defaultUnit,
  ) {
    var draft = item.draft;
    if (draft.currencyEvidence?.requiresSelection == true) {
      draft = draft.selectUnresolvedCurrency(defaultUnit);
    }
    if (draft.dateSource != TransactionDateSource.reviewer &&
        item.extractedEvidence?.occurredAt == null) {
      final evidence = item.extractedEvidence;
      final receipt = draft.receivedAt?.toLocal();
      final date = sourceDate(evidence?.sourceDate) ?? receipt;
      final time = sourceTime(evidence?.sourceTime);
      if (date != null && (time != null || receipt != null)) {
        final value = DateTime(
          date.year,
          date.month,
          date.day,
          time?.$1 ?? receipt!.hour,
          time?.$2 ?? receipt!.minute,
          time?.$3 ?? receipt!.second,
        );
        draft = TransactionDraft.fromReviewJson({
          ...draft.toReviewJson(),
          'occurredAt': value.toUtc().toIso8601String(),
          'dateSource': TransactionDateSource.receipt.name,
        });
      }
    }
    return withDraft(item, draft);
  }

  static DateTime? sourceDate(String? source) {
    if (source == null ||
        !RegExp(r'^\d{4}[-/]\d{1,2}[-/]\d{1,2}$').hasMatch(source)) {
      return null;
    }
    try {
      final p = source.split(RegExp('[-/]')).map(int.parse).toList();
      if (p[0] < 1500) {
        final date = JalaliDate(p[0], p[1], p[2]).toDateTime();
        final roundTrip = JalaliDate.fromDateTime(date);
        return roundTrip.year == p[0] &&
                roundTrip.month == p[1] &&
                roundTrip.day == p[2]
            ? date
            : null;
      }
      final date = DateTime(p[0], p[1], p[2]);
      return date.year == p[0] && date.month == p[1] && date.day == p[2]
          ? date
          : null;
    } catch (_) {
      return null;
    }
  }

  static (int, int, int)? sourceTime(String? source) {
    if (source == null ||
        !RegExp(r'^\d{1,2}:\d{2}(:\d{2})?$').hasMatch(source)) {
      return null;
    }
    final p = source.split(':').map(int.parse).toList();
    final seconds = p.length == 3 ? p[2] : 0;
    return p[0] < 24 && p[1] < 60 && seconds < 60
        ? (p[0], p[1], seconds)
        : null;
  }
}

abstract interface class SmsTransferRepository {
  Future<Set<String>> dismissedTransferPairs();
  Future<void> dismissTransferPair(InboxSuggestion a, InboxSuggestion b);
  Future<List<AccountEntry>> confirmTransferPair(SmsTransferRequest request);
}
