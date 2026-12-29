import 'package:planact/features/inbox/domain/sms_balance_acceptance.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/presentation/bank_recovery_dialog.dart';

import 'sms_balance_proposal.dart';

import 'package:flutter/material.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/presentation/persian_money_text.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/application/sms_transfer_use_cases.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';
import 'package:planact/features/inbox/presentation/sms_review_editor.dart';

class SmsTransferReview extends StatefulWidget {
  const SmsTransferReview({
    super.key,
    required this.outgoing,
    required this.incoming,
    required this.repository,
    required this.finance,
    required this.inbox,
    this.defaultUnit,
  });
  final InboxSuggestion outgoing;
  final InboxSuggestion incoming;
  final SmsTransferRepository repository;
  final FinanceRepository finance;
  final InboxUseCases inbox;
  final SmsMoneyUnit? defaultUnit;
  @override
  State<SmsTransferReview> createState() => _SmsTransferReviewState();
}

class _SmsTransferReviewState extends State<SmsTransferReview> {
  late InboxSuggestion _outgoing = widget.outgoing;
  late InboxSuggestion _incoming = widget.incoming;
  late InboxSuggestion _expectedOutgoing = widget.outgoing;
  late InboxSuggestion _expectedIncoming = widget.incoming;
  SmsMoneyUnit? _defaultUnit;
  SmsBalanceAcceptance? _outgoingBalance;
  SmsBalanceAcceptance? _incomingBalance;
  List<FinancialAccount> _accounts = [];
  StableId? _from;
  StableId? _to;
  bool _busy = false;
  bool _recovering = false;
  String? _error;
  Set<String>? _recoveryAccounts;

  Future<void> _recover() async {
    if (_busy || _recoveryAccounts == null) return;
    final repository = widget.finance;
    if (repository is! BankRecoveryRepository) return;
    setState(() {
      _busy = true;
      _recovering = true;
    });
    try {
      final recovered = await showBankRecovery(
        context,
        repository as BankRecoveryRepository,
        _recoveryAccounts!,
      );
      if (mounted && recovered) {
        // Do not refresh/rebuild drafts or automatically retry confirmation.
        setState(() {
          _recoveryAccounts = null;
          _error = planActL10n(context).bankRecoveryDone;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _recovering = false;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_defaultUnit != null) return;
    _defaultUnit =
        widget.defaultUnit ??
        (MoneyUnitScope.of(context) == IranianMoneyUnit.toman
            ? SmsMoneyUnit.toman
            : SmsMoneyUnit.rial);
    _outgoing = SmsTransferReviewDraft.propose(_outgoing, _defaultUnit!);
    _incoming = SmsTransferReviewDraft.propose(_incoming, _defaultUnit!);
    _outgoingBalance = SmsBalanceAcceptance.propose(_outgoing, _defaultUnit!);
    _incomingBalance = SmsBalanceAcceptance.propose(_incoming, _defaultUnit!);
  }

  Future<void> _load() async {
    try {
      final accounts = await widget.finance.listAccounts();
      if (!mounted) return;
      setState(() {
        _accounts = accounts
            .where(
              (a) =>
                  a.status == FinancialAccountStatus.active &&
                  a.currency == _outgoing.draft.amount.currency,
            )
            .toList();
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = planActL10n(context).smsTransferRetry);
      }
    }
  }

  Future<void> _refresh() async {
    try {
      final items = await widget.inbox.repository.listSuggestions();
      final outgoing = items.singleWhere((s) => s.id == _outgoing.id);
      final incoming = items.singleWhere((s) => s.id == _incoming.id);
      if (!mounted) return;
      setState(() {
        _expectedOutgoing = outgoing;
        _expectedIncoming = incoming;
        _outgoing = SmsTransferReviewDraft.propose(outgoing, _defaultUnit!);
        _incoming = SmsTransferReviewDraft.propose(incoming, _defaultUnit!);
        _outgoingBalance = SmsBalanceAcceptance.propose(
          _outgoing,
          _defaultUnit!,
        );
        _incomingBalance = SmsBalanceAcceptance.propose(
          _incoming,
          _defaultUnit!,
        );
        _error = null;
      });
      await _load();
    } catch (_) {
      if (mounted) {
        setState(() => _error = planActL10n(context).smsTransferRetry);
      }
    }
  }

  Future<void> _edit(InboxSuggestion item) async {
    final changed = await showModalBottomSheet<TransactionDraft>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (_) => SmsReviewEditor(
        suggestion: item,
        inbox: widget.inbox,
        localOnly: true,
      ),
    );
    if (changed != null && mounted) {
      setState(() {
        final reviewed = SmsTransferReviewDraft.withDraft(item, changed);
        if (item.id == _outgoing.id) {
          _outgoing = reviewed;
          if (_outgoingBalance?.timeSource != TransactionDateSource.reviewer) {
            final proposal = SmsBalanceAcceptance.propose(
              reviewed,
              _defaultUnit!,
            );
            if (proposal != null) {
              _outgoingBalance = SmsBalanceAcceptance(
                unit: _outgoingBalance?.unit ?? proposal.unit,
                time: proposal.acceptedTime,
                timeSource: proposal.timeSource,
              );
            }
          }
        } else {
          _incoming = reviewed;
          if (_incomingBalance?.timeSource != TransactionDateSource.reviewer) {
            final proposal = SmsBalanceAcceptance.propose(
              reviewed,
              _defaultUnit!,
            );
            if (proposal != null) {
              _incomingBalance = SmsBalanceAcceptance(
                unit: _incomingBalance?.unit ?? proposal.unit,
                time: proposal.acceptedTime,
                timeSource: proposal.timeSource,
              );
            }
          }
        }
      });
    }
  }

  Future<void> _save({bool dismiss = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (dismiss) {
        await SmsTransferUseCases(widget.repository)
            .dismiss(_expectedOutgoing, _expectedIncoming);
      } else {
        await SmsTransferUseCases(widget.repository).confirm(
          SmsTransferRequest(
            expectedOutgoing: _expectedOutgoing,
            expectedIncoming: _expectedIncoming,
            outgoing: _outgoing,
            incoming: _incoming,
            fromAccountId: _from!,
            toAccountId: _to!,
            outgoingBalanceAcceptance: _outgoingBalance,
            incomingBalanceAcceptance: _incomingBalance,
          ),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is BankReportReviewRequired
              ? planActL10n(context).bankReportReviewRequired
              : error is BankRecoveryRequired
              ? error.message
              : planActL10n(context).smsTransferRetry;
          _recoveryAccounts = error is BankRecoveryRequired
              ? error.accountIds
              : null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<Widget> _provenance(InboxSuggestion item, InboxSuggestion original) => [
    if (item.draft.dateSource == TransactionDateSource.receipt)
      Text(planActL10n(context).smsTransferReceiptProposal),
    if (original.draft.currencyEvidence?.requiresSelection == true &&
        item.draft.currencyEvidence?.effectiveUnit == _defaultUnit)
      Text(
        planActL10n(context).smsTransferDefaultUnitProposal(
          item.draft.currencyEvidence!.effectiveUnit!.label,
        ),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    final outgoingTime = SmsTransferPairing.reviewedTime(_outgoing);
    final incomingTime = SmsTransferPairing.reviewedTime(_incoming);
    final resolved =
        SmsTransferPairing.counterparts(_outgoing, _incoming) &&
        _outgoing.draft.direction == TransactionDirection.outgoing &&
        SmsTransferPairing.resolved(_outgoing) &&
        SmsTransferPairing.resolved(_incoming) &&
        SmsTransferPairing.reviewedTime(_outgoing) != null &&
        SmsTransferPairing.reviewedTime(_incoming) != null &&
        _outgoing.draft.amount == _incoming.draft.amount;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(l10n.smsTransferTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.smsTransferNoFee),
            const SizedBox(height: PlanActSpacing.md),
            Text(
              '${l10n.smsTransferFrom}: ${outgoingTime == null ? l10n.smsTransferResolvedRequired : smsReviewTimestamp(outgoingTime)}',
            ),
            Text(
              PersianMoneyText.money(
                _outgoing.draft.amount,
                unit:
                    _outgoing.draft.currencyEvidence?.effectiveUnit ==
                        SmsMoneyUnit.toman
                    ? IranianMoneyUnit.toman
                    : IranianMoneyUnit.rial,
              ),
            ),
            ..._provenance(_outgoing, _expectedOutgoing),
            if (_outgoingBalance != null)
              SmsBalanceProposal(
                item: _outgoing,
                value: _outgoingBalance!,
                busy: _busy,
                onChanged: (value) => setState(() => _outgoingBalance = value),
              ),
            ExpansionTile(
              title: Text(l10n.smsReviewEditorBuildChildren),
              children: [SmsOriginalEvidence(suggestion: _outgoing)],
            ),
            TextButton(
              onPressed: _busy ? null : () => _edit(_outgoing),
              child: Text(l10n.inboxPageBuildLabel5),
            ),
            DropdownButtonFormField<StableId>(
              key: ValueKey('from:$_from'),
              initialValue: _accounts.any((a) => a.id == _from) ? _from : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.smsTransferFrom),
              items: [
                for (final a in _accounts)
                  DropdownMenuItem(value: a.id, child: Text(a.name)),
              ],
              onChanged: _busy ? null : (v) => setState(() => _from = v),
            ),
            const SizedBox(height: PlanActSpacing.md),
            Text(
              '${l10n.smsTransferTo}: ${incomingTime == null ? l10n.smsTransferResolvedRequired : smsReviewTimestamp(incomingTime)}',
            ),
            Text(
              PersianMoneyText.money(
                _incoming.draft.amount,
                unit:
                    _incoming.draft.currencyEvidence?.effectiveUnit ==
                        SmsMoneyUnit.toman
                    ? IranianMoneyUnit.toman
                    : IranianMoneyUnit.rial,
              ),
            ),
            ..._provenance(_incoming, _expectedIncoming),
            if (_incomingBalance != null)
              SmsBalanceProposal(
                item: _incoming,
                value: _incomingBalance!,
                busy: _busy,
                onChanged: (value) => setState(() => _incomingBalance = value),
              ),
            ExpansionTile(
              title: Text(l10n.smsReviewEditorBuildChildren),
              children: [SmsOriginalEvidence(suggestion: _incoming)],
            ),
            TextButton(
              onPressed: _busy ? null : () => _edit(_incoming),
              child: Text(l10n.inboxPageBuildLabel5),
            ),
            DropdownButtonFormField<StableId>(
              key: ValueKey('to:$_to'),
              initialValue: _accounts.any((a) => a.id == _to) ? _to : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.smsTransferTo),
              items: [
                for (final a in _accounts)
                  DropdownMenuItem(value: a.id, child: Text(a.name)),
              ],
              onChanged: _busy ? null : (v) => setState(() => _to = v),
            ),
            if (!resolved) Text(l10n.smsTransferResolvedRequired),
            if (_busy && !_recovering) const LinearProgressIndicator(),
            if (_recoveryAccounts != null &&
                widget.finance is BankRecoveryRepository)
              TextButton(
                onPressed: _busy ? null : _recover,
                child: Text(l10n.bankRecoveryReview),
              ),
            if (_error != null && _recoveryAccounts == null)
              TextButton(
                onPressed: _busy ? null : _refresh,
                child: Text(l10n.smsTransferRefresh),
              ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: _busy ? null : () => _save(dismiss: true),
            child: Text(l10n.smsTransferDismiss),
          ),
          FilledButton(
            onPressed:
                _busy ||
                    !resolved ||
                    _from == null ||
                    _to == null ||
                    _from == _to ||
                    !_accounts.any((a) => a.id == _from) ||
                    !_accounts.any((a) => a.id == _to)
                ? null
                : () => _save(),
            child: Text(l10n.smsTransferConfirm),
          ),
        ],
      ),
    );
  }
}
