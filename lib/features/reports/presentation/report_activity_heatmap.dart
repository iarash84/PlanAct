import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';

/// Read-only full Jalali year over the already filtered report snapshot.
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
  late int _year;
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
    _year = JalaliDate.fromDateTime(date).year;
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
    final start = JalaliDate(_year, 1, 1);
    final offset = start.weekDay - 1;
    final yearDays = List.generate(
      12,
      (i) => JalaliDate(_year, i + 1, 1).monthLength,
    ).fold<int>(0, (sum, length) => sum + length);
    final weeks = (yearDays + offset + 6) ~/ 7;
    final maximum = widget.counts.entries
        .where(
          (e) =>
              JalaliDate.fromDateTime(e.key).year == _year &&
              widget.filter.dateMatches(e.key),
        )
        .fold<int>(0, (value, e) => math.max(value, e.value));
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final cell = math.max(48.0, 48.0 * scale);
    final monthStarts = <int, int>{};
    var dayIndex = offset;
    for (var month = 1; month <= 12; month++) {
      monthStarts[dayIndex ~/ 7] = month;
      dayIndex += JalaliDate(_year, month, 1).monthLength;
    }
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
                  _year <= JalaliDate.fromDateTime(widget.filter.from).year
                  ? null
                  : () => setState(() {
                      _year--;
                      _selected = null;
                    }),
              icon: const BackButtonIcon(),
            ),
            Expanded(
              child: Text(
                PersianNumbers.format(_year),
                textAlign: TextAlign.center,
              ),
            ),
            IconButton(
              tooltip: l.reportsActivityNext,
              onPressed: _year >= JalaliDate.fromDateTime(widget.filter.to).year
                  ? null
                  : () => setState(() {
                      _year++;
                      _selected = null;
                    }),
              icon: const Icon(Icons.arrow_forward),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                SizedBox(height: cell),
                for (var weekday = 0; weekday < 7; weekday++)
                  SizedBox(
                    width: cell,
                    height: cell,
                    child: Center(
                      child: Semantics(
                        label: PersianDateFormatter.weekdayNames[weekday],
                        excludeSemantics: true,
                        child: Text(
                          PersianDateFormatter.compactWeekdayNames[weekday],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                key: ValueKey('report-activity-year:$_year'),
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var week = 0; week < weeks; week++)
                      Column(
                        children: [
                          SizedBox(
                            width: cell,
                            height: cell,
                            child: OverflowBox(
                              alignment: AlignmentDirectional.centerStart,
                              maxWidth: cell * 4,
                              child: monthStarts.containsKey(week)
                                  ? Text(
                                      PersianDateFormatter
                                          .monthNames[monthStarts[week]! - 1],
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ),
                          for (var weekday = 0; weekday < 7; weekday++)
                            if (week * 7 + weekday < offset ||
                                week * 7 + weekday >= offset + yearDays)
                              SizedBox(width: cell, height: cell)
                            else
                              _cell(
                                start.addDays(week * 7 + weekday - offset),
                                cell,
                                maximum,
                              ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: PlanActSpacing.md),
        Wrap(
          spacing: PlanActSpacing.sm,
          runSpacing: PlanActSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(l.reportsActivityLess),
            for (var level = 0; level <= 4; level++)
              Container(
                width: PlanActSpacing.lg,
                height: PlanActSpacing.lg,
                decoration: BoxDecoration(
                  color: _background(level),
                  borderRadius: PlanActRadius.chip,
                ),
              ),
            Text(l.reportsActivityMore),
          ],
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
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Color _background(int level) {
    final scheme = Theme.of(context).colorScheme;
    return switch (level) {
      0 => scheme.surfaceContainerHighest,
      1 => Color.alphaBlend(
        scheme.primary.withValues(alpha: .25),
        scheme.surface,
      ),
      2 => Color.alphaBlend(
        scheme.primary.withValues(alpha: .5),
        scheme.surface,
      ),
      3 => Color.alphaBlend(
        scheme.primary.withValues(alpha: .75),
        scheme.surface,
      ),
      _ => scheme.primary,
    };
  }

  Widget _cell(JalaliDate date, double extent, int maximum) {
    final civil = reportDate(date.toDateTime());
    final available = widget.filter.dateMatches(civil);
    final count = available ? widget.counts[civil] ?? 0 : 0;
    final future = civil.isAfter(reportDate(widget.now));
    final scheme = Theme.of(context).colorScheme;
    final selected = _selected == date;
    final level = count == 0 ? 0 : (count * 4 + maximum - 1) ~/ maximum;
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
          child: Padding(
            padding: const EdgeInsets.all(0),
            child: Material(
              color: !available || future && count == 0
                  ? scheme.surfaceContainerLow
                  : _background(level),
              shape: RoundedRectangleBorder(
                borderRadius: PlanActRadius.chip,
                side: BorderSide(
                  color: selected ? scheme.primary : scheme.outlineVariant,
                  width: selected ? 2 : 1,
                ),
              ),
              child: InkWell(
                key: ValueKey(
                  'report-activity:${date.year}-${date.month}-${date.day}',
                ),
                borderRadius: PlanActRadius.chip,
                onTap: () => setState(() => _selected = date),
                child: Center(
                  child: Text(
                    !available
                        ? '—'
                        : future && count == 0
                        ? '◷'
                        : PersianNumbers.format(count),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color:
                          ThemeData.estimateBrightnessForColor(
                                _background(level),
                              ) ==
                              Brightness.dark
                          ? Colors.white
                          : Colors.black,
                    ),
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
