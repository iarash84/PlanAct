import 'package:planact/core/errors/app_error.dart';

/// Shared strict contract for live settings and portable SQLite metadata.
abstract final class SeasonalIconsPreference {
  static const metadataKey = 'seasonal_icons_enabled_v1';

  static bool parse(String? value) => switch (value) {
    null || 'true' => true,
    'false' => false,
    _ => throw const ValidationError('Invalid seasonal icons preference'),
  };
}
