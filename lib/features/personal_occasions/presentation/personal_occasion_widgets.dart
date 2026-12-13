import 'package:flutter/material.dart';
import 'package:planact/app/theme/personal_occasion_palette.dart';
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

/// Shared colored identity; compact consumers retain their existing geometry.
class PersonalOccasionIcon extends StatelessWidget {
  const PersonalOccasionIcon({
    super.key,
    required this.type,
    this.semanticLabel,
    this.framed = false,
  });

  final PersonalOccasionType type;
  final String? semanticLabel;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final colors = PersonalOccasionPalette.colors(
      type,
      Theme.of(context).brightness,
    );
    final icon = Icon(
      personalOccasionIcon(type),
      color: colors.foreground,
      semanticLabel: semanticLabel ?? personalOccasionTypeLabel(context, type),
    );
    if (!framed) return icon;
    return Container(
      key: const ValueKey('personal-occasion-marker'),
      padding: const EdgeInsets.all(PlanActSpacing.sm),
      decoration: BoxDecoration(
        color: colors.container,
        border: Border.all(color: colors.foreground),
        borderRadius: PlanActRadius.chip,
      ),
      child: icon,
    );
  }
}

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
        leading: PersonalOccasionIcon(type: value.type, framed: true),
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
