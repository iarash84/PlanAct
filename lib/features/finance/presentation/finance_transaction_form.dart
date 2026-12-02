import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/presentation/undo_feedback.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/core/money/money_input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/features/finance/presentation/financial_account_picker.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/presentation/tag_controls.dart';
import 'package:planact/core/presentation/persian_money_text.dart';
import 'package:planact/core/presentation/planact_form_sheet.dart';
import 'package:planact/core/presentation/planact_jalali_date_picker.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/core/money/currency.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';

class FinanceTransactionSubmission {
  const FinanceTransactionSubmission({
    required this.account,
    required this.type,
    required this.amount,
    required this.occurredAt,
    required this.note,
    required this.tags,
  });
  final FinancialAccount account;
  final AccountEntryType type;
  final Money amount;
  final DateTime occurredAt;
  final String? note;
  final Set<String> tags;
}

Future<bool?> showFinanceTransactionForm(
  BuildContext context, {
  required FinanceRepository repository,
  required bool income,
  required Future<void> Function(FinanceTransactionSubmission) onSubmit,
  required Future<void> Function(BuildContext) onCreateAccount,
  required void Function(Object) onSaveError,
  required Future<void> Function() onSaved,
  TagRepository? tagRepository,
  Set<String> initialTags = const {},
  AccountEntry? original,
  FinancialAccount? originalAccount,
}) async {
  var draftTags = {...initialTags};
  final moneyInput = PinnedMoneyInput(MoneyUnitScope.of(context));
  final amount = TextEditingController(
    text: original == null
        ? ''
        : moneyInput.inputText(
            original.amount.minorUnits,
            currency: original.amount.currency,
          ),
  );
  final note = TextEditingController(text: original?.note);
  FinancialAccount? account = originalAccount;
  var occurredAt = original?.occurredAt.toLocal() ?? DateTime.now();
  String? formError;
  var saving = false;
  Future<void>? sheetRemoved;
  try {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: true,
      showDragHandle: false,
      builder: (context) {
        sheetRemoved ??= ModalRoute.of(context)!.completed.then((_) {});
        return StatefulBuilder(
          builder: (context, setDialogState) => PopScope(
            canPop: !saving,
            child: PlanActFormSheet(
              title: original != null
                  ? planActL10n(context).financeCorrectAction
                  : income
                  ? PersianCopy.financePageResultTitle
                  : PersianCopy.financePageResultTitle2,
              primaryLabel: PersianCopy.financePageResultPrimaryLabel,
              isLoading: saving,
              onPrimary: () async {
                if (saving) return;
                final selectedAccount = account;
                if (selectedAccount == null) {
                  setDialogState(
                    () => formError = PersianCopy.financePageResultOnPrimary,
                  );
                  return;
                }
                final value = moneyInput.parse(
                  amount.text,
                  currency: account?.currency ?? CurrencyCodes.irr,
                );
                if (value == null || value <= 0) {
                  setDialogState(
                    () => formError = PersianCopy.financePageResultOnPrimary2,
                  );
                  return;
                }
                setDialogState(() {
                  saving = true;
                  formError = null;
                });
                try {
                  if (original != null) {
                    final noteOnly = original.hasSameFinancialDetails(
                      accountId: selectedAccount.id,
                      type: income
                          ? AccountEntryType.income
                          : AccountEntryType.expense,
                      amount: Money(
                        minorUnits: value,
                        currency: selectedAccount.currency,
                      ),
                      occurredAt: occurredAt,
                      category: original.category,
                    );
                    if ((!noteOnly &&
                            !await confirmRecordedAction(
                              context,
                              '${planActL10n(context).financeCorrectAccountEffects(originalAccount?.name ?? original.accountId.value, PersianMoneyText.money(-original.signedAmount, unit: moneyInput.unit, isolateNumber: true), selectedAccount.name, PersianMoneyText.amount(income ? value : -value, selectedAccount.currency, unit: moneyInput.unit, isolateNumber: true))}\n\n${planActL10n(context).financeCorrectMessage}',
                            )) ||
                        !context.mounted) {
                      if (context.mounted) {
                        setDialogState(() => saving = false);
                      }
                      return;
                    }
                  }
                  await onSubmit(
                    FinanceTransactionSubmission(
                      account: selectedAccount,
                      type: income
                          ? AccountEntryType.income
                          : AccountEntryType.expense,
                      amount: Money(
                        minorUnits: value,
                        currency: selectedAccount.currency,
                      ),
                      occurredAt: occurredAt,
                      note: note.text.trim().isEmpty ? null : note.text.trim(),
                      tags: Set.unmodifiable(draftTags),
                    ),
                  );
                  if (context.mounted) {
                    setDialogState(() => saving = false);
                    Navigator.pop(context, true);
                  }
                } catch (error) {
                  onSaveError(error);
                  if (context.mounted) {
                    setDialogState(() {
                      saving = false;
                      formError = PersianCopy.financePageResultOnPrimary3;
                    });
                  }
                }
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FinancialAccountPicker(
                    repository: repository,
                    initialAccount: originalAccount,
                    currency: original?.amount.currency,
                    enabled: !saving,
                    onChanged: (value) => setDialogState(() => account = value),
                    onCreateAccount: () => onCreateAccount(context),
                  ),
                  TextField(
                    controller: amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    inputFormatters: const [MoneyInputFormatter(decimal: true)],
                    decoration: InputDecoration(
                      labelText: PersianCopy.financePageResultLabelText(
                        (moneyInput.label(
                          account?.currency ?? CurrencyCodes.irr,
                        )).toString(),
                      ),
                    ),
                  ),
                  const SizedBox(height: PlanActSpacing.sm),
                  TextField(
                    controller: note,
                    decoration: InputDecoration(
                      labelText: income
                          ? PersianCopy.financePageResultLabelText2
                          : PersianCopy.financePageResultLabelText3,
                    ),
                  ),
                  if (original == null) ...[
                    const SizedBox(height: PlanActSpacing.sm),
                    DraftTagPicker(
                      repository: tagRepository,
                      selected: draftTags,
                      enabled: !saving,
                      onChanged: (tags) =>
                          setDialogState(() => draftTags = tags),
                    ),
                  ],
                  const SizedBox(height: PlanActSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final selected = await showDialog<DateTime>(
                              context: context,
                              builder: (_) => PlanActJalaliDatePicker(
                                initialDate: occurredAt,
                              ),
                            );
                            if (selected == null) return;
                            setDialogState(() {
                              occurredAt = DateTime(
                                selected.year,
                                selected.month,
                                selected.day,
                                occurredAt.hour,
                                occurredAt.minute,
                              );
                            });
                          },
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: Text(
                            PersianDateFormatter.date(
                              JalaliDate.fromDateTime(occurredAt),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final selected = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay.fromDateTime(occurredAt),
                            );
                            if (selected == null) return;
                            setDialogState(() {
                              occurredAt = DateTime(
                                occurredAt.year,
                                occurredAt.month,
                                occurredAt.day,
                                selected.hour,
                                selected.minute,
                              );
                            });
                          },
                          icon: const Icon(Icons.schedule_outlined),
                          label: Text(
                            PersianNumbers.format(
                              '${occurredAt.hour.toString().padLeft(2, '0')}:${occurredAt.minute.toString().padLeft(2, '0')}',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (formError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          formError!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (result == true) await onSaved();
    return result;
  } finally {
    if (sheetRemoved != null) await sheetRemoved;
    amount.dispose();
    note.dispose();
  }
}
