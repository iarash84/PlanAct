import 'package:flutter/material.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/release_notes/domain/release_notes.dart';
import 'package:planact/app/theme/planact_spacing.dart';

Future<void> showReleaseNotesDialog(
  BuildContext context,
  ReleaseNotes release,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(
      planActL10n(context)
          .releaseNotesTitle(PersianNumbers.format(release.build.version)),
    ),
    content: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 420),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final change in release.changes)
              Padding(
                padding: const EdgeInsets.only(bottom: PlanActSpacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•'),
                    const SizedBox(width: PlanActSpacing.sm),
                    Expanded(child: Text(change)),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
    actions: [
      FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(planActL10n(context).releaseNotesDismiss),
      ),
    ],
  ),
);
