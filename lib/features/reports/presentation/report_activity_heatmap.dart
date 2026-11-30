import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';

/// Read-only month window over the already filtered report snapshot.
class ReportActivityHeatmap extends StatefulWidget {
  const ReportActivityHeatmap({
    super.key,
    required this.counts,
    required this.filter,
    required this.now,
  });
  final Map<DateTime, int> counts;
  final ReportFilter filter;
  final DateTime now;

  @override
  State<ReportActivityHeatmap> createState() => _ReportActivityHeatmapState();
}

class _ReportActivityHeatmapState extends State<ReportActivityHeatmap> {
  late JalaliDate _month;
  JalaliDate? _selected;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    final today = reportDate(widget.now);
    final date = today.isBefore(widget.filter.from)
        ? widget.filter.from
        : today.isAfter(widget.filter.to)
        ? widget.filter.to
        : today;
    final jalali = JalaliDate.fromDateTime(date);
    _month = JalaliDate(jalali.year, jalali.month, 1);
    _selected = null;
  }

  @override
  void didUpdateWidget(covariant ReportActivityHeatmap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filter.from != widget.filter.from ||
        oldWidget.filter.to != widget.filter.to) {
      _reset();
    }
  }

  String _detail(JalaliDate date) {
    final l = planActL10n(context);
    final civil = reportDate(date.toDateTime());
    final state = !widget.filter.dateMatches(civil)
        ? l.reportsActivityOutside
        : [
            if (civil.isAfter(reportDate(widget.now))) l.reportsActivityFuture,
            (widget.counts[civil] ?? 0) == 0
                ? l.reportsActivityEmpty
                : l.reportsActivityCount(
                    PersianNumbers.format(widget.counts[civil]!),
                  ),
          ].join(' · ');
    return '${PersianDateFormatter.date(date)} ${PersianNumbers.format(date.year)}: $state';
  }

  @override
  Widget build(BuildContext context) {
    final l = planActL10n(context);
    final scheme = Theme.of(context).colorScheme;
    final first = JalaliDate.fromDateTime(widget.filter.from);
    final last = JalaliDate.fromDateTime(widget.filter.to);
    final maximum = widget.counts.values.fold<int>(0, math.max);
    final offset = _month.weekDay - 1;
    final slots = ((_month.monthLength + offset + 6) ~/ 7) * 7;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    // Unlike the main Calendar's approved dense-grid exception, targets remain
    // at least 48dp here; narrow reports can scroll this month horizontally.
    final cell = math.max(48.0, 48.0 * scale);
    return Column(
      key: const ValueKey('report-financial-activity'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.reportsActivityTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: PlanActSpacing.sm),
        Text(l.reportsActivityBasis),
        const SizedBox(height: PlanActSpacing.md),
        Row(
          children: [
            IconButton(
              tooltip: l.reportsActivityPrevious,
              onPressed:
                  _month.year == first.year && _month.month == first.month
                  ? null
                  : () => setState(() => _month = _month.addMonths(-1)),
              icon: const BackButtonIcon(),
            ),
            Expanded(
              child: Text(
                PersianDateFormatter.month(_month),
                textAlign: TextAlign.center,
              ),
            ),
            IconButton(
              tooltip: l.reportsActivityNext,
              onPressed: _month.year == last.year && _month.month == last.month
                  ? null
                  : () => setState(() => _month = _month.addMonths(1)),
              icon: const Icon(Icons.arrow_forward),
            ),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: cell * 7,
            child: Column(
              children: [
                Row(
                  children: [
                    for (var weekday = 0; weekday < 7; weekday++)
                      SizedBox(
                        width: cell,
                        child: Semantics(
                          label: PersianDateFormatter.weekdayNames[weekday],
                          excludeSemantics: true,
                          child: Text(
                            PersianDateFormatter.compactWeekdayNames[weekday],
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                for (var row = 0; row < slots ~/ 7; row++)
                  Row(
                    children: [
                      for (var column = 0; column < 7; column++)
                        _cell(row * 7 + column - offset + 1, cell, maximum),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: PlanActSpacing.md),
        Semantics(
          liveRegion: true,
          child: Text(
            _selected == null ? l.reportsActivitySelect : _detail(_selected!),
          ),
        ),
        Text(
          l.reportsActivityEmpty,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _cell(int day, double extent, int maximum) {
    if (day < 1 || day > _month.monthLength) {
      return SizedBox(width: extent, height: extent);
    }
    final date = JalaliDate(_month.year, _month.month, day);
    final civil = reportDate(date.toDateTime());
    final available = widget.filter.dateMatches(civil);
    final count = available ? widget.counts[civil] ?? 0 : 0;
    final future = civil.isAfter(reportDate(widget.now));
    final scheme = Theme.of(context).colorScheme;
    final selected = _selected == date;
    final background = !available || future && count == 0
        ? scheme.surfaceContainerLow
        : count == 0
        ? scheme.surfaceContainerHighest
        : count * 2 > maximum
        ? scheme.primary
        : scheme.primaryContainer;
    return SizedBox(
      width: extent,
      height: extent,
      child: Semantics(
        label: _detail(date),
        selected: selected,
        button: true,
        excludeSemantics: true,
        child: Tooltip(
          message: _detail(date),
          child: Material(
            color: background,
            shape: RoundedRectangleBorder(
              borderRadius: PlanActRadius.chip,
              side: BorderSide(
                color: selected ? scheme.primary : scheme.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
            child: InkWell(
              key: ValueKey('report-activity:${date.year}-${date.month}-$day'),
              borderRadius: PlanActRadius.chip,
              onTap: () => setState(() => _selected = date),
              child: Center(
                child: Text(
                  '${PersianNumbers.format(day)}\n${!available
                      ? '—'
                      : future && count == 0
                      ? '◷'
                      : PersianNumbers.format(count)}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: count > 0
                        ? count * 2 > maximum
                              ? scheme.onPrimary
                              : scheme.onPrimaryContainer
                        : scheme.onSurface,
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
