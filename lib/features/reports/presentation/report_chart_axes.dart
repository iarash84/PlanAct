import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';

/// Keeps category labels on their plotted columns at large text scales too.
/// Exact endpoint labels are supplied by the owner, never reverse-converted
/// from normalized geometry (in particular for rational temporal averages).
class ReportChartAxes extends StatelessWidget {
  const ReportChartAxes({
    super.key,
    required this.labels,
    required this.upper,
    required this.lower,
    required this.zero,
    required this.chart,
    this.zeroFraction = 1,
    this.height = 180,
  });
  final List<String> labels;
  final String upper, lower, zero;
  final double zeroFraction, height;
  final Widget chart;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final axisWidth = math.min(
      120.0 * scale,
      MediaQuery.sizeOf(context).width * .35,
    );
    final plotHeight = height * math.min(scale, 2);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: axisWidth,
          height: plotHeight,
          child: Stack(
            children: [
              Align(
                alignment: AlignmentDirectional.topStart,
                child: Text(
                  upper,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
              if (zeroFraction > 0 && zeroFraction < 1)
                Align(
                  alignment: AlignmentDirectional(-1, zeroFraction * 2 - 1),
                  child: Text(
                    zero,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              Align(
                alignment: AlignmentDirectional.bottomStart,
                child: Text(
                  lower,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: PlanActSpacing.sm),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = math.max(
                constraints.maxWidth,
                labels.length * 64.0 * scale,
              );
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      SizedBox(height: plotHeight, width: width, child: chart),
                      const SizedBox(height: PlanActSpacing.sm),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final label in labels)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: PlanActSpacing.xs,
                                ),
                                child: Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
