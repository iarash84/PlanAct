import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/personal_occasions/application/personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_editor.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_widgets.dart';

class PersonalOccasionDetails extends StatefulWidget {
  const PersonalOccasionDetails({
    super.key,
    required this.repository,
    required this.occasion,
    this.onChanged,
  });
  final PersonalOccasionRepository repository;
  final PersonalOccasion occasion;
  final VoidCallback? onChanged;

  static Future<void> show(
    BuildContext context,
    PersonalOccasionRepository repository,
    PersonalOccasion occasion, {
    VoidCallback? onChanged,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PersonalOccasionDetails(
        repository: repository,
        occasion: occasion,
        onChanged: onChanged,
      ),
    ),
  );

  @override
  State<PersonalOccasionDetails> createState() =>
      _PersonalOccasionDetailsState();
}

class _PersonalOccasionDetailsState extends State<PersonalOccasionDetails> {
  late PersonalOccasion _value = widget.occasion;
  bool _busy = false;
  bool _stale = false;
  String? _error;

  Future<void> _edit() async {
    final saved = await PersonalOccasionEditor.show(
      context,
      widget.repository,
      occasion: _value,
    );
    if (saved == null || !mounted) return;
    setState(() {
      _value = saved;
      _error = null;
    });
    widget.onChanged?.call();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(planActL10n(context).personalOccasionSaved)),
    );
  }

  Future<void> _delete() async {
    if (_busy || _stale) return;
    final l10n = planActL10n(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.personalOccasionDelete),
        content: Text(l10n.personalOccasionDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('personal-occasion-confirm-delete'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.personalOccasionDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await DeletePersonalOccasion(widget.repository)(_value);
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
    // The durable command is complete. Refresh is a separate consumer outcome.
    setState(() => _busy = false);
    widget.onChanged?.call();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.personalOccasionDeleted)));
      Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.personalOccasionLabel)),
        body: ListView(
          padding: const EdgeInsets.all(PlanActSpacing.page),
          children: [
            Icon(
              personalOccasionIcon(_value.type),
              semanticLabel: personalOccasionTypeLabel(context, _value.type),
            ),
            const SizedBox(height: PlanActSpacing.lg),
            Text(
              _value.title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(personalOccasionTypeLabel(context, _value.type)),
            Text(personalOccasionDateLabel(context, _value)),
            Text(
              _value.annual
                  ? l10n.personalOccasionAnnual
                  : l10n.personalOccasionOnce,
            ),
            if (_value.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: PlanActSpacing.lg,
                ),
                child: Text(_value.description),
              ),
            Text(l10n.personalOccasionNoEffects),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_busy) const LinearProgressIndicator(),
            const SizedBox(height: PlanActSpacing.lg),
            FilledButton.icon(
              key: const ValueKey('personal-occasion-edit'),
              onPressed: _busy || _stale ? null : _edit,
              icon: const Icon(Icons.edit_outlined),
              label: Text(l10n.personalOccasionEdit),
            ),
            TextButton.icon(
              key: const ValueKey('personal-occasion-delete'),
              onPressed: _busy || _stale ? null : _delete,
              icon: const Icon(Icons.delete_outline),
              label: Text(l10n.personalOccasionDelete),
            ),
          ],
        ),
      ),
    );
  }
}
