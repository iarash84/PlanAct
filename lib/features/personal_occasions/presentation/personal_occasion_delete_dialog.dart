import 'package:flutter/material.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/personal_occasions/application/personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';

/// Confirmation stays open on command failure; success returns before refresh.
class PersonalOccasionDeleteDialog extends StatefulWidget {
  const PersonalOccasionDeleteDialog({
    super.key,
    required this.repository,
    required this.occasion,
  });

  final PersonalOccasionRepository repository;
  final PersonalOccasion occasion;

  static Future<bool?> show(
    BuildContext context,
    PersonalOccasionRepository repository,
    PersonalOccasion occasion,
  ) => showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PersonalOccasionDeleteDialog(
      repository: repository,
      occasion: occasion,
    ),
  );

  @override
  State<PersonalOccasionDeleteDialog> createState() =>
      _PersonalOccasionDeleteDialogState();
}

class _PersonalOccasionDeleteDialogState
    extends State<PersonalOccasionDeleteDialog> {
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
      await DeletePersonalOccasion(widget.repository)(widget.occasion);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _stale = error is StalePersonalOccasion;
        _error = _stale
            ? l10n.personalOccasionStale
            : l10n.personalOccasionSaveFailed;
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
        title: Text(l10n.personalOccasionDelete),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.occasion.title),
              Text(l10n.personalOccasionDeleteConfirm),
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
            key: const ValueKey('personal-occasion-confirm-delete'),
            onPressed: _busy || _stale ? null : _delete,
            child: Text(l10n.personalOccasionDelete),
          ),
        ],
      ),
    );
  }
}
