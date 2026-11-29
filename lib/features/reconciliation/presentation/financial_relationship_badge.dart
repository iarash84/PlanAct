import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/core/localization/planact_localizations.dart';

/// Read-only relationship presence, never a payment or completion indicator.
class FinancialRelationshipBadge extends StatelessWidget {
  const FinancialRelationshipBadge.transaction({
    super.key,
    required TransactionFinancialRelationshipSummary? summary,
  }) : transaction = summary,
       commitment = null;

  const FinancialRelationshipBadge.commitment({
    super.key,
    required CommitmentFinancialRelationshipSummary? summary,
  }) : commitment = summary,
       transaction = null;

  final TransactionFinancialRelationshipSummary? transaction;
  final CommitmentFinancialRelationshipSummary? commitment;

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    final owner = commitment;
    final String? label;
    if (owner != null) {
      label = owner.activeTransactionCount == 1
          ? l10n.relationshipBadgeTransaction
          : owner.activeTransactionCount > 1
          ? l10n.relationshipBadgeTransactionCount(
              PersianNumbers.format(owner.activeTransactionCount),
            )
          : owner.hasHistory
          ? l10n.relationshipBadgeHistory
          : null;
    } else {
      label = switch (transaction?.kind) {
        FinancialRelationshipKind.descriptive =>
          l10n.relationshipBadgeDescriptive,
        FinancialRelationshipKind.allocation =>
          l10n.relationshipBadgeAllocation,
        FinancialRelationshipKind.both => l10n.relationshipBadgeBoth,
        FinancialRelationshipKind.history => l10n.relationshipBadgeHistory,
        FinancialRelationshipKind.none || null => null,
      };
    }
    if (label == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Align(
      alignment: AlignmentDirectional.topEnd,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.link,
            size: PlanActSpacing.lg,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: PlanActSpacing.xs),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
