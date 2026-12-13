import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_widgets.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/presentation/financial_relationship_badge.dart';
import 'package:planact/features/calendar/domain/calendar_transaction.dart';
import 'package:planact/features/calendar/presentation/calendar_transaction_tile.dart';
import 'package:planact/features/notes/domain/calendar_note.dart';
import 'package:planact/features/notes/presentation/calendar_note_tile.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/features/scheduling/presentation/occurrence_status_label.dart';

import 'dart:async';

import 'package:planact/features/scheduling/application/planned_occurrences.dart';
import 'package:planact/features/calendar/presentation/planned_occurrence_widgets.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:planact/app/theme/planact_status_colors.dart';
import 'package:planact/app/theme/commitment_identity_palette.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/calendar/application/week_timeline.dart';
import 'package:planact/features/calendar/domain/holiday_provider.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/commitments/presentation/commitment_identity_marker.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';

abstract final class WeekTimelineGeometry {
  static const hourHeight = 120.0;
  static const minimumDayWidth = 112.0;
  static const minimumLaneWidth = 112.0;
  static const gutterWidth = 64.0;
  static double top(double minute) => minute * hourHeight / 60;
}

String calendarStatusLabel(OccurrenceStatus status) =>
    occurrenceStatusLabel(status);
IconData calendarStatusIcon(OccurrenceStatus status) => switch (status) {
  OccurrenceStatus.completed => Icons.check_circle_outline,
  OccurrenceStatus.cancelled => Icons.cancel_outlined,
  OccurrenceStatus.skipped => Icons.person_off_outlined,
  OccurrenceStatus.overdue => Icons.history,
  OccurrenceStatus.rescheduled => Icons.swap_horiz,
  OccurrenceStatus.deferred => Icons.update,
  OccurrenceStatus.pendingDecision => Icons.help_outline,
  OccurrenceStatus.due => Icons.notifications_active_outlined,
  OccurrenceStatus.scheduled => Icons.schedule,
};

class WeekTimelineView extends StatefulWidget {
  const WeekTimelineView({
    super.key,
    required this.date,
    required this.commitments,
    required this.occurrences,
    required this.holidays,
    this.loader,
    this.plannedLoader,
    this.onTap,
    this.onOccurrenceTap,
    this.onAdd,
    this.occasionLoader,
    this.occasionsRevision = 0,
    this.onOccasionEdit,
    this.onOccasionDelete,
    this.noteLoader,
    this.transactionLoader,
    this.summaryReader,
    this.onOpenOccurrenceRelationships,
    this.onTransactionTap,
    this.notesRevision = 0,
    this.onNoteTap,
    this.onNoteDelete,
    this.bottomContentPadding = 0,
  });
  final FinancialRelationshipSummaryReader? summaryReader;
  final Future<void> Function(StableId)? onOpenOccurrenceRelationships;
  final JalaliDate date;
  final double bottomContentPadding;
  final List<Commitment> commitments;
  final Map<String, List<Occurrence>> occurrences;
  final IranianHolidayProvider holidays;
  final Future<Map<String, List<Occurrence>>> Function(LocalDate)? loader;
  final Future<PlannedOccurrenceRange> Function(LocalDate, LocalDate)?
  plannedLoader;
  final ValueChanged<Commitment>? onTap;
  final ValueChanged<Occurrence>? onOccurrenceTap;
  final VoidCallback? onAdd;
  final Future<List<CalendarNote>> Function(LocalDate, LocalDate)? noteLoader;
  final Future<List<PersonalOccasionOccurrence>> Function(LocalDate, LocalDate)?
  occasionLoader;
  final int occasionsRevision;
  final ValueChanged<PersonalOccasion>? onOccasionEdit;
  final ValueChanged<PersonalOccasion>? onOccasionDelete;
  final int notesRevision;
  final ValueChanged<CalendarNote>? onNoteTap;
  final ValueChanged<CalendarNote>? onNoteDelete;
  final Future<List<CalendarTransaction>> Function(LocalDate, LocalDate)?
  transactionLoader;
  final ValueChanged<CalendarTransaction>? onTransactionTap;
  @override
  State<WeekTimelineView> createState() => _WeekTimelineViewState();
}

class _WeekTimelineViewState extends State<WeekTimelineView> {
  late final ScrollController _vertical;
  final _agendaScroll = ScrollController();
  final _dayKeys = List.generate(7, (_) => GlobalKey());
  final _dayBodyKeys = List.generate(7, (_) => GlobalKey());
  bool _positionAgenda = true;
  final _headerScroll = ScrollController();
  final _bodyScroll = ScrollController();
  bool _syncing = false;
  Future<
    (
      PlannedOccurrenceRange,
      List<CalendarNote>,
      List<CalendarTransaction>,
      FinancialRelationshipSummaries?,
      List<PersonalOccasionOccurrence>,
    )
  >?
  _future;
  List<PersonalOccasionOccurrence> _occasions = [];
  List<CalendarNote> _notes = [];
  List<CalendarTransaction> _transactions = [];
  FinancialRelationshipSummaries? _summaries;
  void _sync(ScrollController source, ScrollController target) {
    if (_syncing || !source.hasClients || !target.hasClients) return;
    _syncing = true;
    target.jumpTo(source.offset.clamp(0, target.position.maxScrollExtent));
    _syncing = false;
  }

  @override
  void initState() {
    super.initState();
    _vertical = ScrollController(
      initialScrollOffset: WeekTimelineGeometry.top(
        WeekTimeline.initialMinute(widget.date, DateTime.now()),
      ),
    );
    _headerScroll.addListener(() => _sync(_headerScroll, _bodyScroll));
    _bodyScroll.addListener(() => _sync(_bodyScroll, _headerScroll));
    _load();
  }

  bool _resetScroll = false;

  void _load() {
    final start = WeekTimeline.localDate(WeekTimeline.startOfWeek(widget.date));
    final planned = widget.plannedLoader;
    final loader = widget.loader;
    final occasionLoader = widget.occasionLoader;
    _occasions = [];
    final noteLoader = widget.noteLoader;
    _summaries = null;
    _notes = [];
    _transactions = [];
    final transactionLoader = widget.transactionLoader;
    final summaryReader = widget.summaryReader;
    final occurrences = widget.occurrences;
    _future =
        planned == null &&
            loader == null &&
            noteLoader == null &&
            occasionLoader == null &&
            transactionLoader == null &&
            summaryReader == null
        ? null
        : Future.sync(() async {
            final notes =
                await noteLoader?.call(start, start.addDays(7)) ??
                <CalendarNote>[];
            final range = planned != null
                ? await planned(start, start.addDays(7))
                : PlannedOccurrenceRange(
                    recorded: loader == null
                        ? occurrences
                        : await loader(start),
                    preview: const {},
                  );
            final transactions =
                await transactionLoader?.call(start, start.addDays(7)) ??
                <CalendarTransaction>[];
            final summaries = await summaryReader?.readScopedSummaries(
              occurrenceIds: {
                for (final list in range.recorded.values)
                  for (final occurrence in list) occurrence.id,
              },
              transactionIds: {for (final item in transactions) item.entry.id},
            );
            final occasions =
                await occasionLoader?.call(start, start.addDays(7)) ??
                <PersonalOccasionOccurrence>[];
            return (range, notes, transactions, summaries, occasions);
          });
  }

  @override
  void didUpdateWidget(WeekTimelineView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date ||
        oldWidget.occurrences != widget.occurrences ||
        oldWidget.commitments != widget.commitments ||
        oldWidget.loader != widget.loader ||
        oldWidget.plannedLoader != widget.plannedLoader ||
        oldWidget.occasionLoader != widget.occasionLoader ||
        oldWidget.occasionsRevision != widget.occasionsRevision ||
        oldWidget.noteLoader != widget.noteLoader ||
        oldWidget.transactionLoader != widget.transactionLoader ||
        oldWidget.notesRevision != widget.notesRevision ||
        oldWidget.summaryReader != widget.summaryReader) {
      _load();
      if (oldWidget.date != widget.date) {
        _resetScroll = true;
        _positionAgenda = true;
      }
    }
  }

  @override
  void dispose() {
    _vertical.dispose();
    _agendaScroll.dispose();
    _headerScroll.dispose();
    _bodyScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_future == null) return _content(widget.occurrences);
    return FutureBuilder<
      (
        PlannedOccurrenceRange,
        List<CalendarNote>,
        List<CalendarTransaction>,
        FinancialRelationshipSummaries?,
        List<PersonalOccasionOccurrence>,
      )
    >(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
            child: CircularProgressIndicator(
              semanticsLabel: planActL10n(context)
                  .weekTimelineViewBuildSemanticsLabel,
            ),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(planActL10n(context).weekTimelineViewBuildChildren),
                TextButton(
                  onPressed: () => setState(_load),
                  child: Text(planActL10n(context).commonRetry),
                ),
              ],
            ),
          );
        }
        _occasions = snapshot.data?.$5 ?? [];
        _notes = snapshot.data?.$2 ?? [];
        _transactions = snapshot.data?.$3 ?? [];
        _summaries = snapshot.data?.$4;
        return _content(
          snapshot.data?.$1.recorded ?? const {},
          snapshot.data?.$1.preview ?? const {},
        );
      },
    );
  }

  Widget _content(
    Map<String, List<Occurrence>> data, [
    Map<String, List<PlannedOccurrenceSlot>> previews = const {},
  ]) {
    if (_resetScroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _resetScroll && _vertical.hasClients) {
          _resetScroll = false;
          _vertical.jumpTo(
            WeekTimelineGeometry.top(
              WeekTimeline.initialMinute(widget.date, DateTime.now()),
            ).clamp(0, _vertical.position.maxScrollExtent),
          );
        }
      });
    }
    final days = WeekTimeline.dates(widget.date);
    final entries = <String, (Commitment, _WeekSlot)>{};
    for (final commitment in widget.commitments) {
      for (final occurrence in data[commitment.id.value] ?? <Occurrence>[]) {
        final day = JalaliDate.fromDateTime(
          WeekTimeline.displayDate(occurrence.currentScheduledAt),
        );
        if (days.contains(day)) {
          entries[occurrence.id.value] = (
            commitment,
            _WeekSlot.recorded(occurrence),
          );
        }
      }
    }
    for (final commitment in widget.commitments) {
      for (final slot
          in previews[commitment.id.value] ?? <PlannedOccurrenceSlot>[]) {
        if (days.contains(
          JalaliDate.fromDateTime(slot.date.toUtcDateForCalculation()),
        )) {
          entries['preview:${slot.occurrenceKey}'] = (
            commitment,
            _WeekSlot.preview(slot),
          );
        }
      }
    }
    final scaler = MediaQuery.textScalerOf(context);
    final theme = Theme.of(context);
    double measured(String text, TextStyle? style, double width) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout(maxWidth: width);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final laneWidth =
        WeekTimelineGeometry.minimumLaneWidth * math.max(1, scaler.scale(1));
    // A visual footprint, never an inferred scheduled duration.
    final relationshipHeight =
        _summaries?.occurrences.values.any(
              (summary) =>
                  summary.activeTransactionCount > 0 || summary.hasHistory,
            ) ==
            true
        ? (widget.onOpenOccurrenceRelationships == null ? 64.0 : 112.0) *
              math.max(1.0, scaler.scale(1))
        : 0.0;
    final cardHeight =
        relationshipHeight +
        math.max(
          96.0,
          measured(
                PersianCopy.planactAppBuildLabelText,
                theme.textTheme.titleMedium,
                laneWidth - 16,
              ) +
              measured(
                PersianCopy.weekTimelineViewCardHeightMessage,
                theme.textTheme.bodySmall,
                laneWidth - 16,
              ) +
              OccurrenceStatus.values
                  .map(
                    (s) => measured(
                      calendarStatusLabel(s),
                      theme.textTheme.bodySmall,
                      laneWidth - 38,
                    ),
                  )
                  .reduce(math.max) +
              20,
        );
    final segments = [
      for (final entry in entries.entries)
        if (entry.value.$2.currentScheduledAt is DateTime)
          ...segmentTimelineSpan(
            TimelineSpan(
              entry.key,
              WeekTimeline.displayDate(entry.value.$2.currentScheduledAt),
            ),
          ),
    ];
    final lanes = layoutTimelineLanes(
      segments,
      pointFootprintMinutes:
          (cardHeight + 4) * 60 / WeekTimelineGeometry.hourHeight,
    );
    final maxLanes = lanes.fold<int>(
      1,
      (value, lane) => math.max(value, lane.laneCount),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Use actual available width, including text scaling and point lanes.
        // Dense starts are not conflicts; prefer readable rows over wider columns.
        if (constraints.maxWidth <
            WeekTimelineGeometry.gutterWidth + 7 * laneWidth * maxLanes) {
          return _agenda(
            days,
            entries.values.toList(),
            constraints.maxWidth,
            constraints.maxHeight,
          );
        }
        return Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(PlanActSpacing.sm),
              child: Text(PersianCopy.weekTimelineViewContentChildren),
            ),
            if (entries.isEmpty &&
                _notes.isEmpty &&
                _occasions.isEmpty &&
                _transactions.isEmpty)
              const Text(PersianCopy.weekTimelineViewContentChildren2),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = math.max(
                    (constraints.maxWidth - WeekTimelineGeometry.gutterWidth) /
                        7,
                    laneWidth * maxLanes,
                  );
                  // The all-day region scrolls independently for dense days; headers stay
                  // above hours. Header and body horizontal offsets are synchronized.
                  final headerHeight = math.min(
                    constraints.maxHeight * .4,
                    math.max(120.0, scaler.scale(16) * 5),
                  );
                  final timelineHeight =
                      24 * WeekTimelineGeometry.hourHeight + cardHeight;
                  return Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: WeekTimelineGeometry.gutterWidth,
                            height: headerHeight,
                            child: const Center(
                              child: Text(
                                PersianCopy.weekTimelineViewContentChildren3,
                              ),
                            ),
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              key: const ValueKey('week-header-scroll'),
                              controller: _headerScroll,
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final day in days)
                                    SizedBox(
                                      width: width,
                                      height: headerHeight,
                                      child: SingleChildScrollView(
                                        child: Column(
                                          children: [
                                            Text(
                                              PersianDateFormatter.date(day),
                                              textAlign: TextAlign.center,
                                              style: theme.textTheme.titleMedium
                                                  ?.copyWith(
                                                    color:
                                                        widget.holidays
                                                            .holidaysFor(day)
                                                            .isNotEmpty
                                                        ? PlanActStatusColors.of(
                                                            context,
                                                          ).holiday
                                                        : null,
                                                  ),
                                            ),
                                            for (final holiday
                                                in widget.holidays.holidaysFor(
                                                  day,
                                                ))
                                              Text(
                                                holiday.title,
                                                textAlign: TextAlign.center,
                                                style: theme
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(
                                                      color:
                                                          PlanActStatusColors.of(
                                                            context,
                                                          ).holiday,
                                                    ),
                                              ),
                                            if (!widget.holidays
                                                .hasCompleteOfficialCoverage(
                                                  day.year,
                                                ))
                                              const Text(
                                                PersianCopy
                                                    .weekTimelineViewContentChildren4,
                                              ),
                                            for (final entry in entries.values)
                                              if (entry.$2.currentScheduledAt
                                                      is LocalDate &&
                                                  JalaliDate.fromDateTime(
                                                        WeekTimeline.displayDate(
                                                          entry
                                                              .$2
                                                              .currentScheduledAt,
                                                        ),
                                                      ) ==
                                                      day)
                                                _card(entry.$1, entry.$2, null),
                                            for (final item in _transactionsFor(
                                              day,
                                            ))
                                              _transactionTile(item),
                                            for (final occasion
                                                in _occasionsFor(day))
                                              _occasionTile(occasion),
                                            for (final note in _notesFor(day))
                                              _noteTile(note),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          key: const ValueKey('week-hour-scroll'),
                          controller: _vertical,
                          padding: EdgeInsets.only(
                            bottom: widget.bottomContentPadding,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: WeekTimelineGeometry.gutterWidth,
                                height: timelineHeight,
                                child: Stack(
                                  children: [
                                    for (var hour = 0; hour < 24; hour++)
                                      Positioned(
                                        top:
                                            hour *
                                            WeekTimelineGeometry.hourHeight,
                                        left: 0,
                                        right: 0,
                                        child: Text(
                                          PersianNumbers.format(
                                            '${hour.toString().padLeft(2, '0')}:00',
                                          ),
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.labelMedium,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: SingleChildScrollView(
                                  key: const ValueKey('week-body-scroll'),
                                  controller: _bodyScroll,
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (final day in days)
                                        SizedBox(
                                          width: width,
                                          height: timelineHeight,
                                          child: Stack(
                                            children: [
                                              for (
                                                var hour = 0;
                                                hour < 24;
                                                hour++
                                              )
                                                Positioned(
                                                  top:
                                                      hour *
                                                      WeekTimelineGeometry
                                                          .hourHeight,
                                                  left: 0,
                                                  right: 0,
                                                  child: const Divider(
                                                    height: 1,
                                                  ),
                                                ),
                                              for (final lane in lanes)
                                                if (lane.segment.day == day)
                                                  PositionedDirectional(
                                                    top:
                                                        WeekTimelineGeometry.top(
                                                          lane
                                                              .segment
                                                              .startMinute,
                                                        ),
                                                    start:
                                                        lane.lane *
                                                        width /
                                                        lane.laneCount,
                                                    width:
                                                        width / lane.laneCount,
                                                    height: cardHeight,
                                                    child: _card(
                                                      entries[lane.segment.id]!
                                                          .$1,
                                                      entries[lane.segment.id]!
                                                          .$2,
                                                      lane.segment.startMinute,
                                                    ),
                                                  ),
                                              Positioned.fill(
                                                child: IgnorePointer(
                                                  child: _CurrentTimeIndicator(
                                                    day: day,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _agenda(
    List<JalaliDate> days,
    List<(Commitment, _WeekSlot)> entries,
    double width,
    double viewportHeight,
  ) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleMedium!;
    var headingHeight = 48.0;
    for (final day in days) {
      final painter = TextPainter(
        text: TextSpan(
          text: PersianCopy.weekTimelineViewPainterText(
            (PersianDateFormatter.date(day)).toString(),
          ),
          style: style,
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: math.max(1, width - 2 * PlanActSpacing.lg));
      headingHeight = math.max(
        headingHeight,
        painter.height + 2 * PlanActSpacing.sm,
      );
      painter.dispose();
    }
    if (_positionAgenda) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_agendaScroll.hasClients || !_positionAgenda) return;
        final selected = days.indexOf(widget.date);
        var offset = 0.0;
        for (var index = 0; index < (selected < 0 ? 0 : selected); index++) {
          final body =
              _dayBodyKeys[index].currentContext?.findRenderObject()
                  as RenderSliver?;
          if (body?.geometry == null) return;
          offset += headingHeight + body!.geometry!.scrollExtent;
        }
        _agendaScroll.jumpTo(
          offset.clamp(0, _agendaScroll.position.maxScrollExtent),
        );
        _positionAgenda = false;
      });
    }
    final selectedIndex = days.indexOf(widget.date);
    final initialDay = selectedIndex < 0 ? 0 : selectedIndex;
    return CustomScrollView(
      key: const ValueKey('week-agenda-scroll'),
      // Only seven durable days are loaded. Lay out that bounded content so the
      // initial day can be revealed exactly, including dense earlier days.
      scrollCacheExtent: const ScrollCacheExtent.pixels(double.maxFinite),
      controller: _agendaScroll,
      slivers: [
        for (var index = 0; index < days.length; index++)
          SliverMainAxisGroup(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _AgendaDayHeading(
                  height: headingHeight,
                  child: Material(
                    key: _dayKeys[index],
                    color: days[index] == JalaliDate.now()
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surface,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: PlanActSpacing.lg,
                        vertical: PlanActSpacing.sm,
                      ),
                      child: Semantics(
                        header: true,
                        child: Text(
                          PersianCopy.weekTimelineViewAgendaDelegate2(
                            (PersianDateFormatter.date(days[index])).toString(),
                            (days[index] == JalaliDate.now()
                                    ? PersianCopy.weekTimelineViewAgendaDelegate
                                    : '')
                                .toString(),
                          ),
                          style: style.copyWith(
                            color: days[index] == JalaliDate.now()
                                ? theme.colorScheme.onPrimaryContainer
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                key: _dayBodyKeys[index],
                child: Padding(
                  padding: const EdgeInsets.all(PlanActSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (entries.isEmpty &&
                          _notes.isEmpty &&
                          _occasions.isEmpty &&
                          _transactions.isEmpty &&
                          index == initialDay) ...[
                        const Text(
                          PersianCopy.weekTimelineViewContentChildren2,
                        ),
                        if (widget.onAdd != null)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              onPressed: widget.onAdd,
                              icon: const Icon(Icons.add),
                              label: const Text(PersianCopy.commonQuickAdd),
                            ),
                          ),
                      ],
                      for (final holiday in widget.holidays.holidaysFor(
                        days[index],
                      ))
                        Text(
                          holiday.title,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: PlanActStatusColors.of(context).holiday,
                          ),
                        ),
                      if (!widget.holidays.hasCompleteOfficialCoverage(
                            days[index].year,
                          ) ||
                          (index == initialDay &&
                              days.any(
                                (day) => !widget.holidays
                                    .hasCompleteOfficialCoverage(day.year),
                              )))
                        const Text(
                          PersianCopy.weekTimelineViewContentChildren4,
                        ),
                      ..._agendaEntries(days[index], entries),
                    ],
                  ),
                ),
              ),
            ],
          ),
        // Allow Friday/today to align at the top without hiding earlier days.
        SliverToBoxAdapter(child: SizedBox(height: viewportHeight)),
      ],
    );
  }

  List<Widget> _agendaEntries(
    JalaliDate day,
    List<(Commitment, _WeekSlot)> entries,
  ) {
    final items =
        entries
            .where(
              (entry) =>
                  JalaliDate.fromDateTime(
                    WeekTimeline.displayDate(entry.$2.currentScheduledAt),
                  ) ==
                  day,
            )
            .toList()
          ..sort((a, b) {
            final aStart = a.$2.currentScheduledAt;
            final bStart = b.$2.currentScheduledAt;
            if (aStart is LocalDate && bStart is! LocalDate) return -1;
            if (bStart is LocalDate && aStart is! LocalDate) return 1;
            final order = WeekTimeline.displayDate(aStart)
                .compareTo(WeekTimeline.displayDate(bStart));
            return order != 0 ? order : a.$2.key.compareTo(b.$2.key);
          });
    final notes = _notesFor(day);
    final transactions = _transactionsFor(day);
    if (items.isEmpty &&
        notes.isEmpty &&
        _occasionsFor(day).isEmpty &&
        transactions.isEmpty) {
      return [const Text(PersianCopy.weekTimelineViewAgendaEntriesMessage)];
    }
    return [
      for (final occasion in _occasionsFor(day)) _occasionTile(occasion),
      for (final note in notes) _noteTile(note),
      for (final item in transactions) _transactionTile(item),
      for (final entry in items) _agendaRow(entry.$1, entry.$2),
    ];
  }

  List<PersonalOccasionOccurrence> _occasionsFor(JalaliDate day) => _occasions
      .where((item) => item.date == LocalDate.fromDateTime(day.toDateTime()))
      .toList();
  Widget _occasionTile(PersonalOccasionOccurrence item) => PersonalOccasionTile(
    occurrence: item,
    onEdit: widget.onOccasionEdit == null
        ? null
        : () => widget.onOccasionEdit!(item.occasion),
    onDelete: widget.onOccasionDelete == null
        ? null
        : () => widget.onOccasionDelete!(item.occasion),
  );

  List<CalendarNote> _notesFor(JalaliDate day) => _notes
      .where((note) => note.date == LocalDate.fromDateTime(day.toDateTime()))
      .toList();

  List<CalendarTransaction> _transactionsFor(JalaliDate day) => _transactions
      .where((item) => JalaliDate.fromDateTime(item.localTime) == day)
      .toList();

  Widget _transactionTile(CalendarTransaction item) => CalendarTransactionTile(
    item: item,
    summary: _summaries?.transactions[item.entry.id],
    onTap: widget.onTransactionTap == null
        ? null
        : () => widget.onTransactionTap!(item),
  );

  Widget _noteTile(CalendarNote note) => CalendarNoteTile(
    note: note,
    onEdit: widget.onNoteTap == null ? null : () => widget.onNoteTap!(note),
    onDelete: widget.onNoteDelete == null
        ? null
        : () => widget.onNoteDelete!(note),
  );

  Widget _agendaRow(Commitment commitment, _WeekSlot occurrence) {
    if (occurrence.preview != null) {
      return PlannedSlotTile(
        slot: occurrence.preview!,
        commitment: commitment,
        onTap: widget.onOccurrenceTap != null && occurrence.recorded != null
            ? () => widget.onOccurrenceTap!(occurrence.recorded!)
            : widget.onTap == null
            ? null
            : () => widget.onTap!(commitment),
      );
    }
    final theme = Theme.of(context);
    final start = occurrence.currentScheduledAt;
    final dateTime = WeekTimeline.displayDate(start);
    final time = start is LocalDate
        ? PersianCopy.weekTimelineViewContentChildren3
        : PersianNumbers.format(
            '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}',
          );
    return Material(
      key: ValueKey('week-card-${occurrence.key}'),
      color: theme.colorScheme.surface,
      child: InkWell(
        onTap: widget.onOccurrenceTap != null && occurrence.recorded != null
            ? () => widget.onOccurrenceTap!(occurrence.recorded!)
            : widget.onTap == null
            ? null
            : () => widget.onTap!(commitment),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: PlanActSpacing.md,
              horizontal: PlanActSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CommitmentIdentityMarker(commitment: commitment),
                const SizedBox(width: PlanActSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FinancialRelationshipBadge.transaction(
                        summary: _summaries
                            ?.occurrences[occurrence.recorded?.id]
                            ?.badgeSummary,
                      ),
                      if (widget.onOpenOccurrenceRelationships != null &&
                          (_summaries
                                  ?.occurrences[occurrence.recorded?.id]
                                  ?.hasRelationships ??
                              false))
                        TextButton.icon(
                          onPressed: () async {
                            await widget.onOpenOccurrenceRelationships!(
                              occurrence.recorded!.id,
                            );
                            if (mounted) setState(_load);
                          },
                          icon: const Icon(Icons.link),
                          label: Text(
                            planActL10n(context).relatedTransactionsTitle,
                          ),
                        ),
                      Text(time, style: theme.textTheme.labelLarge),
                      Text(
                        commitment.title,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: PlanActSpacing.xs),
                      Row(
                        children: [
                          Icon(calendarStatusIcon(occurrence.status)),
                          const SizedBox(width: PlanActSpacing.xs),
                          Expanded(
                            child: Text(
                              calendarStatusLabel(occurrence.status),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(Commitment commitment, _WeekSlot occurrence, double? minute) {
    if (occurrence.preview != null) {
      return PlannedSlotTile(
        slot: occurrence.preview!,
        commitment: commitment,
        onTap: widget.onOccurrenceTap != null && occurrence.recorded != null
            ? () => widget.onOccurrenceTap!(occurrence.recorded!)
            : widget.onTap == null
            ? null
            : () => widget.onTap!(commitment),
      );
    }
    final theme = Theme.of(context);
    final color = CommitmentIdentityPalette.resolve(
      commitment.color,
      commitment.id,
    );
    final foreground = CommitmentIdentityPalette.foreground(
      color,
      theme.brightness,
    );
    final time = minute == null
        ? PersianCopy.calendarCommitmentCardBuildText2
        : PersianNumbers.format(
            '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute.toInt() % 60).toString().padLeft(2, '0')}',
          );
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        key: ValueKey('week-card-${occurrence.key}'),
        color: CommitmentIdentityPalette.background(color, theme.brightness),
        borderRadius: PlanActRadius.chip,
        child: InkWell(
          onTap: widget.onOccurrenceTap != null && occurrence.recorded != null
              ? () => widget.onOccurrenceTap!(occurrence.recorded!)
              : widget.onTap == null
              ? null
              : () => widget.onTap!(commitment),
          borderRadius: PlanActRadius.chip,
          child: Semantics(
            button: true,
            label: PersianCopy.weekTimelineViewCardLabel2(
              (commitment.title).toString(),
              (time).toString(),
              (calendarStatusLabel(occurrence.status)).toString(),
              (minute == null ? '' : PersianCopy.weekTimelineViewCardLabel)
                  .toString(),
            ),
            child: MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.all(PlanActSpacing.xs),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FinancialRelationshipBadge.transaction(
                        summary: _summaries
                            ?.occurrences[occurrence.recorded?.id]
                            ?.badgeSummary,
                      ),
                      if (widget.onOpenOccurrenceRelationships != null &&
                          (_summaries
                                  ?.occurrences[occurrence.recorded?.id]
                                  ?.hasRelationships ??
                              false))
                        TextButton.icon(
                          onPressed: () async {
                            await widget.onOpenOccurrenceRelationships!(
                              occurrence.recorded!.id,
                            );
                            if (mounted) setState(_load);
                          },
                          icon: const Icon(Icons.link),
                          label: Text(
                            planActL10n(context).relatedTransactionsTitle,
                          ),
                        ),
                      Tooltip(
                        message: commitment.title,
                        child: Text(
                          commitment.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: foreground,
                          ),
                        ),
                      ),
                      Text(
                        time,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: foreground,
                        ),
                      ),
                      Row(
                        children: [
                          Icon(
                            calendarStatusIcon(occurrence.status),
                            color: foreground,
                            size: 18,
                          ),
                          const SizedBox(width: PlanActSpacing.xs),
                          Expanded(
                            child: Text(
                              calendarStatusLabel(occurrence.status),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: foreground,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AgendaDayHeading extends SliverPersistentHeaderDelegate {
  const _AgendaDayHeading({required this.height, required this.child});
  final double height;
  final Widget child;
  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => SizedBox.expand(child: child);
  @override
  bool shouldRebuild(_AgendaDayHeading oldDelegate) =>
      oldDelegate.height != height || oldDelegate.child != child;
}

class _CurrentTimeIndicator extends StatefulWidget {
  const _CurrentTimeIndicator({required this.day});
  final JalaliDate day;
  @override
  State<_CurrentTimeIndicator> createState() => _CurrentTimeIndicatorState();
}

class _CurrentTimeIndicatorState extends State<_CurrentTimeIndicator> {
  Timer? _timer;
  DateTime _now = DateTime.now();
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final minute = WeekTimeline.indicatorMinute(widget.day, _now);
    return Stack(
      children: [
        if (minute != null)
          Positioned(
            top: WeekTimelineGeometry.top(minute),
            left: 0,
            right: 0,
            child: Semantics(
              label: planActL10n(context).weekTimelineViewBuildLabel,
              child: Container(
                height: 2,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
      ],
    );
  }
}

class _WeekSlot {
  _WeekSlot.recorded(this.recorded) : preview = null;
  _WeekSlot.preview(this.preview) : recorded = null;
  final Occurrence? recorded;
  final PlannedOccurrenceSlot? preview;
  String get key => recorded?.id.value ?? 'preview:${preview!.occurrenceKey}';
  Object get currentScheduledAt =>
      recorded?.currentScheduledAt ?? preview!.scheduledAt;
  OccurrenceStatus get status => recorded!.status;
}
