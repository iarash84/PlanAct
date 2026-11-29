import 'package:planact/core/money/money.dart';
import 'package:planact/features/reconciliation/presentation/relationship_target_browser.dart';
import 'package:flutter/material.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/presentation/persian_money_text.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_reader.dart';
import 'package:planact/features/reconciliation/domain/reconciliation.dart';

/// Read-only, route-retained projection. Returning from existing commands reloads
/// durable relationships without rebuilding the surrounding form or its draft.
class RelatedFinancialRelationships extends StatefulWidget {
  const RelatedFinancialRelationships({
    super.key,
    required this.reader,
    this.commitmentId,
    this.transactionId,
    this.revision = 0,
    this.onOpenCommitment,
    this.onOpenTransaction,
    this.onReturned,
  }) : assert((commitmentId == null) != (transactionId == null));

  final FinancialRelationshipReader reader;
  final StableId? commitmentId;
  final StableId? transactionId;
  final int revision;
  final Future<void> Function(Commitment)? onOpenCommitment;
  final Future<void> Function(RelatedFinancialTransaction)? onOpenTransaction;
  final Future<void> Function()? onReturned;

  @override
  State<RelatedFinancialRelationships> createState() =>
      _RelatedFinancialRelationshipsState();
}

class _RelatedFinancialRelationshipsState
    extends State<RelatedFinancialRelationships> {
  List<RelatedFinancialTransaction>? _rows;
  bool _failed = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RelatedFinancialRelationships oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reader != widget.reader ||
        oldWidget.revision != widget.revision ||
        oldWidget.commitmentId != widget.commitmentId ||
        oldWidget.transactionId != widget.transactionId) {
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _rows = null;
      _failed = false;
    });
    try {
      final List<RelatedFinancialTransaction> rows;
      if (widget.commitmentId case final id?) {
        rows = await widget.reader.byCommitment(id);
      } else {
        final row = await widget.reader.byTransaction(widget.transactionId!);
        rows = row == null ? [] : [row];
      }
      if (mounted && request == _request) setState(() => _rows = rows);
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    }
  }

  Future<void> _open(Future<void> Function() action) async {
    try {
      await action();
      if (!mounted) return;
      await widget.onReturned?.call();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(planActL10n(context).relatedFinanceLoadError)),
        );
      }
    } finally {
      if (mounted) await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    final owner = widget.commitmentId;
    String money(Money value) =>
        PersianMoneyText.money(value, unit: MoneyUnitScope.of(context));
    String ownerName(Commitment commitment) =>
        commitment.status == CommitmentStatus.archived
        ? l10n.relatedFinanceArchived(commitment.title)
        : commitment.title;
    final rows = _rows;
    return Column(
      key: const ValueKey('related-financial-relationships'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: PlanActSpacing.sm,
      children: [
        Text(
          l10n.relatedFinanceTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (_failed) ...[
          Text(l10n.relatedFinanceLoadError),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(onPressed: _load, child: Text(l10n.commonRetry)),
          ),
        ] else if (rows == null)
          const LinearProgressIndicator()
        else if (rows.isEmpty ||
            (owner == null &&
                rows.every(
                  (r) =>
                      r.association.commitmentId == null &&
                      r.historicalAssociatedCommitments.isEmpty &&
                      r.allocations.isEmpty,
                )))
          Text(l10n.relatedFinanceEmpty)
        else
          for (final row in rows)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(PlanActSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: PlanActSpacing.sm,
                  children: [
                    Text(
                      l10n.relatedFinanceTotal(money(row.transaction.amount)),
                    ),
                    Text(
                      row.transaction.type == AccountEntryType.income
                          ? l10n.relatedFinanceIncome
                          : l10n.relatedFinanceExpense,
                    ),
                    Text(
                      '${PersianDateFormatter.date(JalaliDate.fromDateTime(row.transaction.occurredAt.toLocal()))} · ${PersianNumbers.format(JalaliDate.fromDateTime(row.transaction.occurredAt.toLocal()).year)}',
                    ),
                    Text(
                      row.account?.name ?? l10n.relatedFinanceUnknownAccount,
                    ),
                    if (row.transaction.note?.isNotEmpty == true)
                      Text(row.transaction.note!),
                    if (row.isReversed) Text(l10n.relatedFinanceReversed),
                    if ((owner == null ||
                                row.isDescriptivelyAssociatedWith(owner)) &&
                            row.association.commitmentId != null ||
                        row.historicalAssociatedCommitments.any(
                          (c) => owner == null || c.id == owner,
                        ))
                      ExpansionTile(
                        title: Text(l10n.relatedFinanceHistoricalContext),
                        children: [
                          if (owner == null ||
                              row.isDescriptivelyAssociatedWith(owner))
                            if (row.association.commitmentId != null)
                              _destination(
                                key: ValueKey(
                                  'related-association-${row.transaction.id}',
                                ),
                                label: l10n.relatedFinanceHistoricalAssociation(
                                  row.associatedCommitment == null
                                      ? l10n.relatedFinanceUnknownDestination
                                      : ownerName(row.associatedCommitment!),
                                ),
                                onTap:
                                    row.associatedCommitment == null ||
                                        widget.onOpenCommitment == null
                                    ? null
                                    : () => _open(
                                        () => widget.onOpenCommitment!(
                                          row.associatedCommitment!,
                                        ),
                                      ),
                              ),
                          for (final previousOwner
                              in row.historicalAssociatedCommitments)
                            if (owner == null || previousOwner.id == owner)
                              _destination(
                                key: ValueKey(
                                  'related-historical-association-${row.transaction.id}-${previousOwner.id}',
                                ),
                                label: l10n.relatedFinanceHistoricalAssociation(
                                  ownerName(previousOwner),
                                ),
                                onTap: widget.onOpenCommitment == null
                                    ? null
                                    : () => _open(
                                        () => widget.onOpenCommitment!(
                                          previousOwner,
                                        ),
                                      ),
                              ),
                        ],
                      ),
                    for (final allocation
                        in owner == null
                            ? row.allocations
                            : row.allocationsFor(owner))
                      _destination(
                        key: ValueKey(
                          'related-allocation-${allocation.allocation.id}',
                        ),
                        label: [
                          allocation.target == null
                              ? l10n.relatedFinanceUnknownDestination
                              : ownerName(allocation.target!.commitment),
                          l10n.relatedFinanceShare(
                            money(allocation.allocation.amount),
                          ),
                          l10n.relatedFinanceOccurrence(
                            allocation.allocation.occurrenceId.value,
                          ),
                          if (allocation.target != null)
                            relationshipDateLabel(
                              allocation.target!.occurrence.currentScheduledAt,
                            ),
                          switch (allocation.match.status) {
                            MatchStatus.active =>
                              allocation.isActive
                                  ? l10n.relatedFinanceActive
                                  : l10n.relatedFinanceReversed,
                            MatchStatus.corrected =>
                              l10n.relatedFinanceCorrected,
                            MatchStatus.reversed =>
                              l10n.relatedFinanceCancelled,
                          },
                        ].join('\n'),
                        onTap:
                            allocation.target == null ||
                                widget.onOpenCommitment == null
                            ? null
                            : () => _open(
                                () => widget.onOpenCommitment!(
                                  allocation.target!.commitment,
                                ),
                              ),
                      ),
                    if (widget.onOpenTransaction != null)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          key: ValueKey(
                            'related-transaction-${row.transaction.id}',
                          ),
                          onPressed: () =>
                              _open(() => widget.onOpenTransaction!(row)),
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: Text(l10n.relatedFinanceOpenTransaction),
                        ),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _destination({
    required Key key,
    required String label,
    VoidCallback? onTap,
  }) => ListTile(
    key: key,
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    trailing: onTap == null ? null : const Icon(Icons.open_in_new),
    onTap: onTap,
  );
}
