import 'package:flutter/material.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/notes/application/calendar_note_repository.dart';
import 'package:planact/features/notes/domain/calendar_note.dart';

/// Confirmation stays open on command failure; success returns before refresh.
class CalendarNoteDeleteDialog extends StatefulWidget {
  const CalendarNoteDeleteDialog({
    super.key,
    required this.repository,
    required this.note,
  });

  final CalendarNoteRepository repository;
  final CalendarNote note;

  static Future<bool?> show(
    BuildContext context,
    CalendarNoteRepository repository,
    CalendarNote note,
  ) => showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        CalendarNoteDeleteDialog(repository: repository, note: note),
  );

  @override
  State<CalendarNoteDeleteDialog> createState() =>
      _CalendarNoteDeleteDialogState();
}

class _CalendarNoteDeleteDialogState extends State<CalendarNoteDeleteDialog> {
  bool _busy = false;
  bool _stale = false;
  String? _error;

  Future<void> _delete() async {
    if (_busy || _stale) return;
    final l10n = planActL10n(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await DeleteCalendarNote(widget.repository)(widget.note);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _stale = error is StaleCalendarNote;
        _error = _stale
            ? l10n.calendarNoteStale
            : l10n.calendarNoteDeleteFailed;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context, true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(l10n.calendarNoteDelete),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.note.title),
              Text(l10n.calendarNoteDeleteConfirm),
              if (_error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_busy) const LinearProgressIndicator(),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('calendar-note-confirm-delete'),
            onPressed: _busy || _stale ? null : _delete,
            child: Text(l10n.calendarNoteDelete),
          ),
        ],
      ),
    );
  }
}
