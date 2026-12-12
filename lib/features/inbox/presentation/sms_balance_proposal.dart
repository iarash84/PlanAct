import 'package:flutter/material.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/money/money_input_formatter.dart';
import 'package:planact/core/presentation/planact_jalali_date_picker.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_balance_acceptance.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/inbox/presentation/sms_review_editor.dart';

/// Shared by ordinary and paired final confirmation; changes are local only.
class SmsBalanceProposal extends StatelessWidget {
  const SmsBalanceProposal({
    super.key,
    required this.item,
    required this.value,
    required this.onChanged,
    required this.busy,
  });
  final InboxSuggestion item;
  final SmsBalanceAcceptance value;
  final ValueChanged<SmsBalanceAcceptance> onChanged;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.smsBalanceTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          l10n.smsBalanceAmount(
            PersianNumbers.format(
              MoneyInputFormatter.groupText(
                item.extractedEvidence!.reportedBalanceAmount.toString(),
              ),
            ),
            value.unit.label,
          ),
        ),
        Text(l10n.smsBalanceAcceptance),
        if (item.extractedEvidence!.reportedBalanceUnit == null) ...[
          Text(l10n.smsBalanceUnitProposal),
          DropdownButtonFormField<SmsMoneyUnit>(
            initialValue: value.unit,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: l10n.smsReviewEditorBuildLabelText,
            ),
            items: [
              for (final unit in SmsMoneyUnit.values)
                DropdownMenuItem(value: unit, child: Text(unit.label)),
            ],
            onChanged: busy
                ? null
                : (unit) {
                    if (unit != null) {
                      onChanged(
                        SmsBalanceAcceptance(
                          unit: unit,
                          time: value.time,
                          timeSource: value.timeSource,
                        ),
                      );
                    }
                  },
          ),
        ],
        if (value.actualTime != null)
          Text(
            value.timeSource == TransactionDateSource.reviewer
                ? l10n.smsBalanceReviewerTime
                : l10n.smsBalanceSourceTime,
          ),
        if (value.acceptedTime != null)
          Text(smsReviewTimestamp(value.acceptedTime!)),
        if (value.actualTime == null) Text(l10n.smsBalanceReceiptProposal),
        TextButton.icon(
          icon: const Icon(Icons.schedule),
          label: Text(l10n.smsBalanceActualTime),
          onPressed: busy
              ? null
              : () async {
                  final initial = (value.time ?? item.draft.occurredAt)
                      .toLocal();
                  final date = await showDialog<DateTime>(
                    context: context,
                    builder: (_) =>
                        PlanActJalaliDatePicker(initialDate: initial),
                  );
                  if (date == null || !context.mounted) return;
                  final time = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay.fromDateTime(initial),
                  );
                  if (time == null || !context.mounted) return;
                  onChanged(
                    SmsBalanceAcceptance(
                      unit: value.unit,
                      time: DateTime(
                        date.year,
                        date.month,
                        date.day,
                        time.hour,
                        time.minute,
                        time.hour == initial.hour &&
                                time.minute == initial.minute
                            ? initial.second
                            : 0,
                        time.hour == initial.hour &&
                                time.minute == initial.minute
                            ? initial.millisecond
                            : 0,
                        time.hour == initial.hour &&
                                time.minute == initial.minute
                            ? initial.microsecond
                            : 0,
                      ),
                      timeSource: TransactionDateSource.reviewer,
                    ),
                  );
                },
        ),
      ],
    );
  }
}
