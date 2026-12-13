import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_widgets.dart';
import 'package:planact/features/commitments/application/cycle_outcome_progress_reader.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/calendar/domain/calendar_visibility.dart';
import 'package:planact/features/calendar/domain/calendar_transaction.dart';
import 'package:planact/features/calendar/presentation/calendar_transaction_tile.dart';
import 'package:planact/features/finance/presentation/transaction_direction.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/notes/domain/calendar_note.dart';
import 'package:planact/features/notes/presentation/calendar_note_tile.dart';
import 'package:planact/core/localization/persian_copy.g.dart';

import 'dart:math' as math;

import 'package:planact/features/scheduling/application/planned_occurrences.dart';
import 'package:planact/features/commitments/application/checklist_repository.dart';
import 'package:planact/features/calendar/presentation/planned_occurrence_widgets.dart';

import 'package:planact/app/theme/commitment_identity_palette.dart';
import 'package:planact/features/calendar/application/week_timeline.dart';
import 'package:planact/features/calendar/presentation/week_timeline_view.dart';

import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_status_colors.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/features/reminders/domain/reminder.dart';
import 'package:planact/features/calendar/presentation/calendar_commitment_card.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/core/presentation/planact_month_swipe.dart';
import 'package:planact/features/calendar/domain/holiday_provider.dart';
import 'package:planact/features/commitments/domain/commitment.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({
    super.key,
    required this.commitments,
    required this.scheduledDates,
    this.onCommitmentTap,
    this.onAdd,
    this.occurrences = const {},
    this.reminderRules = const [],
    this.onOccurrenceTap,
    this.initialDate,
    this.weekLoader,
    this.monthLoader,
    this.plannedLoader,
    this.occasionLoader,
    this.occasionsRevision = 0,
    this.onOccasionEdit,
    this.onOccasionDelete,
    this.noteLoader,
    this.visibility = const CalendarVisibility(),
    this.visibilityReady = true,
    this.visibilityLoadFailed = false,
    this.onRetryVisibility,
    this.transactionLoader,
    this.summaryReader,
    this.progressReader,
    this.onOpenOccurrenceRelationships,
    this.onTransactionTap,
    this.notesRevision = 0,
    this.onNoteTap,
    this.onNoteDelete,
    this.checklistRepository,
    this.onChecklistUpdated,
    this.holidayProvider = const IranianHolidayProvider(),
    this.bottomContentPadding = 0,
  });

  final FinancialRelationshipSummaryReader? summaryReader;
  final CycleOutcomeProgressReader? progressReader;
  final Future<void> Function(StableId)? onOpenOccurrenceRelationships;
  final CalendarVisibility visibility;
  final bool visibilityReady;
  final bool visibilityLoadFailed;
  final VoidCallback? onRetryVisibility;
  final Future<List<CalendarTransaction>> Function(LocalDate, LocalDate)?
  transactionLoader;
  final ValueChanged<CalendarTransaction>? onTransactionTap;
  final List<Commitment> commitments;
  final double bottomContentPadding;
  final Future<List<CalendarNote>> Function(LocalDate, LocalDate)? noteLoader;
  final Future<List<PersonalOccasionOccurrence>> Function(LocalDate, LocalDate)?
  occasionLoader;
  final int occasionsRevision;
  final ValueChanged<PersonalOccasion>? onOccasionEdit;
  final ValueChanged<PersonalOccasion>? onOccasionDelete;
  final int notesRevision;
  final ValueChanged<CalendarNote>? onNoteTap;
  final ValueChanged<CalendarNote>? onNoteDelete;
  final ChecklistRepository? checklistRepository;
  final Future<void> Function()? onChecklistUpdated;
  final Future<Map<String, List<Occurrence>>> Function(LocalDate)? weekLoader;
  final Future<Map<String, List<Occurrence>>> Function(LocalDate, LocalDate)?
  monthLoader;
  final Future<PlannedOccurrenceRange> Function(LocalDate, LocalDate)?
  plannedLoader;
  final JalaliDate? initialDate;
  final IranianHolidayProvider holidayProvider;
  final Map<String, List<DateTime>> scheduledDates;
  final Map<String, List<Occurrence>> occurrences;
  final List<ReminderRule> reminderRules;
  final ValueChanged<Commitment>? onCommitmentTap;
  final ValueChanged<Occurrence>? onOccurrenceTap;
  final VoidCallback? onAdd;

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  IranianHolidayProvider get _holidayProvider => widget.holidayProvider;
  late JalaliDate _month;
  late JalaliDate _selectedDay;
  bool _week = false;
  int _weekPositionRevision = 0;
  int _monthRevision = 0;
  bool _monthLoading = false;
  bool _monthError = false;
  Map<JalaliDate, List<Commitment>> _monthItems = {};
  Map<JalaliDate, Map<String, List<Occurrence>>> _monthOccurrences = {};
  Map<String, List<PlannedOccurrenceSlot>> _monthPreviews = {};
  Map<LocalDate, List<CalendarNote>> _monthNotes = {};
  List<PersonalOccasionOccurrence> _monthOccasions = [];
  List<CalendarTransaction> _monthTransactions = [];
  FinancialRelationshipSummaries? _monthSummaries;
  final _monthScroll = ScrollController();
  Map<StableId, CycleOutcomeProgress> _cycleProgress = {};
  bool _progressError = false;
  Set<StableId> _progressCycles = {};
  int _progressRequest = 0;
  final Set<(JalaliDate, StableId)> _expandedCards = {};

  Future<void> _loadProgress(Set<StableId> cycles) async {
    final request = ++_progressRequest;
    try {
      final result = await widget.progressReader?.readOutcomeProgress(cycles);
      if (!mounted || request != _progressRequest) return;
      setState(() {
        _cycleProgress = result ?? {};
        _progressError = false;
      });
    } catch (_) {
      if (!mounted || request != _progressRequest) return;
      setState(() {
        _cycleProgress = {};
        _progressError = true;
      });
    }
  }

  @override
  void dispose() {
    _monthRevision++;
    _progressRequest++;
    _monthScroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant CalendarPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadMonth();
  }

  void _groupMonth(Map<String, List<Occurrence>> occurrences) {
    final items = <JalaliDate, Map<String, Commitment>>{};
    final grouped = <JalaliDate, Map<String, List<Occurrence>>>{};
    for (final item
        in widget.visibility.commitments
            ? widget.commitments
            : <Commitment>[]) {
      final id = item.id.value;
      void include(JalaliDate date) {
        if (date.year == _month.year && date.month == _month.month) {
          (items[date] ??= {})[id] = item;
        }
      }

      for (final occurrence in occurrences[id] ?? const <Occurrence>[]) {
        final date = JalaliDate.fromDateTime(
          _displayDate(occurrence.currentScheduledAt),
        );
        if (date.year != _month.year || date.month != _month.month) continue;
        include(date);
        ((grouped[date] ??= {})[id] ??= []).add(occurrence);
      }
      // Legacy fixtures may have dates without recorded occurrence details.
      for (final slot in _monthPreviews[id] ?? <PlannedOccurrenceSlot>[]) {
        include(JalaliDate.fromDateTime(slot.date.toUtcDateForCalculation()));
      }
      if (widget.monthLoader == null && widget.plannedLoader == null) {
        for (final date in widget.scheduledDates[id] ?? const <DateTime>[]) {
          include(JalaliDate.fromDateTime(_displayDate(date)));
        }
      }
    }
    _monthItems = {
      for (final entry in items.entries) entry.key: entry.value.values.toList(),
    };
    _monthOccurrences = grouped;
  }

  Future<void> _loadMonth() async {
    final revision = ++_monthRevision;
    _progressRequest++;
    _cycleProgress = {};
    _progressError = false;
    _progressCycles = {};
    final loader = widget.visibility.commitments ? widget.monthLoader : null;
    final plannedLoader = widget.visibility.commitments
        ? widget.plannedLoader
        : null;
    final occasionLoader = widget.visibility.occasions
        ? widget.occasionLoader
        : null;
    final noteLoader = widget.visibility.notes ? widget.noteLoader : null;
    final transactionLoader = widget.visibility.hasFinancialItems
        ? widget.transactionLoader
        : null;
    _monthSummaries = null;
    _monthTransactions = [];
    _monthNotes = {};
    _monthOccasions = [];
    _monthPreviews = {};
    _monthItems = {};
    _monthOccurrences = {};
    _monthError = false;
    _monthLoading =
        loader != null ||
        plannedLoader != null ||
        noteLoader != null ||
        occasionLoader != null ||
        transactionLoader != null ||
        widget.summaryReader != null ||
        widget.progressReader != null;
    if (!_monthLoading) {
      _groupMonth(widget.occurrences);
      return;
    }
    final start = LocalDate.fromDateTime(_month.toDateTime());
    final end = LocalDate.fromDateTime(
      JalaliDate(_month.year, _month.month, _month.monthLength).toDateTime(),
    );
    try {
      final transactions =
          await transactionLoader?.call(start, end.addDays(1)) ??
          <CalendarTransaction>[];
      final notes =
          await noteLoader?.call(start, end.addDays(1)) ?? <CalendarNote>[];
      final occasions =
          await occasionLoader?.call(start, end.addDays(1)) ??
          <PersonalOccasionOccurrence>[];
      final planned = await plannedLoader?.call(start, end.addDays(1));
      final result =
          planned?.recorded ??
          (loader == null
              ? widget.occurrences
              : await loader(start, end.addDays(1)));
      if (!mounted || revision != _monthRevision) return;
      final summaries = await widget.summaryReader?.readScopedSummaries(
        occurrenceIds: {
          for (final list in result.values)
            for (final occurrence in list) occurrence.id,
        },
        commitmentIds: {
          for (final commitment in widget.commitments)
            if (widget.visibility.commitments &&
                ((result[commitment.id.value]?.isNotEmpty ?? false) ||
                    (planned?.preview[commitment.id.value]?.isNotEmpty ??
                        false) ||
                    (widget.monthLoader == null &&
                        widget.plannedLoader == null &&
                        (widget
                                .scheduledDates[commitment.id.value]
                                ?.isNotEmpty ??
                            false))))
              commitment.id,
        },
        transactionIds: {for (final item in transactions) item.entry.id},
      );
      if (!mounted || revision != _monthRevision) return;
      setState(() {
        _monthSummaries = summaries;
        _monthTransactions = transactions;
        _monthOccasions = occasions;
        _monthPreviews = planned?.preview ?? {};
        _monthNotes = {};
        for (final note in notes) {
          (_monthNotes[note.date] ??= []).add(note);
        }
        _groupMonth(result);
        _monthLoading = false;
        _progressCycles = widget.visibility.commitments
            ? {
                for (final list in result.values)
                  for (final occurrence in list) occurrence.cycleId,
                for (final list
                    in (planned?.preview ??
                            <String, List<PlannedOccurrenceSlot>>{})
                        .values)
                  for (final slot in list) slot.cycleId,
              }
            : {};
      });
      await _loadProgress(_progressCycles);
    } catch (_) {
      if (!mounted || revision != _monthRevision) return;
      setState(() {
        _monthLoading = false;
        _monthError = true;
      });
    }
  }

  void _moveMonth(int delta) {
    setState(() {
      _month = _month.addMonths(delta);
      _selectedDay = JalaliDate(
        _month.year,
        _month.month,
        math.min(_selectedDay.day, _month.monthLength),
      );
      _loadMonth();
    });
  }

  @override
  void initState() {
    super.initState();
    final today = widget.initialDate ?? JalaliDate.now();
    _month = JalaliDate(today.year, today.month, 1);
    _selectedDay = today;
    _loadMonth();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!widget.visibilityReady) {
      return Center(
        child: widget.visibilityLoadFailed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(planActL10n(context).calendarVisibilityLoadError),
                  TextButton(
                    onPressed: widget.onRetryVisibility,
                    child: Text(planActL10n(context).commonRetry),
                  ),
                ],
              )
            : const CircularProgressIndicator(),
      );
    }
    final today = JalaliDate.now();
    final holidays = _holidayProvider.holidaysForMonth(
      _month.year,
      _month.month,
    );
    final leading = _month.weekDay - 1;
    final cellCount = ((leading + _month.monthLength + 6) ~/ 7) * 7;
    final selectedItems = _commitmentsFor(_selectedDay);
    final selectedOccasions = _occasionsFor(_selectedDay);
    final selectedNotes = _notesFor(_selectedDay);
    final selectedTransactions = _transactionsFor(_selectedDay);

    final toggle = SizedBox(
      width: double.infinity,
      child: SegmentedButton<bool>(
        key: const ValueKey('calendar-mode-toggle'),
        showSelectedIcon: false,
        style: ButtonStyle(padding: WidgetStateProperty.all(EdgeInsets.zero)),
        segments: [
          ButtonSegment(
            value: false,
            label: Text(
              planActL10n(context).calendarPageToggleLabel,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ButtonSegment(
            value: true,
            label: Text(
              planActL10n(context).calendarPageToggleLabel2,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
        selected: {_week},
        onSelectionChanged: (value) => setState(() {
          _week = value.single;
          _month = JalaliDate(_selectedDay.year, _selectedDay.month, 1);
          if (!_week) _loadMonth();
        }),
      ),
    );
    final dateButton = TextButton(
      key: const ValueKey('calendar-pick-date'),
      onPressed: () async {
        final date = await pickPlannedDate(context, _selectedDay);
        if (date == null || !mounted) return;
        setState(() {
          _selectedDay = date;
          _month = JalaliDate(date.year, date.month, 1);
          _weekPositionRevision++;
          if (!_week) _loadMonth();
        });
      },
      child: Text(planActL10n(context).calendarPageDateButtonLabel),
    );
    final todayButton = TextButton(
      key: const ValueKey('calendar-return-today'),
      onPressed: () => setState(() {
        final current = JalaliDate.now();
        _weekPositionRevision++;
        _selectedDay = current;
        _month = JalaliDate(current.year, current.month, 1);
        if (!_week) _loadMonth();
      }),
      child: Text(planActL10n(context).commonToday),
    );
    final dates = WeekTimeline.dates(_selectedDay);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PlanActSpacing.md,
            vertical: PlanActSpacing.sm,
          ),
          child: toggle,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: PlanActSpacing.md),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              alignment: WrapAlignment.start,
              spacing: PlanActSpacing.sm,
              children: [todayButton, if (_week) dateButton],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: PlanActSpacing.md),
          child: _CalendarHeader(
            title: _week
                ? '${PersianDateFormatter.date(dates.first)} — ${PersianDateFormatter.date(dates.last)}'
                : PersianDateFormatter.month(_month),
            previousLabel: _week
                ? planActL10n(context).calendarPageBuildTooltip
                : planActL10n(context).planactJalaliDatePickerBuildTooltip,
            nextLabel: _week
                ? planActL10n(context).calendarPageBuildTooltip2
                : planActL10n(context).planactJalaliDatePickerBuildTooltip2,
            onPrevious: () => _week
                ? setState(() => _selectedDay = _selectedDay.addDays(-7))
                : _moveMonth(-1),
            onNext: () => _week
                ? setState(() => _selectedDay = _selectedDay.addDays(7))
                : _moveMonth(1),
          ),
        ),
        Expanded(
          child: _week
              ? WeekTimelineView(
                  onOpenOccurrenceRelationships:
                      widget.onOpenOccurrenceRelationships,
                  summaryReader: widget.summaryReader,
                  key: ValueKey(_weekPositionRevision),
                  bottomContentPadding: widget.bottomContentPadding,
                  date: _selectedDay,
                  commitments: widget.visibility.commitments
                      ? widget.commitments
                      : const [],
                  occurrences: widget.occurrences,
                  holidays: _holidayProvider,
                  loader: widget.visibility.commitments
                      ? widget.weekLoader
                      : null,
                  plannedLoader: widget.visibility.commitments
                      ? widget.plannedLoader
                      : null,
                  onTap: widget.onCommitmentTap,
                  onOccurrenceTap: widget.onOccurrenceTap,
                  onAdd: widget.onAdd,
                  occasionLoader: widget.visibility.occasions
                      ? widget.occasionLoader
                      : null,
                  occasionsRevision: widget.occasionsRevision,
                  onOccasionEdit: widget.onOccasionEdit,
                  onOccasionDelete: widget.onOccasionDelete,
                  noteLoader: widget.visibility.notes
                      ? widget.noteLoader
                      : null,
                  transactionLoader: widget.visibility.hasFinancialItems
                      ? widget.transactionLoader
                      : null,
                  onTransactionTap: widget.onTransactionTap,
                  notesRevision: widget.notesRevision,
                  onNoteTap: widget.onNoteTap,
                  onNoteDelete: widget.onNoteDelete,
                )
              : ListView(
                  controller: _monthScroll,
                  padding: EdgeInsets.fromLTRB(
                    PlanActSpacing.md,
                    0,
                    PlanActSpacing.md,
                    PlanActSpacing.xl + widget.bottomContentPadding,
                  ),
                  children: [
                    if (!_holidayProvider.hasCompleteOfficialCoverage(
                      _month.year,
                    ))
                      Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: PlanActSpacing.sm,
                        ),
                        child: Text(
                          planActL10n(context).calendarPageBuildChildren,
                        ),
                      ),
                    if (_monthLoading)
                      Column(
                        children: [
                          LinearProgressIndicator(),
                          Text(planActL10n(context).calendarPageBuildChildren2),
                        ],
                      )
                    else if (_monthError)
                      Column(
                        children: [
                          Text(planActL10n(context).calendarPageBuildChildren3),
                          TextButton(
                            onPressed: () => setState(() {
                              _loadMonth();
                            }),
                            child: Text(planActL10n(context).commonRetry),
                          ),
                        ],
                      ),
                    if (!_monthLoading &&
                        !_monthError &&
                        _monthItems.isEmpty &&
                        _monthNotes.isEmpty &&
                        _monthOccasions.isEmpty &&
                        _monthTransactions.isEmpty)
                      Text(planActL10n(context).calendarPageBuildChildren4),
                    const SizedBox(height: PlanActSpacing.md),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final scaler = MediaQuery.textScalerOf(context);
                        // Seven columns stay in the viewport, including on narrow phones.
                        // The documented narrow-grid exception applies to width, not height.
                        final cellWidth = (constraints.maxWidth - 6 * 3) / 7;
                        final labelStyle = theme.textTheme.labelMedium
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurfaceVariant,
                            );
                        double textHeight(String text, TextStyle? style) {
                          final painter = TextPainter(
                            text: TextSpan(text: text, style: style),
                            textDirection: Directionality.of(context),
                            textScaler: scaler,
                          )..layout(maxWidth: cellWidth - 4);
                          final height = painter.height;
                          painter.dispose();
                          return height;
                        }

                        final compact = PersianDateFormatter.weekdayNames.any((
                          name,
                        ) {
                          final painter = TextPainter(
                            text: TextSpan(text: name, style: labelStyle),
                            textDirection: Directionality.of(context),
                            textScaler: scaler,
                          )..layout();
                          final tooWide = painter.width > cellWidth;
                          painter.dispose();
                          return tooWide;
                        });
                        final numberHeight = List.generate(
                          _month.monthLength,
                          (index) => textHeight(
                            PersianNumbers.format(index + 1),
                            theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ).reduce(math.max);
                        final markerPainter = TextPainter(
                          text: TextSpan(
                            text: planActL10n(context)
                                .calendarPageMarkerPainterText,
                            style: theme.textTheme.labelSmall,
                          ),
                          textDirection: Directionality.of(context),
                          textScaler: scaler,
                        )..layout(maxWidth: cellWidth - 8);
                        final markerHeight =
                            markerPainter.preferredLineHeight * 2 + 8;
                        markerPainter.dispose();
                        final holidayHeight = textHeight(
                          planActL10n(context).calendarPageHolidayHeightMessage,
                          theme.textTheme.labelSmall,
                        );
                        double weekHeight(int week) {
                          const cellVerticalPadding = 8.0;
                          const todayBorderExtent = 4.0;
                          var height = 48.0;
                          for (var column = 0; column < 7; column++) {
                            final day = week * 7 + column - leading + 1;
                            if (day < 1 || day > _month.monthLength) continue;
                            final date = JalaliDate(
                              _month.year,
                              _month.month,
                              day,
                            );
                            final items = _commitmentsFor(date);
                            final itemCount =
                                items.length +
                                _notesFor(date).length +
                                _occasionsFor(date).length +
                                _transactionsFor(date).length;
                            final hasHoliday = holidays.any(
                              (holiday) => holiday.date == date,
                            );
                            final overflowHeight = itemCount > 2
                                ? textHeight(
                                    '+${PersianNumbers.format(itemCount - 2)}',
                                    theme.textTheme.labelSmall,
                                  )
                                : 0.0;
                            height = math.max(
                              height,
                              numberHeight +
                                  (hasHoliday ? holidayHeight : 0) +
                                  math.min(itemCount, 2) * (markerHeight + 2) +
                                  overflowHeight +
                                  PlanActSpacing.sm +
                                  (itemCount > 0 ? cellVerticalPadding : 0) +
                                  (date == today ? todayBorderExtent : 0),
                            );
                          }
                          return height;
                        }

                        return Column(
                          children: [
                            Row(
                              children: List.generate(7, (index) {
                                final name =
                                    PersianDateFormatter.weekdayNames[index];
                                return Expanded(
                                  child: Semantics(
                                    label: name,
                                    child: ExcludeSemantics(
                                      child: Text(
                                        compact
                                            ? PersianDateFormatter
                                                  .compactWeekdayNames[index]
                                            : name,
                                        textAlign: TextAlign.center,
                                        style: labelStyle,
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: PlanActSpacing.xs),
                            PlanActMonthSwipe(
                              key: const ValueKey('calendar-month-grid'),
                              onMonthStep: _moveMonth,
                              child: Column(
                                children: List.generate(cellCount ~/ 7, (week) {
                                  final height = weekHeight(week);
                                  return Padding(
                                    padding: EdgeInsets.only(
                                      top: week == 0 ? 0 : 3,
                                    ),
                                    child: SizedBox(
                                      height: height,
                                      child: GridView.builder(
                                        padding: EdgeInsets.zero,
                                        physics:
                                            const NeverScrollableScrollPhysics(),
                                        itemCount: 7,
                                        gridDelegate:
                                            SliverGridDelegateWithFixedCrossAxisCount(
                                              crossAxisCount: 7,
                                              crossAxisSpacing: 3,
                                              mainAxisExtent: height,
                                            ),
                                        itemBuilder: (context, column) {
                                          final index = week * 7 + column;
                                          final day = index - leading + 1;
                                          if (day < 1 ||
                                              day > _month.monthLength) {
                                            return const SizedBox.shrink();
                                          }
                                          final date = JalaliDate(
                                            _month.year,
                                            _month.month,
                                            day,
                                          );
                                          final items = _commitmentsFor(date);
                                          return _CalendarDay(
                                            date: date,
                                            selected: _selectedDay == date,
                                            isToday: today == date,
                                            holidays: holidays
                                                .where(
                                                  (holiday) =>
                                                      holiday.date == date,
                                                )
                                                .toList(),
                                            commitments: items,
                                            occasions: _occasionsFor(date),
                                            notes: _notesFor(date),
                                            transactions: _transactionsFor(
                                              date,
                                            ),
                                            markerHeight: markerHeight,
                                            onTap: () => setState(
                                              () => _selectedDay = date,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
                            const SizedBox(height: PlanActSpacing.lg),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                PersianDateFormatter.relative(_selectedDay),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: PlanActSpacing.sm),
                    for (final holiday in _holidayProvider.holidaysFor(
                      _selectedDay,
                    ))
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: PlanActSpacing.xs,
                        ),
                        child: Text(
                          _holidayLabel(holiday),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: PlanActStatusColors.of(context).holiday,
                          ),
                        ),
                      ),
                    if (_monthLoading || _monthError)
                      Text(planActL10n(context).calendarPageBuildChildren5)
                    else if (selectedItems.isEmpty &&
                        selectedNotes.isEmpty &&
                        selectedOccasions.isEmpty &&
                        selectedTransactions.isEmpty)
                      Text(planActL10n(context).calendarPageBuildChildren6)
                    else
                      ...selectedItems.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(
                            bottom: PlanActSpacing.md,
                          ),
                          child: CalendarCommitmentCard(
                            key: ValueKey('calendar-card-${item.id.value}'),
                            detailsExpanded: _expandedCards.contains((
                              _selectedDay,
                              item.id,
                            )),
                            onDetailsExpandedChanged: (expanded) =>
                                setState(() {
                                  final key = (_selectedDay, item.id);
                                  if (expanded) {
                                    _expandedCards.add(key);
                                  } else {
                                    _expandedCards.remove(key);
                                  }
                                }),
                            cycleProgress: _cycleProgress,
                            progressError: _progressError,
                            onRetryProgress: () =>
                                _loadProgress(_progressCycles),
                            summary: _monthSummaries?.commitments[item.id],
                            occurrenceSummaries:
                                _monthSummaries?.occurrences ?? const {},
                            onOpenOccurrenceRelationships:
                                widget.onOpenOccurrenceRelationships == null
                                ? null
                                : (id) async {
                                    await widget.onOpenOccurrenceRelationships!(
                                      id,
                                    );
                                    if (mounted) await _loadMonth();
                                  },
                            commitment: item,
                            occurrences: _occurrencesFor(item),
                            previews:
                                (_monthPreviews[item.id.value] ??
                                        <PlannedOccurrenceSlot>[])
                                    .where(
                                      (slot) =>
                                          JalaliDate.fromDateTime(
                                            slot.date.toUtcDateForCalculation(),
                                          ) ==
                                          _selectedDay,
                                    )
                                    .toList(),
                            reminderRules: widget.reminderRules,
                            checklistRepository: widget.checklistRepository,
                            onChecklistUpdated: widget.onChecklistUpdated,
                            onOccurrenceTap: widget.onOccurrenceTap,
                            onTap: widget.onCommitmentTap == null
                                ? null
                                : () => widget.onCommitmentTap!(item),
                          ),
                        ),
                      ),
                    if (!_monthLoading && !_monthError)
                      for (final item in selectedTransactions)
                        CalendarTransactionTile(
                          summary: _monthSummaries?.transactions[item.entry.id],
                          item: item,
                          onTap: widget.onTransactionTap == null
                              ? null
                              : () => widget.onTransactionTap!(item),
                        ),
                    if (!_monthLoading && !_monthError)
                      for (final occasion in selectedOccasions)
                        PersonalOccasionTile(
                          occurrence: occasion,
                          onEdit: widget.onOccasionEdit == null
                              ? null
                              : () => widget.onOccasionEdit!(occasion.occasion),
                          onDelete: widget.onOccasionDelete == null
                              ? null
                              : () =>
                                    widget.onOccasionDelete!(occasion.occasion),
                        ),
                    if (!_monthLoading && !_monthError)
                      for (final note in selectedNotes)
                        CalendarNoteTile(
                          note: note,
                          onEdit: widget.onNoteTap == null
                              ? null
                              : () => widget.onNoteTap!(note),
                          onDelete: widget.onNoteDelete == null
                              ? null
                              : () => widget.onNoteDelete!(note),
                        ),
                  ],
                ),
        ),
      ],
    );
  }

  DateTime _displayDate(Object value) => switch (value) {
    DateTime date => date.isUtc ? date.toLocal() : date,
    LocalDate date => DateTime(date.year, date.month, date.day),
    _ => throw StateError('Unsupported occurrence date'),
  };

  List<Occurrence> _occurrencesFor(Commitment item) =>
      _monthOccurrences[_selectedDay]?[item.id.value] ?? const [];

  List<Commitment> _commitmentsFor(JalaliDate date) =>
      _monthItems[date] ?? const [];

  List<CalendarTransaction> _transactionsFor(JalaliDate date) =>
      _monthTransactions
          .where(
            (item) => item.date == LocalDate.fromDateTime(date.toDateTime()),
          )
          .toList();

  List<PersonalOccasionOccurrence> _occasionsFor(JalaliDate day) =>
      _monthOccasions
          .where(
            (item) => item.date == LocalDate.fromDateTime(day.toDateTime()),
          )
          .toList();

  List<CalendarNote> _notesFor(JalaliDate date) =>
      _monthNotes[LocalDate.fromDateTime(date.toDateTime())] ?? const [];
}

String _holidayLabel(CalendarHoliday holiday) => switch (holiday.kind) {
  CalendarHolidayKind.weekend => holiday.title,
  CalendarHolidayKind.officialFixed || CalendarHolidayKind.officialVariable =>
    PersianCopy.calendarPageHolidayLabelMessage((holiday.title).toString()),
  CalendarHolidayKind.special =>
    PersianCopy.calendarPageCalendarHolidayKindSpecial(
      (holiday.scope).toString(),
      (holiday.title).toString(),
    ),
};

class _CalendarHeader extends StatelessWidget {
  const _CalendarHeader({
    required this.title,
    required this.previousLabel,
    required this.nextLabel,
    required this.onPrevious,
    required this.onNext,
  });

  final String title;
  final String previousLabel;
  final String nextLabel;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 48,
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: Center(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IconButton(
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              padding: EdgeInsets.zero,
              tooltip: previousLabel,
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: IconButton(
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              padding: EdgeInsets.zero,
              tooltip: nextLabel,
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right),
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({
    required this.date,
    required this.selected,
    required this.isToday,
    required this.holidays,
    required this.commitments,
    required this.notes,
    required this.occasions,
    required this.transactions,
    required this.markerHeight,
    required this.onTap,
  });

  final JalaliDate date;
  final bool selected;
  final bool isToday;
  final List<CalendarHoliday> holidays;
  final List<Commitment> commitments;
  final List<CalendarNote> notes;
  final List<PersonalOccasionOccurrence> occasions;
  final List<CalendarTransaction> transactions;
  final double markerHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dateLabel = PersianDateFormatter.date(date);
    final count = PersianNumbers.format(commitments.length);
    final selectionLabel = selected
        ? planActL10n(context).calendarPageSelectionLabelMessage
        : '';
    final todayLabel = isToday
        ? planActL10n(context).calendarPageTodayLabelMessage
        : '';
    final holiday = holidays.isNotEmpty;
    final holidayLabel = holiday
        ? planActL10n(context).calendarPageHolidayLabelMessage2(
            (holidays
                    .map(_holidayLabel)
                    .join(planActL10n(context).commonListSeparator))
                .toString(),
          )
        : '';
    final countLabel = commitments.isEmpty
        ? planActL10n(context).calendarPageCountLabelMessage
        : planActL10n(context)
              .calendarPageCountLabelMessage2((count).toString());
    final noteLabel = notes.isEmpty
        ? ''
        : planActL10n(context).calendarNoteDaySummary(
            PersianNumbers.format(notes.length),
            notes
                .map((note) => note.title)
                .join(planActL10n(context).commonListSeparator),
          );
    final markers = [
      for (final item in commitments)
        (
          id: item.id.value,
          title: item.title,
          color: CommitmentIdentityPalette.resolve(item.color, item.id),
        ),
      for (final note in notes)
        (id: note.id.value, title: note.title, color: note.color),
    ];
    final financialLabels = transactions
        .map((item) => calendarTransactionLabel(context, item))
        .toList();
    final markerCount =
        markers.length + financialLabels.length + occasions.length;
    return Semantics(
      key: ValueKey('calendar-day-${date.day}'),
      button: true,
      selected: selected,
      label:
          '${planActL10n(context).calendarPageBuildLabel2((dateLabel).toString(), (selectionLabel).toString(), (todayLabel).toString(), (holidayLabel).toString(), (countLabel).toString(), (commitments.map((item) => item.title).join(planActL10n(context).commonListSeparator)).toString())} $noteLabel ${occasions.map((item) => '${personalOccasionTypeLabel(context, item.occasion.type)} ${item.occasion.title}').join('، ')}',
      onTap: onTap,
      child: Semantics(
        label: financialLabels.join(planActL10n(context).commonListSeparator),
        child: ExcludeSemantics(
          child: Material(
            animationDuration: PlanActMotion.duration(
              context,
              PlanActMotion.short,
            ),
            color: selected ? scheme.primaryContainer : scheme.surface,
            borderRadius: PlanActRadius.chip,
            child: InkWell(
              onTap: onTap,
              borderRadius: PlanActRadius.chip,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: PlanActRadius.chip,
                  border: isToday
                      ? Border.all(color: scheme.primary, width: 2)
                      : null,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // A month cell has a finite, text-scale-dependent height. The
                    // marker stack can legitimately be taller than that height on
                    // narrow screens, especially with large Persian text. Scale
                    // the complete cell content as one unit so it remains visible
                    // without producing a RenderFlex overflow or clipping an
                    // individual marker.
                    return FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.topCenter,
                      child: SizedBox(
                        width: constraints.maxWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              PersianNumbers.format(date.day),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: selected || isToday
                                    ? FontWeight.bold
                                    : FontWeight.w600,
                                color: holiday
                                    ? PlanActStatusColors.of(context).holiday
                                    : selected
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurface,
                              ),
                            ),
                            if (holiday)
                              Text(
                                planActL10n(context)
                                    .calendarPageHolidayHeightMessage,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: PlanActStatusColors.of(context)
                                      .holiday,
                                ),
                              ),
                            for (final occasion in occasions.take(2))
                              SizedBox(
                                key: ValueKey(
                                  'month-occasion-${date.day}-${occasion.occasion.id.value}',
                                ),
                                height: markerHeight,
                                child: PersonalOccasionIcon(
                                  type: occasion.occasion.type,
                                  semanticLabel: occasion.occasion.title,
                                ),
                              ),
                            for (final item in markers.take(
                              math.max(0, 2 - occasions.length),
                            ))
                              Container(
                                key: ValueKey(
                                  'month-title-${date.day}-${item.id}',
                                ),
                                height: markerHeight,
                                alignment: AlignmentDirectional.centerStart,
                                margin: const EdgeInsets.only(top: 2),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: PlanActRadius.chip,
                                  color: CommitmentIdentityPalette.background(
                                    item.color,
                                    theme.brightness,
                                  ),
                                ),
                                child: Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.start,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: CommitmentIdentityPalette.foreground(
                                      item.color,
                                      theme.brightness,
                                    ),
                                  ),
                                ),
                              ),
                            for (final item in transactions.take(
                              math.max(
                                0,
                                2 - markers.length - occasions.length,
                              ),
                            ))
                              Container(
                                key: ValueKey(
                                  'month-transaction-${date.day}-${item.entry.id.value}',
                                ),
                                height: markerHeight,
                                margin: const EdgeInsets.only(top: 2),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: PlanActRadius.chip,
                                  color:
                                      item.kind ==
                                          CalendarTransactionKind.expense
                                      ? scheme.secondaryContainer
                                      : transactionDirectionColors(
                                          context,
                                          item.entry,
                                        ).container,
                                  border: Border.all(
                                    color:
                                        item.kind ==
                                            CalendarTransactionKind.expense
                                        ? scheme.secondary
                                        : transactionDirectionColors(
                                            context,
                                            item.entry,
                                          ).foreground,
                                  ),
                                ),
                                child: Text(
                                  calendarTransactionLabel(context, item),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color:
                                        item.kind ==
                                            CalendarTransactionKind.expense
                                        ? scheme.onSecondaryContainer
                                        : transactionDirectionColors(
                                            context,
                                            item.entry,
                                          ).foreground,
                                  ),
                                ),
                              ),
                            if (markerCount > 2)
                              Text(
                                '+${PersianNumbers.format(markerCount - 2)}',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: selected
                                      ? scheme.onPrimaryContainer
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
