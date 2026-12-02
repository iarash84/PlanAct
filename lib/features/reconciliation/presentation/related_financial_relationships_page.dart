import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_reader.dart';
import 'package:planact/features/reconciliation/presentation/related_financial_relationships.dart';

/// Browsing owns no commands or editable relationship drafts.
class RelatedFinancialRelationshipsPage extends StatelessWidget {
  const RelatedFinancialRelationshipsPage({
    super.key,
    required this.reader,
    this.commitmentId,
    this.transactionId,
    this.onOpenCommitment,
    this.onOpenTransaction,
    this.onReturned,
  }) : assert((commitmentId == null) != (transactionId == null));

  final FinancialRelationshipReader reader;
  final StableId? commitmentId;
  final StableId? transactionId;
  final Future<void> Function(Commitment)? onOpenCommitment;
  final Future<void> Function(RelatedFinancialTransaction)? onOpenTransaction;
  final Future<void> Function()? onReturned;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        commitmentId != null
            ? planActL10n(context).relatedTransactionsTitle
            : planActL10n(context).relatedCommitmentsTitle,
      ),
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(PlanActSpacing.page),
        child: RelatedFinancialRelationships(
          reader: reader,
          commitmentId: commitmentId,
          transactionId: transactionId,
          onOpenCommitment: onOpenCommitment,
          onOpenTransaction: onOpenTransaction,
          onReturned: onReturned,
        ),
      ),
    ),
  );
}
