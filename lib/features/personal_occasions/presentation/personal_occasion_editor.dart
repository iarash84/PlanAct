import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/presentation/planact_form_sheet.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/calendar/presentation/planned_occurrence_widgets.dart';
import 'package:planact/features/personal_occasions/application/personal_occasion_repository.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_widgets.dart';

class PersonalOccasionEditor extends StatefulWidget {
  const PersonalOccasionEditor({
    super.key,
    required this.repository,
    this.occasion,
  });
  final PersonalOccasionRepository repository;
  final PersonalOccasion? occasion;

  static Future<PersonalOccasion?> show(
    BuildContext context,
    PersonalOccasionRepository repository, {
    PersonalOccasion? occasion,
  }) => showModalBottomSheet<PersonalOccasion>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: false,
    enableDrag: true,
    showDragHandle: false,
    builder: (_) =>
        PersonalOccasionEditor(repository: repository, occasion: occasion),
  );

  @override
  State<PersonalOccasionEditor> createState() => _PersonalOccasionEditorState();
}

class _PersonalOccasionEditorState extends State<PersonalOccasionEditor> {
  late final _id = widget.occasion?.id ?? StableId.generate();
  late final _title = TextEditingController(text: widget.occasion?.title);
  late final _description = TextEditingController(
    text: widget.occasion?.description,
  );
  late final _year = TextEditingController(
    text: widget.occasion?.originalYear == null
        ? ''
        : PersianNumbers.format(widget.occasion!.originalYear!),
  );
  late int? _month = widget.occasion?.month;
  late int? _day = widget.occasion?.day;
  late bool _annual = widget.occasion?.annual ?? true;
  late PersonalOccasionType _type =
      widget.occasion?.type ?? PersonalOccasionType.other;
  bool _saving = false;
  bool _stale = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _year.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _stale) return;
    final l10n = planActL10n(context);
    final rawYear = PersianNumbers.normalizeDigits(_year.text).trim();
    final year = rawYear.isEmpty ? null : int.tryParse(rawYear);
    if (_title.text.trim().isEmpty ||
        _month == null ||
        _day == null ||
        (rawYear.isNotEmpty && year == null) ||
        (!_annual && year == null)) {
      setState(() => _error = l10n.personalOccasionRequired);
      return;
    }
    // Validate before entering the command; invalid dates are not save failures.
    try {
      PersonalOccasion(
        id: _id,
        title: _title.text,
        type: _type,
        month: _month!,
        day: _day!,
        originalYear: year,
        annual: _annual,
      );
    } catch (_) {
      setState(() => _error = l10n.personalOccasionInvalidDate);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await SavePersonalOccasion(widget.repository)(
        id: _id,
        title: _title.text,
        description: _description.text,
        type: _type,
        month: _month!,
        day: _day!,
        originalYear: year,
        annual: _annual,
        expectedRevision: widget.occasion?.revision ?? 0,
      );
      if (!mounted) return;
      setState(() => _saving = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context, saved);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _stale = error is StalePersonalOccasion;
        _error = _stale
            ? l10n.personalOccasionStale
            : l10n.personalOccasionSaveFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    return PopScope(
      canPop: !_saving,
      child: PlanActFormSheet(
        title: widget.occasion == null
            ? l10n.personalOccasionCreate
            : l10n.personalOccasionEdit,
        primaryKey: const ValueKey('personal-occasion-save'),
        onPrimary: _stale ? null : _save,
        isLoading: _saving,
        error: _error,
        child: AbsorbPointer(
          absorbing: _saving,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: PlanActSpacing.lg,
            children: [
              TextField(
                key: const ValueKey('personal-occasion-title'),
                controller: _title,
                decoration: InputDecoration(
                  labelText: l10n.calendarNoteTitleField,
                ),
              ),
              DropdownButtonFormField<PersonalOccasionType>(
                key: const ValueKey('personal-occasion-type'),
                initialValue: _type,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.personalOccasionType,
                ),
                items: [
                  for (final type in PersonalOccasionType.values)
                    DropdownMenuItem(
                      value: type,
                      child: Row(
                        children: [
                          Icon(personalOccasionIcon(type)),
                          const SizedBox(width: PlanActSpacing.sm),
                          Expanded(
                            child: Text(
                              personalOccasionTypeLabel(context, type),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _type = value);
                },
              ),
              SwitchListTile.adaptive(
                key: const ValueKey('personal-occasion-annual'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.personalOccasionAnnual),
                subtitle: Text(
                  _annual
                      ? l10n.personalOccasionAnnualHint
                      : l10n.personalOccasionOnce,
                ),
                value: _annual,
                onChanged: (value) => setState(() => _annual = value),
              ),
              Text(
                l10n.personalOccasionJalaliDate,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              TextButton.icon(
                key: const ValueKey('personal-occasion-date'),
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(l10n.calendarNoteChooseDate),
                onPressed: () async {
                  final year = int.tryParse(
                    PersianNumbers.normalizeDigits(_year.text).trim(),
                  );
                  var initial = JalaliDate.now();
                  if (year != null && _month != null && _day != null) {
                    try {
                      final draft = JalaliDate(year, _month!, _day!);
                      // Drafts can be invalid while being edited (including
                      // Esfand 30 with a nonleap year). Browsing must not throw
                      // or silently repair the retained anchor/year.
                      draft.toDateTime();
                      initial = draft;
                    } catch (_) {
                      // This is only the picker's browsing cursor. No draft
                      // component changes unless a date is explicitly accepted.
                    }
                  }
                  final picked = await pickPlannedDate(context, initial);
                  if (picked == null || !mounted) return;
                  setState(() {
                    _month = picked.month;
                    _day = picked.day;
                    _year.text = PersianNumbers.format(picked.year);
                  });
                },
              ),
              DropdownButtonFormField<int>(
                key: ValueKey('personal-occasion-month-${_month ?? 0}'),
                initialValue: _month,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.personalOccasionMonth,
                ),
                items: [
                  for (var month = 1; month <= 12; month++)
                    DropdownMenuItem(
                      value: month,
                      child: Text(PersianDateFormatter.monthNames[month - 1]),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _month = value;
                  if (_day != null && _day! > (value! <= 6 ? 31 : 30)) {
                    _day = null;
                  }
                }),
              ),
              DropdownButtonFormField<int>(
                key: ValueKey('personal-occasion-day-${_day ?? 0}'),
                initialValue: _day,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.personalOccasionDay,
                ),
                items: [
                  for (
                    var day = 1;
                    day <= ((_month ?? 1) <= 6 ? 31 : 30);
                    day++
                  )
                    DropdownMenuItem(
                      value: day,
                      child: Text(PersianNumbers.format(day)),
                    ),
                ],
                onChanged: (value) => setState(() => _day = value),
              ),
              TextField(
                key: const ValueKey('personal-occasion-year'),
                controller: _year,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.personalOccasionOriginalYear,
                  helperText: _annual
                      ? l10n.personalOccasionYearHint
                      : l10n.personalOccasionYearRequired,
                ),
              ),
              TextField(
                key: const ValueKey('personal-occasion-description'),
                controller: _description,
                minLines: 2,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: l10n.calendarNoteDescriptionField,
                ),
              ),
              Text(l10n.personalOccasionNoEffects),
            ],
          ),
        ),
      ),
    );
  }
}
