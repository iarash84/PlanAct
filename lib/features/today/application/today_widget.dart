import 'dart:async';

import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/today/application/attention_engine.dart';

/// A disposable device cache, never a repository or a portable backup record.
class TodayWidgetSnapshot {
  TodayWidgetSnapshot({
    required this.date,
    required this.generatedAt,
    required this.attentionCount,
    required this.private,
    required this.rows,
    this.appearance,
  });

  factory TodayWidgetSnapshot.project({
    required TodayActionCenter center,
    required DateTime date,
    required DateTime generatedAt,
    required bool private,
    Map<String, Object>? appearance,
  }) => TodayWidgetSnapshot(
    appearance: appearance,
    date: date,
    generatedAt: generatedAt,
    attentionCount: center.attention.length,
    private: private,
    rows: private
        ? const []
        : center.today
              .where(
                (row) =>
                    row.type == TodayActionItemType.occurrence &&
                    row.commitment != null,
              )
              .take(3)
              .map(
                (row) => <String, String>{
                  'commitmentId': row.commitment!.id.value,
                  'title': row.title,
                  'subtitle': row.subtitle,
                },
              )
              .toList(growable: false),
  );

  final DateTime date;
  final DateTime generatedAt;
  final int attentionCount;
  final bool private;
  final List<Map<String, String>> rows;
  final Map<String, Object>? appearance;

  Map<String, Object> toMap() {
    final jalali = JalaliDate.fromDateTime(date);
    return {
      'dateKey':
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}',
      'dateLabel': PersianDateFormatter.date(jalali),
      'dateParts': <String, String>{
        'day': PersianNumbers.format(jalali.day),
        'month': PersianDateFormatter.monthNames[jalali.month - 1],
        'weekday': PersianDateFormatter.weekdayNames[jalali.weekDay - 1],
        'year': PersianNumbers.format(jalali.year),
      },
      'generatedAt': generatedAt.millisecondsSinceEpoch,
      'attentionCount': attentionCount,
      'private': private,
      'rows': private ? const <Map<String, String>>[] : rows,
      'appearance': ?appearance,
    };
  }
}

enum TodayWidgetAction { today, attention, details, quickAdd }

class TodayWidgetNavigation {
  const TodayWidgetNavigation(this.action, [this.commitmentId]);
  final TodayWidgetAction action;
  final String? commitmentId;

  static TodayWidgetNavigation? parse(Object? value) {
    if (value is! Map) return null;
    final action = switch (value['action']) {
      'today' => TodayWidgetAction.today,
      'attention' => TodayWidgetAction.attention,
      'details' => TodayWidgetAction.details,
      'quickAdd' => TodayWidgetAction.quickAdd,
      _ => null,
    };
    if (action == null) return null;
    final id = value['commitmentId'];
    if (action == TodayWidgetAction.details &&
        (id is! String || id.trim().isEmpty || id.length > 200)) {
      return const TodayWidgetNavigation(TodayWidgetAction.today);
    }
    return TodayWidgetNavigation(action, id is String ? id : null);
  }
}

abstract interface class TodayWidgetPlatform {
  Future<void> publish(TodayWidgetSnapshot snapshot);
  Future<void> invalidate();
  Future<TodayWidgetNavigation?> takeNavigation();
  void listen(
    Future<void> Function()? callback, {
    Future<void> Function()? onRefresh,
  });
}

/// Orders channel writes. Retiring is synchronous even when a native write is
/// still pending: the queued invalidation follows it, never the reverse.
class TodayWidgetPublisher {
  TodayWidgetPublisher(this.platform);
  final TodayWidgetPlatform platform;
  Future<void>? _tail;
  int _generation = 0;
  int _epoch = 0;
  int get epoch => _epoch;
  bool _private = true;
  int get generation => _generation;
  bool get private => _private;

  Future<void> _enqueue(Future<void> Function() action) {
    final previous = _tail;
    final result = previous == null
        ? Future<void>.sync(action)
        : previous.then((_) => action());
    // Keep only in-flight work; do not retain a completed Future's clock zone.
    // A failed write must not poison later privacy invalidation/retries.
    late final Future<void> settled;
    settled = result.then<void>((_) {}, onError: (Object _) {}).whenComplete(
      () {
        if (identical(_tail, settled)) _tail = null;
      },
    );
    _tail = settled;
    return result;
  }

  Future<void> retire() {
    _epoch++;
    _generation++;
    _private = true;
    return _enqueue(platform.invalidate);
  }

  Future<void> setPrivate(bool value) {
    _generation++;
    _private = value;
    return value ? _enqueue(platform.invalidate) : (_tail ?? Future.value());
  }

  Future<void> publish({
    required int generation,
    required TodayActionCenter center,
    required DateTime date,
    required DateTime generatedAt,
    Map<String, Object>? appearance,
  }) => _enqueue(() async {
    if (generation != _generation) return;
    await platform.publish(
      TodayWidgetSnapshot.project(
        center: center,
        date: date,
        generatedAt: generatedAt,
        private: _private,
        appearance: appearance,
      ),
    );
  });
}

/// Does not consume native hints while locked/unresolved, and rechecks after
/// every asynchronous boundary. Failed resolution keeps the hint for retry.
class TodayWidgetNavigator<T> {
  TodayWidgetNavigator({
    required this.platform,
    required this.ready,
    required this.resolve,
    required this.open,
  });
  final TodayWidgetPlatform platform;
  final bool Function() ready;
  final Future<T?> Function(String) resolve;
  final Future<void> Function(TodayWidgetAction, T?) open;
  bool _running = false;
  TodayWidgetNavigation? _pending;

  Future<void> drain() async {
    if (_running || !ready()) return;
    _running = true;
    try {
      do {
        _pending ??= await platform.takeNavigation();
        if (_pending == null || !ready()) return;
        final hint = _pending!;
        final target = hint.action == TodayWidgetAction.details
            ? await resolve(hint.commitmentId!)
            : null;
        if (!ready()) return;
        _pending = null;
        await open(
          hint.action == TodayWidgetAction.details && target == null
              ? TodayWidgetAction.today
              : hint.action,
          target,
        );
      } while (ready());
    } finally {
      _running = false;
    }
  }
}
