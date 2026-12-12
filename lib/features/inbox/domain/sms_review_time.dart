import 'package:planact/core/time/jalali_date.dart';

import 'inbox.dart';

/// Shared visible proposal only. Never used by automatic source-time matching.
abstract final class SmsReviewTime {
  static TransactionDraft confirmationDraft(
    InboxSuggestion item,
    TransactionDraft draft,
  ) {
    final proposal = propose(item);
    if (draft.dateSource != TransactionDateSource.receipt || proposal == null) {
      return draft;
    }
    return TransactionDraft.fromReviewJson({
      ...draft.toReviewJson(),
      'occurredAt': proposal.toUtc().toIso8601String(),
    });
  }

  static DateTime? propose(InboxSuggestion item) {
    if (item.draft.dateSource == TransactionDateSource.reviewer) {
      return item.draft.occurredAt;
    }
    final evidence = item.extractedEvidence;
    if (evidence?.occurredAt != null) return evidence!.occurredAt;
    final receipt = item.draft.receivedAt?.toLocal();
    final date = sourceDate(evidence?.sourceDate) ?? receipt;
    final time = sourceTime(evidence?.sourceTime);
    if (date == null || (time == null && receipt == null)) return null;
    return DateTime(
      date.year,
      date.month,
      date.day,
      time?.$1 ?? receipt!.hour,
      time?.$2 ?? receipt!.minute,
      time?.$3 ?? receipt!.second,
      time == null ? receipt!.millisecond : 0,
      time == null ? receipt!.microsecond : 0,
    );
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
