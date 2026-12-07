import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/app/theme/planact_status_colors.dart';
import 'package:planact/core/localization/planact_localizations.dart';

/// One monthly plot per currency. Only geometry uses floating point.
class ReportGroupedHorizontalChart extends StatelessWidget {
  const ReportGroupedHorizontalChart({
    super.key,
    required this.title,
    required this.labels,
    required this.seriesLabels,
    required this.values,
    required this.format,
  });

  final String title;
  final List<String> labels;
  final List<String> seriesLabels;
  final List<List<int>> values;
  final String Function(int) format;

  @override
  Widget build(BuildContext context) {
    assert(values.length == seriesLabels.length);
    assert(values.every((row) => row.length == labels.length));
    final theme = Theme.of(context);
    final roles = PlanActStatusColors.of(context);
    final colors = [roles.success, roles.attention];
    final maximum = values
        .expand((row) => row)
        .fold<int>(0, (maximum, value) => math.max(maximum, value.abs()));
    final signed = values.expand((row) => row).any((value) => value < 0);
    Size measure(
      String text,
      TextStyle? style, [
      double width = double.infinity,
    ]) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: width);
      final size = painter.size;
      painter.dispose();
      return size;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: PlanActSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: PlanActSpacing.md),
          Wrap(
            key: const ValueKey('monthly-cash-legend'),
            spacing: PlanActSpacing.lg,
            runSpacing: PlanActSpacing.sm,
            children: [
              for (var s = 0; s < seriesLabels.length; s++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ColoredBox(
                      color: colors[s % colors.length],
                      child: const SizedBox(
                        width: PlanActSpacing.md,
                        height: PlanActSpacing.md,
                      ),
                    ),
                    const SizedBox(width: PlanActSpacing.sm),
                    Flexible(child: Text(seriesLabels[s])),
                  ],
                ),
            ],
          ),
          if (labels.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: PlanActSpacing.md),
              child: Text(planActL10n(context).reportsMonthlyCashEmpty),
            ),
          if (signed) Text(planActL10n(context).reportBarChartBuildChildren),
          if (labels.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: PlanActSpacing.md),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final monthWidth = math.min(
                    constraints.maxWidth * .23,
                    labels
                        .map(
                          (label) =>
                              measure(label, theme.textTheme.labelMedium).width,
                        )
                        .fold<double>(0, math.max),
                  );
                  final plotStart = monthWidth + PlanActSpacing.md;
                  final available = constraints.maxWidth - plotStart;
                  final moneyWidth = math.min(
                    available * (signed ? .32 : .45),
                    values
                        .expand((row) => row)
                        .map(
                          (value) => measure(
                            format(value),
                            theme.textTheme.labelMedium,
                          ).width,
                        )
                        .fold<double>(0, math.max)
                        .ceilToDouble(),
                  );
                  final reserve = moneyWidth + PlanActSpacing.sm;
                  final plotWidth = math.max(
                    0.0,
                    available - reserve * (signed ? 2 : 1),
                  );
                  final origin = signed ? reserve + plotWidth / 2 : 0.0;
                  final extent = plotWidth / (signed ? 2 : 1);
                  final laneHeight = math.max(
                    PlanActSpacing.md,
                    values
                        .expand((row) => row)
                        .map(
                          (value) => measure(
                            format(value),
                            theme.textTheme.labelMedium,
                            moneyWidth,
                          ).height,
                        )
                        .fold<double>(0, math.max),
                  );
                  final barsHeight =
                      laneHeight * seriesLabels.length +
                      PlanActSpacing.sm * (seriesLabels.length - 1);
                  final heights = labels
                      .map(
                        (label) =>
                            math.max(
                              barsHeight,
                              measure(
                                label,
                                theme.textTheme.labelMedium,
                                monthWidth,
                              ).height,
                            ) +
                            PlanActSpacing.lg,
                      )
                      .toList();
                  return Stack(
                    key: const ValueKey('monthly-cash-plot'),
                    children: [
                      for (var tick = 0; tick <= 4; tick++)
                        PositionedDirectional(
                          key: ValueKey('monthly-cash-grid:$tick'),
                          start:
                              plotStart +
                              (signed ? reserve : 0) +
                              plotWidth * tick / 4,
                          top: 0,
                          bottom: 0,
                          width: 1,
                          child: ColoredBox(
                            color: tick == (signed ? 2 : 0)
                                ? theme.colorScheme.onSurfaceVariant
                                : theme.colorScheme.outlineVariant,
                          ),
                        ),
                      Column(
                        children: [
                          for (var i = 0; i < labels.length; i++)
                            SizedBox(
                              key: ValueKey('monthly-cash-group:$i'),
                              height: heights[i],
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: monthWidth,
                                    child: Text(
                                      labels[i],
                                      style: theme.textTheme.labelMedium,
                                    ),
                                  ),
                                  const SizedBox(width: PlanActSpacing.md),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        for (
                                          var s = 0;
                                          s < seriesLabels.length;
                                          s++
                                        ) ...[
                                          if (s > 0)
                                            const SizedBox(
                                              height: PlanActSpacing.sm,
                                            ),
                                          Semantics(
                                            label:
                                                '${labels[i]}، ${seriesLabels[s]}: ${format(values[s][i])}',
                                            child: ExcludeSemantics(
                                              child: SizedBox(
                                                height: laneHeight,
                                                child: Stack(
                                                  children: [
                                                    PositionedDirectional(
                                                      key: ValueKey(
                                                        'monthly-cash-bar:$i:$s',
                                                      ),
                                                      start:
                                                          origin +
                                                          (values[s][i] < 0
                                                              ? -extent *
                                                                    values[s][i]
                                                                        .abs() /
                                                                    maximum
                                                              : 0),
                                                      width: maximum == 0
                                                          ? 0
                                                          : extent *
                                                                values[s][i]
                                                                    .abs() /
                                                                maximum,
                                                      top:
                                                          (laneHeight -
                                                              PlanActSpacing
                                                                  .md) /
                                                          2,
                                                      height: PlanActSpacing.md,
                                                      child: ClipRRect(
                                                        borderRadius:
                                                            PlanActRadius.chip,
                                                        child: ColoredBox(
                                                          color:
                                                              colors[s %
                                                                  colors
                                                                      .length],
                                                        ),
                                                      ),
                                                    ),
                                                    PositionedDirectional(
                                                      key: ValueKey(
                                                        'monthly-cash-amount:$i:$s',
                                                      ),
                                                      start:
                                                          origin +
                                                          (maximum == 0
                                                              ? 0
                                                              : extent *
                                                                    values[s][i] /
                                                                    maximum) +
                                                          (values[s][i] < 0
                                                              ? -reserve
                                                              : PlanActSpacing
                                                                    .sm),
                                                      width: moneyWidth,
                                                      top: 0,
                                                      bottom: 0,
                                                      child: Align(
                                                        alignment:
                                                            AlignmentDirectional
                                                                .centerStart,
                                                        child: Text(
                                                          format(values[s][i]),
                                                          style: theme
                                                              .textTheme
                                                              .labelMedium,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
