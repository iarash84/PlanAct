import 'dart:convert';

import 'package:planact/features/finance/domain/bank_balance.dart';

/// Membership uses durable identities and actual source ordering, not wall time.
class BankComparisonPeriod {
  const BankComparisonPeriod({
    required this.accountId,
    required this.revision,
    required this.observationIds,
    required this.inboxIds,
    required this.sourceIdentities,
    required this.through,
  });
  final String accountId;
  final int revision;
  final Set<String> observationIds;
  final Set<String> inboxIds;
  final Set<String> sourceIdentities;
  final DateTime? through;

  bool includes(BankBalanceObservation observation, {String? sourceIdentity}) =>
      !observationIds.contains(observation.id) &&
      !inboxIds.contains(observation.id) &&
      (sourceIdentity == null || !sourceIdentities.contains(sourceIdentity)) &&
      (through == null ||
          observation.transactionTime == null ||
          observation.transactionTime!.isAfter(through!));

  Map<String, dynamic> toJson() => {
    'version': 1,
    'accountId': accountId,
    'revision': revision,
    'observationIds': observationIds.toList()..sort(),
    'inboxIds': inboxIds.toList()..sort(),
    'sourceIdentities': sourceIdentities.toList()..sort(),
    'through': through?.toUtc().toIso8601String(),
  };

  factory BankComparisonPeriod.fromJson(Map<String, dynamic> json) {
    const keys = {
      'version',
      'accountId',
      'revision',
      'observationIds',
      'inboxIds',
      'sourceIdentities',
      'through',
    };
    if (json.keys.toSet().difference(keys).isNotEmpty ||
        keys.difference(json.keys.toSet()).isNotEmpty ||
        json['version'] is! int ||
        json['version'] != 1 ||
        json['accountId'] is! String ||
        (json['accountId'] as String).isEmpty ||
        json['revision'] is! int ||
        (json['revision'] as int) < 1) {
      throw const FormatException('Invalid bank comparison period');
    }
    Set<String> ids(String key) {
      final value = json[key];
      if (value is! List ||
          value.any((e) => e is! String || e.isEmpty) ||
          value.toSet().length != value.length) {
        throw const FormatException('Invalid comparison identities');
      }
      return Set.unmodifiable(value.cast<String>());
    }

    final sources = ids('sourceIdentities');
    for (final source in sources) {
      final value = jsonDecode(source);
      if (value is! List ||
          value.length != 2 ||
          value[0] is! int ||
          (value[0] as int) < 0 ||
          value[1] is! String ||
          (value[1] as String).isEmpty ||
          jsonEncode(value) != source) {
        throw const FormatException('Invalid comparison source identity');
      }
    }
    final rawTime = json['through'];
    final time = rawTime == null ? null : DateTime.parse(rawTime as String);
    if (time != null && (!time.isUtc || time.toIso8601String() != rawTime)) {
      throw const FormatException('Invalid source boundary');
    }
    return BankComparisonPeriod(
      accountId: json['accountId'] as String,
      revision: json['revision'] as int,
      observationIds: ids('observationIds'),
      inboxIds: ids('inboxIds'),
      sourceIdentities: sources,
      through: time,
    );
  }
}

class BankComparisonPeriodPreview {
  const BankComparisonPeriodPreview({
    required this.accountName,
    required this.period,
    required this.token,
  });
  final String accountName;
  final BankComparisonPeriod period;
  final String token;
}

abstract interface class BankComparisonPeriodRepository {
  Future<BankComparisonPeriodPreview> previewBankComparisonPeriod(
    String accountId,
  );
  Future<void> startBankComparisonPeriod(BankComparisonPeriodPreview expected);
}
