import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/classification/domain/tag.dart';

import 'tag_badge.dart';

/// Draft-only, explicit single selection among existing direct memberships.
class PrimaryReportTagPicker extends StatelessWidget {
  const PrimaryReportTagPicker({
    super.key,
    required this.tags,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
  });
  final Iterable<Tag> tags;
  final StableId? selected;
  final ValueChanged<StableId?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.primaryReportTagTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(l10n.primaryReportTagHelp),
        Wrap(
          spacing: PlanActSpacing.sm,
          runSpacing: PlanActSpacing.xs,
          children: [
            FilterChip(
              key: const ValueKey('primary-report-tag-none'),
              label: Text(l10n.primaryReportTagNone),
              selected: selected == null,
              onSelected: enabled ? (_) => onChanged(null) : null,
            ),
            for (final tag in tags)
              TagBadge(
                key: ValueKey('primary-report-tag-${tag.id.value}'),
                label: tag.label,
                selectable: true,
                selected: selected == tag.id,
                onSelected: enabled
                    ? (value) => onChanged(value ? tag.id : null)
                    : null,
              ),
          ],
        ),
      ],
    );
  }
}
