import 'package:flutter/material.dart';
import 'package:planact/app/theme/commitment_identity_palette.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/commitments/presentation/commitment_card_layout.dart';
import 'package:planact/features/notes/domain/calendar_note.dart';

class CalendarNoteTile extends StatelessWidget {
  const CalendarNoteTile({
    super.key,
    required this.note,
    this.onEdit,
    this.onDelete,
  });
  final CalendarNote note;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = planActL10n(context);
    return Card(
      key: ValueKey('calendar-note-${note.id.value}'),
      child: CommitmentCardLayout(
        grouped: true,
        leading: Container(
          key: const ValueKey('calendar-note-marker'),
          padding: const EdgeInsets.all(PlanActSpacing.sm),
          decoration: BoxDecoration(
            color: CommitmentIdentityPalette.background(
              note.color,
              theme.brightness,
            ),
            borderRadius: PlanActRadius.chip,
          ),
          child: Icon(
            Icons.note_alt_outlined,
            color: CommitmentIdentityPalette.foreground(
              note.color,
              theme.brightness,
            ),
            semanticLabel: l10n.calendarNoteLabel,
          ),
        ),
        title: note.title,
        metadata: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              PersianDateFormatter.date(
                JalaliDate.fromDateTime(
                  DateTime(note.date.year, note.date.month, note.date.day),
                ),
              ),
            ),
            const SizedBox(height: PlanActSpacing.xs),
            Text(l10n.calendarNoteLabel),
            if (note.description.isNotEmpty) ...[
              const SizedBox(height: PlanActSpacing.sm),
              Text(note.description),
            ],
          ],
        ),
        actions: [
          TextButton.icon(
            key: const ValueKey('calendar-note-edit'),
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined),
            label: Text(l10n.calendarNoteEditTitle),
          ),
          TextButton.icon(
            key: const ValueKey('calendar-note-delete'),
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
            label: Text(l10n.calendarNoteDelete),
          ),
        ],
      ),
    );
  }
}
