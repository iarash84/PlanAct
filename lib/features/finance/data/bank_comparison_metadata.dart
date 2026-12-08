import 'dart:convert';

import 'package:planact/features/finance/domain/bank_comparison_period.dart';

/// Shared strict decoder for live reads and isolated backup admission.
class BankComparisonMetadata {
  static const prefix = 'bank_comparison_period_v1:';

  static List<BankComparisonPeriod> validate({
    required Map<String, String> metadata,
    required Set<String> accountIds,
  }) {
    final periods = <BankComparisonPeriod>[];
    for (final entry in metadata.entries.where(
      (e) => e.key.startsWith(prefix),
    )) {
      final value = jsonDecode(entry.value) as Map<String, dynamic>;
      if (value.keys.toSet().difference({
            'period',
            'previousRevision',
            'acceptedAt',
            'previewToken',
          }).isNotEmpty ||
          value.length != 4 ||
          value['previousRevision'] is! int ||
          value['previewToken'] is! String ||
          !RegExp(r'^[a-f0-9]{64}$')
              .hasMatch(value['previewToken'] as String)) {
        throw const FormatException('Invalid bank period audit');
      }
      final acceptedAt = DateTime.parse(value['acceptedAt'] as String);
      if (!acceptedAt.isUtc ||
          acceptedAt.toIso8601String() != value['acceptedAt']) {
        throw const FormatException('Invalid bank period audit time');
      }
      final period = BankComparisonPeriod.fromJson(
        value['period'] as Map<String, dynamic>,
      );
      if (!accountIds.contains(period.accountId) ||
          entry.key != '$prefix${period.accountId}:${period.revision}' ||
          value['previousRevision'] != period.revision - 1) {
        throw const FormatException('Invalid bank period owner/revision');
      }
      periods.add(period);
    }
    periods.sort((a, b) {
      final owner = a.accountId.compareTo(b.accountId);
      return owner != 0 ? owner : a.revision.compareTo(b.revision);
    });
    final previous = <String, BankComparisonPeriod>{};
    for (final period in periods) {
      final prior = previous[period.accountId];
      if (period.revision != (prior?.revision ?? 0) + 1 ||
          (prior != null &&
              (!period.observationIds.containsAll(prior.observationIds) ||
                  !period.inboxIds.containsAll(prior.inboxIds) ||
                  !period.sourceIdentities.containsAll(
                    prior.sourceIdentities,
                  ) ||
                  (prior.through != null &&
                      (period.through == null ||
                          period.through!.isBefore(prior.through!)))))) {
        throw const FormatException('Broken bank period history');
      }
      previous[period.accountId] = period;
    }
    return periods;
  }
}
