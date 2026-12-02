import 'package:planact/core/localization/planact_localizations.dart';
import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/features/finance/domain/finance.dart';

class AccountReorderSheet extends StatefulWidget {
  const AccountReorderSheet({super.key, required this.accounts});

  final List<FinancialAccount> accounts;

  @override
  State<AccountReorderSheet> createState() => AccountReorderSheetState();
}

class AccountReorderSheetState extends State<AccountReorderSheet> {
  late final List<FinancialAccount> _accounts = List.of(widget.accounts);

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(PlanActSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            planActL10n(context).financePageReorderAccounts,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: PlanActSpacing.md),
          Flexible(
            child: ReorderableListView.builder(
              shrinkWrap: true,
              itemCount: _accounts.length,
              onReorderItem: (oldIndex, newIndex) {
                setState(() {
                  final account = _accounts.removeAt(oldIndex);
                  _accounts.insert(newIndex, account);
                });
              },
              itemBuilder: (context, index) {
                final account = _accounts[index];
                return ListTile(
                  key: ValueKey(account.id),
                  leading: const Icon(Icons.drag_handle),
                  title: Text(account.name),
                  subtitle: Text(account.bank?.label ?? account.currency),
                );
              },
            ),
          ),
          const SizedBox(height: PlanActSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(planActL10n(context).commonCancel),
              ),
              const SizedBox(width: PlanActSpacing.sm),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(_accounts),
                child: Text(planActL10n(context).commonSave),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
