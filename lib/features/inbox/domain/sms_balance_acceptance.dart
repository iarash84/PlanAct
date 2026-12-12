import 'sms_review_time.dart';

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
      time: SmsReviewTime.propose(item),
      timeSource: reviewer
          ? TransactionDateSource.reviewer
          : evidence.occurredAt != null
          ? TransactionDateSource.extracted
          : item.draft.receivedAt != null
          ? TransactionDateSource.receipt
          : TransactionDateSource.unknown,
    );
  }

  /// Effective only when the explicit final confirmation durably accepts it.
  /// Provenance remains receipt, not extracted or reviewer-authored source time.
  DateTime? get acceptedTime => time;

  DateTime? get actualTime =>
      timeSource == TransactionDateSource.extracted ||
          timeSource == TransactionDateSource.reviewer
      ? time
      : null;

  void validate(InboxSuggestion item) {
    final evidence = item.extractedEvidence;
    if ((timeSource == TransactionDateSource.unknown) != (time == null) ||
        evidence?.reportedBalanceAmount == null ||
        (evidence!.reportedBalanceUnit != null &&
            unit != evidence.reportedBalanceUnit) ||
        (timeSource == TransactionDateSource.extracted &&
            (evidence.occurredAt == null ||
                !time!.isAtSameMomentAs(evidence.occurredAt!))) ||
        (timeSource == TransactionDateSource.receipt &&
            (SmsReviewTime.propose(item) == null ||
                !time!.isAtSameMomentAs(SmsReviewTime.propose(item)!))) ||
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

  factory SmsBalanceAcceptance.fromJson(Map<String, dynamic> json) {
    if (json.length != 4 ||
        !json.containsKey('time') ||
        json['version'] != 1 ||
        json['unit'] is! String ||
        json['timeSource'] is! String ||
        (json['time'] != null && json['time'] is! String)) {
      throw const FormatException('Invalid balance acceptance metadata');
    }
    final value = SmsBalanceAcceptance(
      unit: SmsMoneyUnit.values.byName(json['unit'] as String),
      time: json['time'] == null
          ? null
          : DateTime.parse(json['time'] as String),
      timeSource: TransactionDateSource.values.byName(
        json['timeSource'] as String,
      ),
    );
    if ((value.timeSource == TransactionDateSource.unknown) !=
            (value.time == null) ||
        (value.time != null &&
            (!value.time!.isUtc ||
                value.time!.toIso8601String() != json['time']))) {
      throw const FormatException('Invalid balance acceptance time');
    }
    return value;
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'unit': unit.name,
    'time': time?.toUtc().toIso8601String(),
    'timeSource': timeSource.name,
  };
}
