import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';

/// Compact read-only year overview; full-size daily details are separate.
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
    final yearDays = start
        .addMonths(12)
        .toDateTime()
        .difference(start.toDateTime())
        .inDays;
    final weeks = (yearDays + offset + 6) ~/ 7;
    final maximum = widget.counts.entries
        .where(
          (e) =>
              JalaliDate.fromDateTime(e.key).year == _year &&
              widget.filter.dateMatches(e.key),
        )
        .fold<int>(0, (value, e) => math.max(value, e.value));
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
        Row(
          children: [
            IconButton(
              tooltip: l.reportsActivityPrevious,
              onPressed:
                  _year <= JalaliDate.fromDateTime(widget.filter.from).year
                  ? null
                  : () => setState(() => _year--),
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
                  : () => setState(() => _year++),
              icon: const Icon(Icons.arrow_forward),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            // Overview geometry only: these cells deliberately have no tap action.
            final cell = math.min(11.0, constraints.maxWidth / weeks);
            final monthWeeks = <int, int>{};
            var index = offset;
            for (var month = 1; month <= 12; month++) {
              monthWeeks[index ~/ 7] = month;
              index += JalaliDate(_year, month, 1).monthLength;
            }
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: Column(
                key: ValueKey('report-activity-year:$_year'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Month ranges stay aligned with their actual week columns.
                  SizedBox(
                    width: cell * weeks,
                    child: Row(
                      children: [
                        for (var week = 0; week < weeks; week++)
                          SizedBox(
                            width: cell,
                            height: 40,
                            child: monthWeeks.containsKey(week)
                                ? OverflowBox(
                                    alignment: AlignmentDirectional.centerStart,
                                    maxWidth: cell * 4,
                                    child: RotatedBox(
                                      quarterTurns: 3,
                                      child: Text(
                                        PersianNumbers.format(
                                          monthWeeks[week]!,
                                        ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var week = 0; week < weeks; week++)
                        Column(
                          children: [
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
                ],
              ),
            );
          },
        ),
        const SizedBox(height: PlanActSpacing.sm),
        Wrap(
          spacing: PlanActSpacing.sm,
          runSpacing: PlanActSpacing.xs,
          children: [
            for (var month = 1; month <= 12; month++)
              Text(
                '${PersianNumbers.format(month)} ${PersianDateFormatter.monthNames[month - 1]}',
                style: Theme.of(context).textTheme.labelSmall,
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
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: _background(level),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            Text(l.reportsActivityMore),
          ],
        ),
        ExpansionTile(
          key: PageStorageKey('report-activity-details:$_year'),
          title: Text(l.reportsActivitySelect),
          children: [
            for (var month = 1; month <= 12; month++)
              ExpansionTile(
                key: PageStorageKey('report-activity-month:$_year-$month'),
                title: Text(PersianDateFormatter.monthNames[month - 1]),
                children: [
                  for (
                    var day = 1;
                    day <= JalaliDate(_year, month, 1).monthLength;
                    day++
                  )
                    ListTile(
                      minTileHeight: 48,
                      title: Text(_detail(JalaliDate(_year, month, day))),
                    ),
                ],
              ),
          ],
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
    return level == 0
        ? scheme.surfaceContainerHighest
        : Color.alphaBlend(
            scheme.primary.withValues(alpha: level / 4),
            scheme.surface,
          );
  }

  Widget _cell(JalaliDate date, double extent, int maximum) {
    final civil = reportDate(date.toDateTime());
    final available = widget.filter.dateMatches(civil);
    final count = available ? widget.counts[civil] ?? 0 : 0;
    final future = civil.isAfter(reportDate(widget.now));
    final scheme = Theme.of(context).colorScheme;
    final level = count == 0 ? 0 : (count * 4 + maximum - 1) ~/ maximum;
    return Semantics(
      key: ValueKey('report-activity:${date.year}-${date.month}-${date.day}'),
      label: _detail(date),
      child: SizedBox(
        width: extent,
        height: extent,
        child: Padding(
          padding: EdgeInsets.all(extent * .12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: !available || future && count == 0
                  ? scheme.surfaceContainerLow
                  : _background(level),
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: !available
                    ? scheme.outlineVariant.withValues(alpha: .35)
                    : future
                    ? scheme.outline
                    : scheme.outlineVariant,
                width: .5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
