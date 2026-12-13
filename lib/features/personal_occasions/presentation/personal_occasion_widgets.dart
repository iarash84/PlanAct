import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/commitments/presentation/commitment_card_layout.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';

/// Shared type identity across authoring, details and dated projections.
IconData personalOccasionIcon(PersonalOccasionType type) => switch (type) {
  PersonalOccasionType.birthday => Icons.cake_outlined,
  PersonalOccasionType.wedding => Icons.favorite_outline,
  PersonalOccasionType.acquaintance => Icons.people_outline,
  PersonalOccasionType.death => Icons.local_florist_outlined,
  PersonalOccasionType.other => Icons.celebration_outlined,
};

String personalOccasionTypeLabel(
  BuildContext context,
  PersonalOccasionType type,
) {
  final l10n = planActL10n(context);
  return switch (type) {
    PersonalOccasionType.birthday => l10n.personalOccasionBirthday,
    PersonalOccasionType.wedding => l10n.personalOccasionWedding,
    PersonalOccasionType.acquaintance => l10n.personalOccasionAcquaintance,
    PersonalOccasionType.death => l10n.personalOccasionDeath,
    PersonalOccasionType.other => l10n.personalOccasionOther,
  };
}

String personalOccasionDateLabel(BuildContext context, PersonalOccasion value) {
  final date =
      '${PersianNumbers.format(value.day)} ${PersianDateFormatter.monthNames[value.month - 1]}';
  return value.originalYear == null
      ? '$date · ${planActL10n(context).personalOccasionUnknownYear}'
      : '$date ${PersianNumbers.format(value.originalYear!)}';
}

class PersonalOccasionTile extends StatelessWidget {
  const PersonalOccasionTile({
    super.key,
    required this.occurrence,
    this.onEdit,
    this.onDelete,
  }) : anchor = null;

  /// Search displays the durable anchor, without a projected occurrence.
  const PersonalOccasionTile.anchor({
    super.key,
    required PersonalOccasion occasion,
    this.onEdit,
    this.onDelete,
  }) : anchor = occasion,
       occurrence = null;

  final PersonalOccasion? anchor;
  final PersonalOccasionOccurrence? occurrence;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final value = anchor ?? occurrence!.occasion;
    final l10n = planActL10n(context);
    final date = occurrence?.date;
    return Card(
      key: ValueKey('personal-occasion-${value.id.value}'),
      child: CommitmentCardLayout(
        grouped: true,
        leading: Container(
          key: const ValueKey('personal-occasion-marker'),
          padding: const EdgeInsets.all(PlanActSpacing.sm),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: PlanActRadius.chip,
          ),
          child: Icon(
            personalOccasionIcon(value.type),
            color: Theme.of(context).colorScheme.onSecondaryContainer,
            semanticLabel: personalOccasionTypeLabel(context, value.type),
          ),
        ),
        title: value.title,
        metadata: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (date != null)
              Text(
                PersianDateFormatter.date(
                  JalaliDate.fromDateTime(
                    DateTime(date.year, date.month, date.day),
                  ),
                ),
              ),
            const SizedBox(height: PlanActSpacing.xs),
            Text(
              '${personalOccasionTypeLabel(context, value.type)} · ${value.annual ? l10n.personalOccasionAnnual : l10n.personalOccasionOnce} · ${l10n.personalOccasionAllDay}',
            ),
            const SizedBox(height: PlanActSpacing.xs),
            Text(personalOccasionDateLabel(context, value)),
            if (value.description.isNotEmpty) ...[
              const SizedBox(height: PlanActSpacing.sm),
              Text(value.description),
            ],
          ],
        ),
        actions: [
          TextButton.icon(
            key: const ValueKey('personal-occasion-edit'),
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined),
            label: Text(l10n.personalOccasionEdit),
          ),
          TextButton.icon(
            key: const ValueKey('personal-occasion-delete'),
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
            label: Text(l10n.personalOccasionDelete),
          ),
        ],
      ),
    );
  }
}
