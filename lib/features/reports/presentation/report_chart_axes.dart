import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';

/// Measures the real label style and scaler rather than imposing a scroll width.
/// Three readable lines are preferable to a tall, letter-by-letter category.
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

  static double _axisWidth(BuildContext context, double width) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return math.min(120 * scale, width * .35);
  }

  static bool fits(BuildContext context, double width, List<String> labels) {
    if (labels.isEmpty) return true;
    final slot =
        (width - _axisWidth(context, width) - PlanActSpacing.sm) /
        labels.length;
    final scaler = MediaQuery.textScalerOf(context);
    if (slot < scaler.scale(24)) return false;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: Theme.of(context).textTheme.labelSmall,
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 3,
      )..layout(maxWidth: math.max(1, slot - PlanActSpacing.sm));
      final overflow = painter.didExceedMaxLines;
      painter.dispose();
      if (overflow) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final plotHeight = height * math.min(scale, 2);
    return LayoutBuilder(
      builder: (context, constraints) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: _axisWidth(context, constraints.maxWidth),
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
              child: Column(
                children: [
                  SizedBox(
                    height: plotHeight,
                    width: double.infinity,
                    child: chart,
                  ),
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
          ],
        );
      },
    );
  }
}
