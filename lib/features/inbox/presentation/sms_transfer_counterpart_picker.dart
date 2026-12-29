import 'package:flutter/material.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/money/money_input_formatter.dart';
import 'package:planact/core/presentation/persian_money_text.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';
import 'package:planact/features/inbox/presentation/sms_review_editor.dart';

/// Presentation only: candidates and final admission belong to the existing flow.
class SmsTransferCounterpartPicker extends StatelessWidget {
  const SmsTransferCounterpartPicker({
    super.key,
    required this.source,
    required this.candidates,
    this.defaultUnit,
  });

  final SmsMoneyUnit? defaultUnit;
  final InboxSuggestion source;
  final List<InboxSuggestion> candidates;

  @override
  Widget build(BuildContext context) => SimpleDialog(
    title: Text(planActL10n(context).smsTransferCounterpart),
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: PlanActSpacing.md),
        child: Text(
          planActL10n(context).smsTransferSourceMessage,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      _MessageCard(suggestion: source, defaultUnit: defaultUnit),
      Padding(
        padding: const EdgeInsets.all(PlanActSpacing.md),
        child: Text(
          planActL10n(context).smsTransferCounterpart,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      if (candidates.isEmpty)
        Padding(
          padding: const EdgeInsets.all(PlanActSpacing.md),
          child: Text(planActL10n(context).smsTransferNoCounterpart),
        ),
      for (final candidate in candidates)
        _MessageCard(
          key: ValueKey('transfer-candidate:${candidate.id}'),
          suggestion: candidate,
          defaultUnit: defaultUnit,
          onSelect: () => Navigator.of(context).pop(candidate),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(planActL10n(context).commonCancel),
      ),
    ],
  );
}

class _MessageCard extends StatefulWidget {
  const _MessageCard({
    super.key,
    required this.suggestion,
    this.onSelect,
    this.defaultUnit,
  });

  final SmsMoneyUnit? defaultUnit;

  final InboxSuggestion suggestion;
  final VoidCallback? onSelect;

  @override
  State<_MessageCard> createState() => _MessageCardState();
}

class _MessageCardState extends State<_MessageCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    final proposal = SmsTransferPairing.manualProposal(
      widget.suggestion,
      widget.defaultUnit,
    );
    final draft = proposal.draft;
    final time = SmsTransferPairing.sourceTime(widget.suggestion);
    final currency = draft.currencyEvidence;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(PlanActSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              smsDirectionLabel(draft.direction),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              currency?.requiresSelection == true
                  ? l10n.accountFormSheetIdentifierTooltip3(
                      PersianNumbers.format(
                        MoneyInputFormatter.groupText(
                          currency!.sourceAmount.toString(),
                        ),
                      ),
                      l10n.smsReviewEditorBuildChildren3,
                    )
                  : PersianMoneyText.money(
                      draft.amount,
                      unit: currency?.effectiveUnit == SmsMoneyUnit.toman
                          ? IranianMoneyUnit.toman
                          : IranianMoneyUnit.rial,
                    ),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (widget.suggestion.draft.currencyEvidence?.requiresSelection ==
                    true &&
                widget.defaultUnit != null)
              Text(
                l10n.smsTransferDefaultUnitProposal(widget.defaultUnit!.label),
              ),
            if (widget.suggestion.draft.currencyEvidence?.effectiveUnit
                case final unit?)
              Text(l10n.smsTransferKnownUnit(unit.label)),
            const SizedBox(height: PlanActSpacing.sm),
            if (draft.bank case final bank? when bank.trim().isNotEmpty)
              Text(l10n.inboxPageBuildChildren12(bank)),
            if (draft.sourceAddress case final sender?
                when sender.trim().isNotEmpty)
              Text(l10n.inboxPageSmsSenderLabel('\u2068$sender\u2069')),
            Text(
              time == null
                  ? l10n.inboxPageBuildChildren11
                  : draft.dateSource == TransactionDateSource.reviewer
                  ? l10n.inboxPageBuildChildren10(smsReviewTimestamp(time))
                  : l10n.inboxPageBuildChildren8(smsReviewTimestamp(time)),
            ),
            Text(
              draft.receivedAt == null
                  ? l10n.inboxPageBuildChildren6
                  : l10n.inboxPageBuildChildren7(
                      smsReviewTimestamp(draft.receivedAt!),
                    ),
            ),
            if (draft.accountHint case final hint? when hint.trim().isNotEmpty)
              Text(l10n.inboxPageBuildChildren24(maskedSmsEvidence(hint))),
            if (!SmsTransferPairing.resolved(widget.suggestion) || time == null)
              Text(l10n.smsTransferResolvedRequired),
            TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
              label: Text(
                _expanded
                    ? l10n.inboxPageBuildLabel
                    : l10n.inboxPageBuildLabel2,
              ),
            ),
            if (_expanded) ...[
              SmsOriginalEvidence(suggestion: widget.suggestion),
              if (draft.reference case final reference?
                  when reference.trim().isNotEmpty)
                Text(
                  l10n.inboxPageBuildChildren25(maskedSmsEvidence(reference)),
                ),
            ],
            if (widget.onSelect != null)
              SimpleDialogOption(
                onPressed: widget.onSelect,
                child: Text(l10n.smsTransferReview),
              ),
          ],
        ),
      ),
    );
  }
}
