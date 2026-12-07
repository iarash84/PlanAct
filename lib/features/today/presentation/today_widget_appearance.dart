import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_colors.dart';
import 'package:planact/app/theme/planact_status_colors.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/theme_preset.dart';

/// Presentation-only roles, transported with the existing disposable snapshot.
abstract final class TodayWidgetAppearance {
  static Map<String, Object> project(ThemePreset preset, ThemeMode mode) => {
    'mode': mode.name,
    'cornerRadius': PlanActRadius.card.topLeft.x,
    'light': _roles(preset, Brightness.light),
    'dark': _roles(preset, Brightness.dark),
  };

  static Map<String, int> _roles(ThemePreset preset, Brightness brightness) {
    final scheme = PlanActColors.scheme(brightness, preset: preset);
    final status = brightness == Brightness.dark
        ? PlanActStatusColors.dark
        : PlanActStatusColors.light;
    return {
      'surface': scheme.surface.toARGB32(),
      'card': scheme.surfaceContainer.toARGB32(),
      'text': scheme.onSurface.toARGB32(),
      'muted': scheme.onSurfaceVariant.toARGB32(),
      'outline': scheme.outlineVariant.toARGB32(),
      'primary': scheme.primary.toARGB32(),
      'onPrimary': scheme.onPrimary.toARGB32(),
      'primaryContainer': scheme.primaryContainer.toARGB32(),
      'onPrimaryContainer': scheme.onPrimaryContainer.toARGB32(),
      'attention': status.attention.toARGB32(),
      'attentionContainer': status.attentionContainer.toARGB32(),
    };
  }
}
