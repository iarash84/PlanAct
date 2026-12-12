import 'package:flutter/material.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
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
  const PersonalOccasionTile({super.key, required this.occurrence, this.onTap});
  final PersonalOccasionOccurrence occurrence;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final value = occurrence.occasion;
    final l10n = planActL10n(context);
    return ListTile(
      key: ValueKey('personal-occasion-${value.id.value}'),
      leading: Icon(personalOccasionIcon(value.type)),
      title: Text(value.title),
      subtitle: Text(
        '${personalOccasionTypeLabel(context, value.type)} · ${value.annual ? l10n.personalOccasionAnnual : l10n.personalOccasionOnce} · ${l10n.personalOccasionAllDay}',
      ),
      onTap: onTap,
    );
  }
}
