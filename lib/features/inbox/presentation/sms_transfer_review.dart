import 'package:flutter/material.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/presentation/persian_money_text.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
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
  });
  final InboxSuggestion outgoing;
  final InboxSuggestion incoming;
  final SmsTransferRepository repository;
  final FinanceRepository finance;
  final InboxUseCases inbox;
  @override
  State<SmsTransferReview> createState() => _SmsTransferReviewState();
}

class _SmsTransferReviewState extends State<SmsTransferReview> {
  late InboxSuggestion _outgoing = widget.outgoing;
  late InboxSuggestion _incoming = widget.incoming;
  List<FinancialAccount> _accounts = [];
  StableId? _from;
  StableId? _to;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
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
        _from ??= SmsTransferPairing.exactAccount(_outgoing, _accounts)?.id;
        _to ??= SmsTransferPairing.exactAccount(_incoming, _accounts)?.id;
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
        _outgoing = outgoing;
        _incoming = incoming;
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
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (_) => SmsReviewEditor(suggestion: item, inbox: widget.inbox),
    );
    if (changed == true) await _refresh();
  }

  Future<void> _save({bool dismiss = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (dismiss) {
        await SmsTransferUseCases(widget.repository)
            .dismiss(_outgoing, _incoming);
      } else {
        await SmsTransferUseCases(widget.repository).confirm(
          SmsTransferRequest(
            outgoing: _outgoing,
            incoming: _incoming,
            fromAccountId: _from!,
            toAccountId: _to!,
          ),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _error = planActL10n(context).smsTransferRetry);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    final outgoingTime = SmsTransferPairing.sourceTime(_outgoing);
    final incomingTime = SmsTransferPairing.sourceTime(_incoming);
    final resolved =
        SmsTransferPairing.counterparts(_outgoing, _incoming) &&
        _outgoing.draft.direction == TransactionDirection.outgoing &&
        SmsTransferPairing.resolved(_outgoing) &&
        SmsTransferPairing.resolved(_incoming) &&
        SmsTransferPairing.sourceTime(_outgoing) != null &&
        SmsTransferPairing.sourceTime(_incoming) != null &&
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
                unit: MoneyUnitScope.of(context),
              ),
            ),
            SmsOriginalEvidence(suggestion: _outgoing),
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
                unit: MoneyUnitScope.of(context),
              ),
            ),
            SmsOriginalEvidence(suggestion: _incoming),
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
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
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
