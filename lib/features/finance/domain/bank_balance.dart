import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/money/signed_int64.dart';

/// A blocked operation is not permission to reverse or retry it automatically.
class BankRecoveryRequired extends ValidationError {
  const BankRecoveryRequired(super.message, this.accountIds);
  final Set<String> accountIds;
}

enum BankReportLinkViolation {
  missingOrAmbiguousEntry,
  wrongAccount,
  afterReportBoundary,
}

/// Evidence review (and, where required, dependency recovery) is explicit.
class BankReportReviewRequired extends ValidationError {
  const BankReportReviewRequired(this.observationIds, this.violations)
    : super(
        'زمان گزارش و تراکنش پیوندخورده سازگار نیست؛ اطلاعات گزارش را بررسی کنید و در صورت نیاز ابتدا وابستگی‌های تطبیق را بازیابی کنید.',
      );
  final Set<String> observationIds;
  final Set<BankReportLinkViolation> violations;
}

class BankRecoveryDecision {
  const BankRecoveryDecision({
    required this.entry,
    required this.observationId,
    required this.through,
    required this.reason,
  });
  final AccountEntry entry;
  final String observationId;
  final DateTime through;
  final BankReconciliationReason reason;
}

class BankRecoveryPreview {
  const BankRecoveryPreview({
    required this.accounts,
    required this.tokens,
    required this.decisions,
  });
  final List<FinancialAccount> accounts;
  final Map<String, String> tokens;

  /// Newest report boundary first, across every involved account.
  final List<BankRecoveryDecision> decisions;
}

abstract interface class BankRecoveryRepository {
  Future<BankRecoveryPreview> previewBankRecovery(Set<String> accountIds);
  Future<void> recoverBankReconciliations(BankRecoveryPreview expected);
}

/// A bank observation is historical evidence, never a mutable ledger balance.
class BankBalanceObservation {
  const BankBalanceObservation({
    required this.id,
    required this.entryId,
    required this.accountId,
    required this.irr,
    required this.sourceAmount,
    required this.sourceUnit,
    required this.transactionTime,
    this.revision = 0,
    this.active = true,
  });

  final String id;
  final String entryId;
  final String accountId;
  final int? irr;
  final int sourceAmount;
  final String? sourceUnit;
  final DateTime? transactionTime;
  final int revision;
  final bool active;
  bool get complete => irr != null && transactionTime != null;

  Map<String, dynamic> toJson() => {
    'version': 1,
    'revision': revision,
    'active': active,
    'id': id,
    'entryId': entryId,
    'accountId': accountId,
    'irr': irr,
    'sourceAmount': sourceAmount,
    'sourceUnit': sourceUnit,
    'transactionTime': transactionTime?.toUtc().toIso8601String(),
  };

  factory BankBalanceObservation.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) throw StateError('Unsupported bank observation');
    return BankBalanceObservation(
      id: json['id'] as String,
      entryId: json['entryId'] as String,
      accountId: json['accountId'] as String,
      revision: json['revision'] as int? ?? 0,
      active: json['active'] as bool? ?? true,
      irr: json['irr'] as int?,
      sourceAmount: json['sourceAmount'] as int,
      sourceUnit: json['sourceUnit'] as String?,
      transactionTime: json['transactionTime'] == null
          ? null
          : DateTime.parse(json['transactionTime'] as String),
    );
  }
}

/// Review is evidence-only: it never reverses or replaces a ledger entry.
abstract interface class BankObservationReviewRepository {
  Future<void> reviewBankObservation({
    required BankBalanceObservation expected,
    required String accountId,
    required int sourceAmount,
    required String? sourceUnit,
    required DateTime? transactionTime,
    required bool active,
  });
}

enum BankReconciliationReason { knownFee, unknownAdjustment }

class BankBalanceSnapshot {
  const BankBalanceSnapshot({
    required this.accountId,
    required this.latest,
    required this.ambiguous,
    required this.ledgerAtReport,
    required this.token,
    required this.activeReconciliation,
    this.observations = const [],
    this.accountName,
    this.periodRevision = 0,
    this.excludedObservationIds = const {},
    this.reportLinkViolations = const {},
    this.subsequentLedgerEffect = 0,
    this.subsequentEntryCount = 0,
    this.currentLedger = 0,
  });
  final Map<String, BankReportLinkViolation> reportLinkViolations;
  final int subsequentLedgerEffect;
  final int subsequentEntryCount;
  final int currentLedger;
  int? get predictedCurrentAfterReconciliation => latest?.irr == null
      ? null
      : trySignedInt64(
          BigInt.from(latest!.irr!) + BigInt.from(subsequentLedgerEffect),
        );
  final int periodRevision;
  final Set<String> excludedObservationIds;
  final String? accountName;
  final List<BankBalanceObservation> observations;
  final String accountId;
  final BankBalanceObservation? latest;
  final bool ambiguous;
  final int ledgerAtReport;
  final String token;
  final bool activeReconciliation;
  int? get difference => latest?.irr == null
      ? null
      : trySignedInt64(BigInt.from(latest!.irr!) - BigInt.from(ledgerAtReport));
  bool get canReconcile =>
      latest?.transactionTime != null &&
      !ambiguous &&
      reportLinkViolations.isEmpty &&
      !activeReconciliation &&
      difference != null &&
      difference != 0;
}

BankBalanceSnapshot projectBankBalance({
  required String accountId,
  required List<BankBalanceObservation> observations,
  required List<AccountEntry> entries,
  required String token,
  required bool activeReconciliation,
  String? accountName,
  int periodRevision = 0,
  Set<String> excludedObservationIds = const {},
}) {
  final own = observations
      .where(
        (o) =>
            o.accountId == accountId &&
            o.active &&
            !excludedObservationIds.contains(o.id),
      )
      .toList();
  final reliable = own.where((o) => o.complete).toList()
    ..sort((a, b) {
      final time = b.transactionTime!.compareTo(a.transactionTime!);
      return time != 0 ? time : a.id.compareTo(b.id);
    });
  final candidate = reliable.firstOrNull;
  // Equal source instants and equal canonical amounts agree. Stable identity is
  // only a representative, never evidence that one tied report happened later.
  final conflicting =
      candidate != null &&
      reliable.any(
        (o) =>
            o.transactionTime!.isAtSameMomentAs(candidate.transactionTime!) &&
            o.irr != candidate.irr,
      );
  final latest = conflicting ? null : candidate;
  // Incomplete active evidence may be newer; never infer its time or unit.
  final ambiguous = own.any((o) => !o.complete) || conflicting;
  // Reconciliation compares corrected history, not historical cash reporting.
  // A later reversal therefore cancels its original effect at the boundary.
  final originals = {for (final entry in entries) entry.id.value: entry};
  // Every agreeing latest report must have an unambiguous linked transaction.
  // A representative ID must not hide an inconsistent tied report.
  final violations = <String, BankReportLinkViolation>{};
  if (latest != null) {
    for (final report in reliable.where(
      (o) => o.transactionTime!.isAtSameMomentAs(latest.transactionTime!),
    )) {
      final linked = entries
          .where((e) => e.id.value == report.entryId)
          .toList();
      if (linked.length != 1) {
        violations[report.id] = BankReportLinkViolation.missingOrAmbiguousEntry;
      } else if (linked.single.accountId.value != report.accountId) {
        violations[report.id] = BankReportLinkViolation.wrongAccount;
      } else if (linked.single.occurredAt.isAfter(report.transactionTime!)) {
        violations[report.id] = BankReportLinkViolation.afterReportBoundary;
      }
    }
  }
  BigInt effect(AccountEntry e) =>
      (e.type == AccountEntryType.expense ||
          e.type == AccountEntryType.transferOut)
      ? -BigInt.from(e.amount.minorUnits)
      : BigInt.from(e.amount.minorUnits);
  final ownEntries = entries
      .where((e) => e.accountId.value == accountId)
      .toList();
  final currentLedger = checkedSignedInt64(
    ownEntries.fold<BigInt>(BigInt.zero, (sum, e) => sum + effect(e)),
  );
  final atReport = latest == null
      ? 0
      : checkedSignedInt64(
          entries
              .where((e) {
                final effectiveTime = e.type == AccountEntryType.reversal
                    ? originals[e.referenceId]?.occurredAt ?? e.occurredAt
                    : e.occurredAt;
                return e.accountId.value == accountId &&
                    !effectiveTime.isAfter(latest.transactionTime!);
              })
              .fold<BigInt>(BigInt.zero, (sum, e) {
                final amount = BigInt.from(e.amount.minorUnits);
                return sum +
                    (e.type == AccountEntryType.expense ||
                            e.type == AccountEntryType.transferOut
                        ? -amount
                        : amount);
              }),
        );
  return BankBalanceSnapshot(
    accountName: accountName,
    periodRevision: periodRevision,
    excludedObservationIds: excludedObservationIds,
    accountId: accountId,
    observations: observations.where((o) => o.accountId == accountId).toList(),
    latest: latest,
    ambiguous: ambiguous,
    ledgerAtReport: atReport,
    token: token,
    activeReconciliation: activeReconciliation,
    reportLinkViolations: Map.unmodifiable(violations),
    currentLedger: currentLedger,
    subsequentLedgerEffect: latest == null
        ? 0
        : checkedSignedInt64(
            BigInt.from(currentLedger) - BigInt.from(atReport),
          ),
    subsequentEntryCount: latest == null
        ? 0
        : ownEntries.where((e) {
            final effectiveTime = e.type == AccountEntryType.reversal
                ? originals[e.referenceId]?.occurredAt ?? e.occurredAt
                : e.occurredAt;
            return effectiveTime.isAfter(latest.transactionTime!);
          }).length,
  );
}

/// Optional coherent batch read using an already loaded complete ledger.
abstract interface class BatchBankBalanceRepository {
  Future<Map<String, BankBalanceSnapshot>> bankBalances(
    Set<String> accountIds, {
    required List<AccountEntry> entries,
  });
}

abstract interface class BankBalanceRepository {
  Future<BankBalanceSnapshot> bankBalance(String accountId);
  Future<AccountEntry> reconcileBankBalance(
    BankBalanceSnapshot expected,
    BankReconciliationReason reason,
  );
}
