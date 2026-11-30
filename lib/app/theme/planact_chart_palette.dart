import 'package:flutter/material.dart';
import 'package:planact/app/theme/commitment_identity_palette.dart';
import 'package:planact/features/commitments/domain/commitment_color.dart';

/// Series identity only, never payment, outcome, or business status.
/// Theme roles lead; additional hues reuse the existing light/dark identity roles.
abstract final class PlanActChartPalette {
  static List<Color> of(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return [
      scheme.primary,
      CommitmentIdentityPalette.background(
        CommitmentColor.blue,
        theme.brightness,
      ),
      CommitmentIdentityPalette.background(
        CommitmentColor.amber,
        theme.brightness,
      ),
      CommitmentIdentityPalette.background(
        CommitmentColor.violet,
        theme.brightness,
      ),
      scheme.tertiary,
      CommitmentIdentityPalette.background(
        CommitmentColor.rose,
        theme.brightness,
      ),
      CommitmentIdentityPalette.background(
        CommitmentColor.olive,
        theme.brightness,
      ),
      scheme.secondary,
    ];
  }
}
