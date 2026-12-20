import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/seasonal_launcher/data/android_seasonal_icons.dart';
import 'package:planact/features/seasonal_launcher/domain/seasonal_icon_policy.dart';

enum SeasonalIconsFailure { load, save, apply }

/// The effective preference is durable; native application is a separate outcome.
class SeasonalIconsController extends ChangeNotifier
    with WidgetsBindingObserver {
  SeasonalIconsController({
    required this._read,
    required this._write,
    this._adapter = const AndroidSeasonalIcons(),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Future<bool> Function() _read;
  final Future<void> Function(bool) _write;
  final AndroidSeasonalIcons _adapter;
  final DateTime Function() _now;
  bool? enabled;
  bool busy = false;
  SeasonalIconsFailure? failure;
  bool? _pendingValue;
  bool _disposed = false;
  bool _started = false;
  Timer? _dayTimer;

  bool get supported => _adapter.supported;

  String get effectiveKey {
    final effectiveEnabled = enabled;
    if (effectiveEnabled == null) return SeasonalIconPolicy.defaultKey;
    final today = LocalDate.fromDateTime(_now());
    return SeasonalIconPolicy.select(
      enabled: effectiveEnabled,
      today: today,
      windows: SeasonalIconPolicy.projectWindows(today),
    );
  }

  String get effectiveAsset => SeasonalIconPolicy.flutterAsset(effectiveKey);

  void start() {
    if (_started || !supported || _disposed) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    unawaited(load());
    _scheduleDayRefresh();
  }

  void _scheduleDayRefresh() {
    _dayTimer?.cancel();
    if (_disposed || !_started) return;
    final now = _now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _dayTimer = Timer(midnight.difference(now), () {
      unawaited(refresh());
      _scheduleDayRefresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(refresh());
      _scheduleDayRefresh();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    if (!supported || busy || _disposed) return;
    busy = true;
    failure = null;
    _notify();
    try {
      final value = await _read();
      if (_disposed) return;
      enabled = value;
      await _apply();
    } catch (_) {
      if (!_disposed) failure = SeasonalIconsFailure.load;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> setEnabled(bool value) async {
    if (!supported || busy || enabled == null || _disposed) return;
    if (value == enabled) return;
    busy = true;
    failure = null;
    _pendingValue = value;
    _notify();
    try {
      await _write(value);
      if (_disposed) return;
      enabled = value;
      _pendingValue = null;
      _notify();
      await _apply();
    } catch (_) {
      if (!_disposed) failure = SeasonalIconsFailure.save;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> _apply() async {
    try {
      await _adapter.reconcile(
        enabled: enabled!,
        referenceDate: LocalDate.fromDateTime(_now()),
      );
      if (!_disposed) failure = null;
    } catch (_) {
      if (!_disposed) failure = SeasonalIconsFailure.apply;
    }
  }

  Future<void> refresh() async {
    if (!supported || busy || _disposed) return;
    if (enabled == null) return load();
    // Do not discard an unsuccessful save draft during a lifecycle refresh.
    if (failure == SeasonalIconsFailure.save) return;
    busy = true;
    _notify();
    await _apply();
    busy = false;
    _notify();
  }

  Future<void> retry() async {
    switch (failure) {
      case SeasonalIconsFailure.load:
        await load();
      case SeasonalIconsFailure.save:
        final value = _pendingValue;
        if (value != null) await setEnabled(value);
      case SeasonalIconsFailure.apply:
        await refresh();
      case null:
        break;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _dayTimer?.cancel();
    if (_started) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
