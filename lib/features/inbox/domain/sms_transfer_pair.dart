import 'dart:convert';

import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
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
    if (!counterparts(a, b) ||
        a.draft.direction != TransactionDirection.outgoing ||
        b.draft.direction != TransactionDirection.incoming ||
        !resolved(a) ||
        !resolved(b) ||
        a.draft.amount != b.draft.amount ||
        a.draft.amount.minorUnits <= 0 ||
        sourceTime(a) == null ||
        sourceTime(b) == null ||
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
  });
  final InboxSuggestion outgoing;
  final InboxSuggestion incoming;
  final StableId fromAccountId;
  final StableId toAccountId;
  String get pairKey => SmsTransferPairing.key(outgoing, incoming);
}

abstract interface class SmsTransferRepository {
  Future<Set<String>> dismissedTransferPairs();
  Future<void> dismissTransferPair(InboxSuggestion a, InboxSuggestion b);
  Future<List<AccountEntry>> confirmTransferPair(SmsTransferRequest request);
}
