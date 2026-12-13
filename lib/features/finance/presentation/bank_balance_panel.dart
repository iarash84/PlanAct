import 'package:flutter/material.dart';
import 'package:planact/features/finance/domain/bank_comparison_period.dart';
import 'package:planact/features/finance/presentation/bank_comparison_period_dialog.dart';
import 'package:planact/features/finance/presentation/bank_recovery_dialog.dart';
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/presentation/bank_observation_review.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/core/presentation/persian_money_text.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';

class BankBalancePanel extends StatefulWidget {
  const BankBalancePanel({
    super.key,
    required this.snapshot,
    required this.repository,
    required this.onChanged,
    required this.enabled,
  });
  final BankBalanceSnapshot snapshot;
  final BankBalanceRepository repository;
  final Future<void> Function() onChanged;
  final bool enabled;
  @override
  State<BankBalancePanel> createState() => BankBalancePanelState();
}

class BankBalancePanelState extends State<BankBalancePanel> {
  bool _busy = false;
  bool _refreshPending = false;
  final Set<String> _retiredTokens = {};
  bool get _stale => _retiredTokens.contains(widget.snapshot.token);

  Future<void> _refreshAfterCommit({bool retireSnapshot = true}) async {
    if (retireSnapshot) _retiredTokens.add(widget.snapshot.token);
    if (mounted) setState(() => _refreshPending = true);
    try {
      await widget.onChanged();
      if (mounted) setState(() => _refreshPending = false);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(planActL10n(context).bankSavedRefreshFailed)),
        );
      }
    }
  }

  Future<void> _retryRefresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _refreshAfterCommit(retireSnapshot: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<Widget> _currentProjection(BankBalanceSnapshot snapshot) {
    final l10n = planActL10n(context);
    return [
      Text(l10n.bankCurrentLedger(_money(snapshot.currentLedger))),
      if (snapshot.latest != null) ...[
        Text(
          l10n.bankSubsequentEffect(
            PersianNumbers.format(snapshot.subsequentEntryCount),
            _money(snapshot.subsequentLedgerEffect),
          ),
        ),
        if (snapshot.predictedCurrentAfterReconciliation case final predicted?)
          Text(l10n.bankPredictedCurrent(_money(predicted))),
        Text(l10n.bankHistoricalReportHelp),
      ],
    ];
  }

  List<Widget> _linkDiagnostics(BankBalanceSnapshot snapshot) {
    if (snapshot.reportLinkViolations.isEmpty) return [];
    final l10n = planActL10n(context);
    return [
      Text(l10n.bankReportReviewRequired),
      for (final issue in snapshot.reportLinkViolations.entries)
        Text(
          '${issue.key}: ${switch (issue.value) {
            BankReportLinkViolation.missingOrAmbiguousEntry => l10n.bankLinkMissing,
            BankReportLinkViolation.wrongAccount => l10n.bankLinkWrongAccount,
            BankReportLinkViolation.afterReportBoundary => l10n.bankLinkAfterReport,
          }}',
        ),
    ];
  }

  String _money(int amount) => PersianMoneyText.money(
    Money(minorUnits: amount, currency: 'IRR'),
    unit: MoneyUnitScope.of(context),
    isolateNumber: true,
  );
  String _time(DateTime value) {
    final local = value.toLocal();
    final date = JalaliDate.fromDateTime(local);
    return '${PersianDateFormatter.date(date)} ${PersianNumbers.format(date.year)} · ${PersianNumbers.format(local.hour.toString().padLeft(2, '0'))}:${PersianNumbers.format(local.minute.toString().padLeft(2, '0'))}';
  }

  Future<void> _evidence(BankBalanceObservation observation) async {
    final repository = widget.repository;
    if (repository is! BankObservationReviewRepository ||
        repository is! FinanceRepository) {
      return;
    }
    final l10n = planActL10n(context);
    setState(() => _busy = true);
    try {
      final accounts = await (repository as FinanceRepository).listAccounts();
      if (!mounted) return;
      setState(() => _busy = false);
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => BankObservationReview(
          observation: observation,
          repository: repository as BankObservationReviewRepository,
          accounts: accounts,
        ),
      );
      if (saved == true && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.bankEvidenceSaved)));
        await _refreshAfterCommit();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AppError ? error.message : l10n.bankBalanceFailure,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> showHistory() async {
    if (_busy) return;
    final l10n = planActL10n(context);
    setState(() => _busy = true);
    try {
      var snapshot = await widget.repository.bankBalance(
        widget.snapshot.accountId,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      var refreshing = false;
      var visibleCount = 20;
      List<BankBalanceObservation> ordered() =>
          [...snapshot.observations]..sort((a, b) {
            final at = a.transactionTime;
            final bt = b.transactionTime;
            if (at == null) return bt == null ? a.id.compareTo(b.id) : 1;
            if (bt == null) return -1;
            final time = bt.compareTo(at);
            return time != 0 ? time : a.id.compareTo(b.id);
          });
      var observations = ordered();
      await showDialog<void>(
        context: context,
        builder: (historyContext) => StatefulBuilder(
          builder: (context, update) => Dialog.fullscreen(
            child: Scaffold(
              appBar: AppBar(
                title: Text(l10n.bankBalanceHistory),
                leading: CloseButton(
                  onPressed: refreshing ? null : () => Navigator.pop(context),
                ),
              ),
              body: ListView.builder(
                itemCount: visibleCount < observations.length
                    ? visibleCount + 1
                    : observations.length,
                itemBuilder: (context, index) {
                  if (index == visibleCount) {
                    return TextButton(
                      key: const ValueKey('bank-history-more'),
                      onPressed: refreshing
                          ? null
                          : () => update(() => visibleCount += 20),
                      child: Text(l10n.bankBalanceHistoryMore),
                    );
                  }
                  final evidence = observations[index];
                  return ListTile(
                    key: ValueKey('bank-report:${evidence.id}'),
                    title: Text(
                      evidence.active
                          ? evidence.complete
                                ? _money(evidence.irr!)
                                : l10n.bankEvidenceIncomplete
                          : l10n.bankEvidenceInactive,
                    ),
                    subtitle: Text(
                      [
                        evidence.transactionTime == null
                            ? l10n.bankEvidenceIncomplete
                            : _time(evidence.transactionTime!),
                        if (snapshot.excludedObservationIds.contains(
                          evidence.id,
                        ))
                          l10n.bankPeriodExcluded,
                      ].join('\n'),
                    ),
                    trailing: IconButton(
                      tooltip: l10n.bankEvidenceReview,
                      icon: const Icon(Icons.edit_outlined),
                      onPressed:
                          refreshing ||
                              !widget.enabled ||
                              widget.repository
                                  is! BankObservationReviewRepository
                          ? null
                          : () async {
                              update(() => refreshing = true);
                              try {
                                await _evidence(evidence);
                                final fresh = await widget.repository
                                    .bankBalance(widget.snapshot.accountId);
                                if (historyContext.mounted) {
                                  update(() {
                                    snapshot = fresh;
                                    observations = ordered();
                                  });
                                }
                              } catch (_) {
                                if (mounted) {
                                  ScaffoldMessenger.of(this.context)
                                      .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            l10n.bankSavedRefreshFailed,
                                          ),
                                        ),
                                      );
                                }
                              } finally {
                                if (historyContext.mounted) {
                                  update(() => refreshing = false);
                                }
                              }
                            },
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.bankBalanceFailure)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> startComparisonPeriod() async {
    final repository = widget.repository;
    if (_busy ||
        !widget.enabled ||
        _stale ||
        repository is! BankComparisonPeriodRepository) {
      return;
    }
    try {
      final saved = await showBankComparisonPeriod(
        context,
        repository as BankComparisonPeriodRepository,
        widget.snapshot.accountId,
      );
      if (saved && mounted) {
        setState(() => _busy = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(planActL10n(context).bankPeriodSaved)),
        );
        await _refreshAfterCommit();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _hasIncompleteEvidence => widget.snapshot.observations.any(
    (o) =>
        o.active &&
        !o.complete &&
        !widget.snapshot.excludedObservationIds.contains(o.id),
  );

  Future<void> showComparison() async {
    if (_busy) return;
    final l10n = planActL10n(context);
    final snapshot = widget.snapshot;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.bankBalanceReconcile),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(snapshot.accountName ?? snapshot.accountId),
              Text(l10n.bankComparisonReadOnly),
              if (snapshot.latest == null && !snapshot.ambiguous)
                Text(
                  snapshot.periodRevision > 0
                      ? l10n.bankPeriodWaiting
                      : l10n.bankEvidenceMissing,
                ),
              if (snapshot.ambiguous)
                Text(
                  _hasIncompleteEvidence
                      ? l10n.bankEvidenceIncomplete
                      : l10n.bankBalanceAmbiguous,
                ),
              if (snapshot.latest case final report?) ...[
                Text('${l10n.bankBalanceReported}: ${_money(report.irr!)}'),
                Text(_time(report.transactionTime!)),
                Text(
                  '${l10n.bankBalanceLedgerAtReport}: ${_money(snapshot.ledgerAtReport)}',
                ),
              ],
              if (snapshot.difference case final difference?
                  when !snapshot.ambiguous)
                Text(
                  difference == 0
                      ? l10n.bankBalanceEqual
                      : difference < 0
                      ? l10n.bankBalanceBankLower(_money(-difference))
                      : l10n.bankBalanceBankHigher(_money(difference)),
                ),
              ..._currentProjection(snapshot),
              ..._linkDiagnostics(snapshot),
              if (snapshot.reportLinkViolations.isNotEmpty)
                TextButton.icon(
                  onPressed: _busy ? null : showHistory,
                  icon: const Icon(Icons.manage_search_outlined),
                  label: Text(l10n.bankBalanceHistory),
                ),
              if (snapshot.activeReconciliation)
                Text(l10n.bankBalanceAlreadyReconciled),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: widget.enabled && !_stale && snapshot.canReconcile
                ? () => Navigator.pop(context, true)
                : null,
            child: Text(l10n.bankBalanceConfirm),
          ),
        ],
      ),
    );
    if (proceed == true && mounted) await _review();
  }

  Future<void> _recover() async {
    final repository = widget.repository;
    if (_busy || _stale || repository is! BankRecoveryRepository) return;
    try {
      final saved = await showBankRecovery(
        context,
        repository as BankRecoveryRepository,
        {widget.snapshot.accountId},
      );
      if (saved && mounted) {
        setState(() => _busy = true);
        await _refreshAfterCommit();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _review() async {
    if (_busy || _stale || !widget.snapshot.canReconcile) return;
    final l10n = planActL10n(context);
    BankReconciliationReason? reason;
    var missingTransaction = false;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(l10n.bankBalanceReconcile),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.bankBalanceDisclosure),
                Text(widget.snapshot.accountName ?? widget.snapshot.accountId),
                Text(
                  '${l10n.bankRecoverySource}: ${widget.snapshot.latest!.id}',
                ),
                Text(
                  '${l10n.bankRecoveryEntry}: ${widget.snapshot.latest!.entryId}',
                ),
                Text(_time(widget.snapshot.latest!.transactionTime!)),
                Text(
                  '${l10n.bankBalanceReported}: ${_money(widget.snapshot.latest!.irr!)}',
                ),
                Text(
                  '${l10n.bankBalanceLedgerAtReport}: ${_money(widget.snapshot.ledgerAtReport)}',
                ),
                Text(
                  widget.snapshot.difference! < 0
                      ? l10n.bankBalanceBankLower(
                          _money(-widget.snapshot.difference!),
                        )
                      : l10n.bankBalanceBankHigher(
                          _money(widget.snapshot.difference!),
                        ),
                ),
                ..._currentProjection(widget.snapshot),
                ..._linkDiagnostics(widget.snapshot),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.bankBalanceMissingTransaction),
                  value: missingTransaction,
                  onChanged: (value) => update(() {
                    missingTransaction = value!;
                    reason = null;
                  }),
                ),
                if (missingTransaction)
                  Text(l10n.bankBalanceTransactionGuidance),
                if (!missingTransaction)
                  DropdownButton<BankReconciliationReason>(
                    isExpanded: true,
                    itemHeight: null,
                    value: reason,
                    hint: Text(
                      l10n.bankBalanceReason,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    selectedItemBuilder: (context) => [
                      if (widget.snapshot.difference! < 0)
                        Text(
                          l10n.bankBalanceKnownFee,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      Text(
                        l10n.bankBalanceUnknownAdjustment,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    items: [
                      if (widget.snapshot.difference! < 0)
                        DropdownMenuItem(
                          value: BankReconciliationReason.knownFee,
                          child: Text(l10n.bankBalanceKnownFee),
                        ),
                      DropdownMenuItem(
                        value: BankReconciliationReason.unknownAdjustment,
                        child: Text(l10n.bankBalanceUnknownAdjustment),
                      ),
                    ],
                    onChanged: (value) => update(() => reason = value),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: reason == null
                  ? null
                  : () => Navigator.pop(context, true),
              child: Text(
                reason == BankReconciliationReason.knownFee
                    ? l10n.bankBalanceRegisterFee
                    : reason == BankReconciliationReason.unknownAdjustment
                    ? l10n.bankBalanceRegisterAdjustment
                    : l10n.bankBalanceConfirm,
              ),
            ),
          ],
        ),
      ),
    );
    if (approved != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.repository.reconcileBankBalance(widget.snapshot, reason!);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.bankBalanceSaved)));
        await _refreshAfterCommit();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is BankReportReviewRequired
                  ? l10n.bankReportReviewRequired
                  : error is AppError
                  ? error.message
                  : l10n.bankBalanceFailure,
            ),
            action: error is BankReportReviewRequired
                ? SnackBarAction(
                    label: l10n.bankBalanceHistory,
                    onPressed: showHistory,
                  )
                : null,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    final snapshot = widget.snapshot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.bankBalanceReported,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (snapshot.latest case final observation?) ...[
          Text(_money(observation.irr!)),
          Text(_time(observation.transactionTime!)),
        ],
        if (snapshot.observations.isEmpty &&
            snapshot.latest == null &&
            snapshot.periodRevision == 0 &&
            !snapshot.ambiguous)
          Text(l10n.bankEvidenceMissing),
        if (snapshot.ambiguous)
          Text(
            _hasIncompleteEvidence
                ? l10n.bankEvidenceIncomplete
                : l10n.bankBalanceAmbiguous,
          ),
        if (snapshot.periodRevision > 0 &&
            snapshot.latest == null &&
            !snapshot.ambiguous)
          Text(l10n.bankPeriodWaiting),
        Text(l10n.bankBalanceComparisonHelp),
        if (snapshot.latest != null && !snapshot.ambiguous) ...[
          Text(
            '${l10n.bankBalanceLedgerAtReport}: ${_money(snapshot.ledgerAtReport)}',
          ),
          if (snapshot.difference case final difference?)
            Text(
              difference == 0
                  ? l10n.bankBalanceEqual
                  : difference < 0
                  ? l10n.bankBalanceBankLower(_money(-difference))
                  : l10n.bankBalanceBankHigher(_money(difference)),
            ),
        ],
        ..._linkDiagnostics(snapshot),
        if (_refreshPending || _stale)
          TextButton.icon(
            key: const ValueKey('bank-refresh-only'),
            onPressed: _busy ? null : _retryRefresh,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.commonRetry),
          ),
        if (snapshot.activeReconciliation)
          Text(l10n.bankBalanceAlreadyReconciled),
        TextButton.icon(
          onPressed: _busy ? null : showComparison,
          icon: const Icon(Icons.balance_outlined),
          label: Text(l10n.bankBalanceReconcile),
        ),
        if ((snapshot.activeReconciliation ||
                snapshot.periodRevision > 0 ||
                snapshot.reportLinkViolations.isNotEmpty) &&
            widget.repository is BankRecoveryRepository)
          TextButton.icon(
            onPressed: _busy || !widget.enabled ? null : _recover,
            icon: const Icon(Icons.history_outlined),
            label: Text(l10n.bankRecoveryReview),
          ),
        if (_busy) const LinearProgressIndicator(),
      ],
    );
  }
}
