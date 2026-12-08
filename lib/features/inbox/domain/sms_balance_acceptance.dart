import 'package:planact/core/errors/app_error.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';

/// Transient, visible proposal accepted only by the final confirmation command.
/// Receipt proposals are never promoted to actual source timestamps.
class SmsBalanceAcceptance {
  const SmsBalanceAcceptance({
    required this.unit,
    required this.time,
    required this.timeSource,
  });
  final SmsMoneyUnit unit;
  final DateTime? time;
  final TransactionDateSource timeSource;

  static SmsBalanceAcceptance? propose(
    InboxSuggestion item,
    SmsMoneyUnit defaultUnit,
  ) {
    final evidence = item.extractedEvidence;
    if (evidence?.reportedBalanceAmount == null) return null;
    final reviewer = item.draft.dateSource == TransactionDateSource.reviewer;
    return SmsBalanceAcceptance(
      unit: evidence!.reportedBalanceUnit ?? defaultUnit,
      time: reviewer
          ? item.draft.occurredAt
          : evidence.occurredAt ?? item.draft.receivedAt,
      timeSource: reviewer
          ? TransactionDateSource.reviewer
          : evidence.occurredAt != null
          ? TransactionDateSource.extracted
          : item.draft.receivedAt != null
          ? TransactionDateSource.receipt
          : TransactionDateSource.unknown,
    );
  }

  DateTime? get actualTime =>
      timeSource == TransactionDateSource.extracted ||
          timeSource == TransactionDateSource.reviewer
      ? time
      : null;

  void validate(InboxSuggestion item) {
    final evidence = item.extractedEvidence;
    if (evidence?.reportedBalanceAmount == null ||
        (evidence!.reportedBalanceUnit != null &&
            unit != evidence.reportedBalanceUnit) ||
        (timeSource == TransactionDateSource.extracted &&
            time != evidence.occurredAt) ||
        (timeSource == TransactionDateSource.receipt &&
            time != item.draft.receivedAt) ||
        (timeSource == TransactionDateSource.unknown && time != null) ||
        (timeSource == TransactionDateSource.reviewer && time == null)) {
      throw const ValidationError('Invalid balance evidence acceptance');
    }
    final amount = evidence.reportedBalanceAmount!;
    if (amount < 0 ||
        BigInt.from(amount) * BigInt.from(unit == SmsMoneyUnit.toman ? 10 : 1) >
            BigInt.parse('9223372036854775807')) {
      throw const ValidationError('Invalid balance evidence amount');
    }
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'unit': unit.name,
    'time': time?.toUtc().toIso8601String(),
    'timeSource': timeSource.name,
  };
}
