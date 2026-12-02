import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/features/reports/presentation/report_chart_axes.dart';
import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_chart_palette.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/planact_spacing.dart';

class ReportBarDatum {
  const ReportBarDatum(this.label, this.value, this.formattedValue);
  final String label;
  final int value;
  final String formattedValue;
}

/// Exact values remain integers; only bar geometry uses a normalized ratio.
/// Signed series share a zero baseline, with negatives towards directional end.
class ReportBarChart extends StatelessWidget {
  const ReportBarChart({
    super.key,
    required this.title,
    required this.data,
    this.vertical = false,
    this.maximumMagnitude,
    this.signedAxis = false,
  });
  final String title;
  final List<ReportBarDatum> data;
  final bool vertical;
  final int? maximumMagnitude;
  final bool signedAxis;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final colors = PlanActChartPalette.of(context);
    final maximum =
        maximumMagnitude ??
        data.fold<int>(
          0,
          (max, d) => d.value.abs() > max ? d.value.abs() : max,
        );
    final signed = signedAxis || data.any((d) => d.value < 0);
    final high = data.reduce((a, b) => a.value > b.value ? a : b);
    final low = data.reduce((a, b) => a.value < b.value ? a : b);
    final upper = high.value > 0 ? high.value : 0;
    final lower = low.value < 0 ? low.value : 0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final showColumns =
            vertical &&
            ReportChartAxes.fits(
              context,
              constraints.maxWidth,
              data.map((d) => d.label).toList(),
            );
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: PlanActSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              if (signed)
                Text(planActL10n(context).reportBarChartBuildChildren),
              if (showColumns)
                ReportChartAxes(
                  labels: data.map((d) => d.label).toList(),
                  upper: upper == 0
                      ? PersianNumbers.format(0)
                      : high.formattedValue,
                  lower: lower == 0
                      ? PersianNumbers.format(0)
                      : low.formattedValue,
                  zero: PersianNumbers.format(0),
                  zeroFraction: upper == lower ? 1 : upper / (upper - lower),
                  chart: ExcludeSemantics(
                    child: CustomPaint(
                      key: const ValueKey('report-vertical-bars'),
                      painter: _VerticalBars(
                        data,
                        colors,
                        scheme.outline,
                        Directionality.of(context),
                      ),
                    ),
                  ),
                ),
              for (var index = 0; index < data.length; index++)
                Padding(
                  padding: const EdgeInsets.only(top: PlanActSpacing.md),
                  child: Semantics(
                    label:
                        '${data[index].label}: ${data[index].formattedValue}',
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: PlanActSpacing.md,
                            runSpacing: PlanActSpacing.xs,
                            children: [
                              if (showColumns)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ColoredBox(
                                      color: colors[index % colors.length],
                                      child: const SizedBox(
                                        width: PlanActSpacing.md,
                                        height: PlanActSpacing.md,
                                      ),
                                    ),
                                    const SizedBox(width: PlanActSpacing.sm),
                                    Flexible(child: Text(data[index].label)),
                                  ],
                                )
                              else
                                Text(data[index].label),
                              Text(
                                data[index].formattedValue,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: PlanActSpacing.xs),
                          if (!showColumns)
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final extent =
                                    constraints.maxWidth / (signed ? 2 : 1);
                                final width = maximum == 0
                                    ? 0.0
                                    : extent *
                                          (data[index].value.abs() / maximum);
                                return SizedBox(
                                  height: PlanActSpacing.md,
                                  child: ClipRRect(
                                    borderRadius: PlanActRadius.chip,
                                    child: Stack(
                                      children: [
                                        Positioned.fill(
                                          child: ColoredBox(
                                            color:
                                                scheme.surfaceContainerHighest,
                                          ),
                                        ),
                                        PositionedDirectional(
                                          start: signed
                                              ? (data[index].value < 0
                                                    ? extent
                                                    : extent - width)
                                              : 0,
                                          width: width,
                                          top: 0,
                                          bottom: 0,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color:
                                                  colors[index % colors.length],
                                              borderRadius: PlanActRadius.chip,
                                            ),
                                          ),
                                        ),
                                        if (signed)
                                          PositionedDirectional(
                                            start: extent,
                                            width: 1,
                                            top: 0,
                                            bottom: 0,
                                            child: ColoredBox(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (maximum == 0)
                Text(planActL10n(context).financialReportChartBuildChildren6),
            ],
          ),
        );
      },
    );
  }
}

class _VerticalBars extends CustomPainter {
  const _VerticalBars(this.data, this.colors, this.axis, this.direction);
  final List<ReportBarDatum> data;
  final List<Color> colors;
  final Color axis;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final upper = data.fold<int>(0, (m, d) => d.value > m ? d.value : m);
    final lower = data.fold<int>(0, (m, d) => d.value < m ? d.value : m);
    final extent = upper - lower;
    final baseline = extent == 0 ? size.height : size.height * upper / extent;
    canvas.drawLine(
      Offset(0, baseline),
      Offset(size.width, baseline),
      Paint()..color = axis,
    );
    if (extent == 0) return;
    final slot = size.width / data.length;
    for (var i = 0; i < data.length; i++) {
      final height = size.height * data[i].value.abs() / extent;
      final x = direction == TextDirection.rtl
          ? size.width - slot * (i + 1)
          : slot * i;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            x + slot * .2,
            data[i].value < 0 ? baseline : baseline - height,
            slot * .6,
            height,
          ),
          const Radius.circular(4),
        ),
        Paint()..color = colors[i % colors.length],
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VerticalBars oldDelegate) =>
      data != oldDelegate.data ||
      colors != oldDelegate.colors ||
      axis != oldDelegate.axis ||
      direction != oldDelegate.direction;
}
