import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/seasonal_launcher/domain/seasonal_icon_policy.dart';

class AndroidSeasonalIcons {
  const AndroidSeasonalIcons({
    this._channel = const MethodChannel('planact/seasonal-icons'),
  });

  final MethodChannel _channel;

  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> reconcile({
    required bool enabled,
    required LocalDate referenceDate,
  }) async {
    if (!supported) return;
    await _channel.invokeMethod<void>(
      'reconcile',
      SeasonalIconPolicy.nativeArguments(
        enabled: enabled,
        referenceDate: referenceDate,
      ),
    );
  }
}
