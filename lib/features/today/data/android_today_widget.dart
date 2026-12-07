import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:planact/features/today/application/today_widget.dart';

class AndroidTodayWidget implements TodayWidgetPlatform {
  static const channel = MethodChannel('planact/today_widget');

  @visibleForTesting
  static bool? supportedOverride;

  // UI platform overrides do not provide an Android native widget host.
  bool get _supported => supportedOverride ?? (!kIsWeb && Platform.isAndroid);

  @override
  Future<void> publish(TodayWidgetSnapshot snapshot) async {
    if (_supported) {
      await channel.invokeMethod<void>('publish', snapshot.toMap());
    }
  }

  @override
  Future<void> invalidate() async {
    if (_supported) await channel.invokeMethod<void>('invalidate');
  }

  @override
  Future<TodayWidgetNavigation?> takeNavigation() async => _supported
      ? TodayWidgetNavigation.parse(
          await channel.invokeMethod('takeNavigation'),
        )
      : null;

  @override
  void listen(
    Future<void> Function()? callback, {
    Future<void> Function()? onRefresh,
  }) {
    if (!_supported) return;
    channel.setMethodCallHandler(
      callback == null
          ? null
          : (call) async {
              if (call.method == 'navigationAvailable') await callback();
              if (call.method == 'refreshRequested') await onRefresh?.call();
            },
    );
  }
}

/// Shared by the root generation, settings privacy and exclusive backup host.
/// No personal data survives here beyond the current publication operation.
abstract final class TodayWidgetRuntime {
  static final publisher = TodayWidgetPublisher(AndroidTodayWidget());
}
