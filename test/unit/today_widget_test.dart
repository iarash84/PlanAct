import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/today/application/attention_engine.dart';
import 'package:planact/features/today/application/today_widget.dart';

class FakeWidgetPlatform implements TodayWidgetPlatform {
  final events = <Object>[];
  final hints = <TodayWidgetNavigation>[];
  Completer<void>? publishWait;
  bool failInvalidate = false;
  int takes = 0;
  @override
  Future<void> publish(TodayWidgetSnapshot snapshot) async {
    events.add(snapshot);
    await publishWait?.future;
  }

  @override
  Future<void> invalidate() async {
    events.add('invalidate');
    if (failInvalidate) throw StateError('unavailable');
  }

  @override
  Future<TodayWidgetNavigation?> takeNavigation() async {
    takes++;
    return hints.isEmpty ? null : hints.removeAt(0);
  }

  @override
  void listen(
    Future<void> Function()? callback, {
    Future<void> Function()? onRefresh,
  }) {}
}

TodayActionItem occurrence(String title) => TodayActionItem(
  id: title,
  type: TodayActionItemType.occurrence,
  title: title,
  subtitle: 'scheduled',
  urgency: 60,
  commitment: Commitment.create(title: title),
);
TodayActionCenter center() => TodayActionCenter(
  attention: List.generate(117, (i) => occurrence('attention-$i')),
  today: [
    const TodayActionItem(
      id: 'money',
      type: TodayActionItemType.financialReview,
      title: 'secret amount',
      subtitle: 'bank account',
      urgency: 100,
    ),
    for (var i = 0; i < 5; i++) occurrence('row-$i'),
  ],
  upcoming: [occurrence('tomorrow')],
);

void main() {
  final day = DateTime(2026, 12, 6, 23, 55);
  Future<void> publish(TodayWidgetPublisher publisher, [int? generation]) =>
      publisher.publish(
        generation: generation ?? publisher.generation,
        center: center(),
        date: day,
        generatedAt: day,
      );

  test('projection preserves order, stable IDs, exact count and only three occurrences', () {
    final source = center();
    final map = TodayWidgetSnapshot.project(
      center: source,
      date: day,
      generatedAt: day,
      private: false,
    ).toMap();
    expect(map['dateKey'], '2026-12-06');
    expect(map['dateParts'], {
      'day': '۱۵',
      'month': 'آذر',
      'weekday': 'یکشنبه',
      'year': '۱۴۰۵',
    });
    expect(map['dateLabel'], contains('آذر'));
    expect(map['generatedAt'], day.millisecondsSinceEpoch);
    expect(map['attentionCount'], 117);
    final rows = map['rows'] as List;
    expect(rows.length, 3);
    expect(rows.map((row) => row['title']), ['row-0', 'row-1', 'row-2']);
    expect(rows.first['commitmentId'], source.today[1].commitment!.id.value);
    expect(rows.first.keys.toSet(), {'commitmentId', 'title', 'subtitle'});
    expect(map.toString(), isNot(contains('secret amount')));
    expect(map.toString(), isNot(contains('tomorrow')));
  });

  test(
    'private projection contains no titles or IDs, but retains exact count',
    () {
      final snapshot = TodayWidgetSnapshot.project(
        center: center(),
        date: day,
        generatedAt: day,
        private: true,
      );
      expect(snapshot.rows, isEmpty);
      expect(snapshot.toMap()['rows'], isEmpty);
      expect(snapshot.attentionCount, 117);
    },
  );

  test(
    'unresolved defaults private; durable disable allows publication',
    () async {
      final platform = FakeWidgetPlatform();
      final publisher = TodayWidgetPublisher(platform);
      await publish(publisher);
      expect((platform.events.last as TodayWidgetSnapshot).rows, isEmpty);
      await publisher.setPrivate(false);
      await publish(publisher);
      expect((platform.events.last as TodayWidgetSnapshot).rows.length, 3);
      await publisher.setPrivate(true);
      expect(platform.events.last, 'invalidate');
      await publish(publisher);
      expect((platform.events.last as TodayWidgetSnapshot).private, isTrue);
    },
  );

  test('privacy clears after in-flight public publication and rejects queued old results', () async {
    final platform = FakeWidgetPlatform()..publishWait = Completer<void>();
    final publisher = TodayWidgetPublisher(platform);
    await publisher.setPrivate(false);
    final oldGeneration = publisher.generation;
    final first = publish(publisher);
    await Future<void>.delayed(Duration.zero);
    final oldQueued = publish(publisher, oldGeneration);
    final privacy = publisher.setPrivate(true);
    platform.publishWait!.complete();
    await Future.wait([first, oldQueued, privacy]);
    expect(platform.events.length, 2);
    expect(platform.events.last, 'invalidate');
  });

  test(
    'backup retirement rejects old completion even after new privacy setup',
    () async {
      final platform = FakeWidgetPlatform();
      final publisher = TodayWidgetPublisher(platform);
      await publisher.setPrivate(false);
      final old = publisher.generation;
      final epoch = publisher.epoch;
      await publisher.retire();
      expect(publisher.epoch, epoch + 1);
      await publisher.setPrivate(false);
      await publish(publisher, old);
      expect(platform.events, ['invalidate']);
      await publish(publisher);
      expect(platform.events.last, isA<TodayWidgetSnapshot>());
    },
  );

  test(
    'backup retirement waits for active write and rejects queued old work',
    () async {
      final platform = FakeWidgetPlatform()..publishWait = Completer<void>();
      final publisher = TodayWidgetPublisher(platform);
      await publisher.setPrivate(false);
      final oldGeneration = publisher.generation;
      final active = publish(publisher);
      await Future<void>.delayed(Duration.zero);
      final queued = publish(publisher, oldGeneration);
      var boundaryEntered = false;
      final boundary = publisher.retire().then((_) => boundaryEntered = true);
      expect(publisher.private, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(boundaryEntered, isFalse);
      expect(platform.events, hasLength(1));
      platform.publishWait!.complete();
      await Future.wait([active, queued, boundary]);
      expect(boundaryEntered, isTrue);
      expect(platform.events, hasLength(2));
      expect(platform.events.last, 'invalidate');
      await publisher.setPrivate(false);
      await publish(publisher, oldGeneration);
      expect(platform.events, hasLength(2));
    },
  );

  test(
    'invalidation failures propagate without poisoning later retries',
    () async {
      final platform = FakeWidgetPlatform()..failInvalidate = true;
      final publisher = TodayWidgetPublisher(platform);
      await expectLater(publisher.setPrivate(true), throwsStateError);
      expect(publisher.private, isTrue);
      platform.failInvalidate = false;
      await publisher.retire();
      expect(platform.events, ['invalidate', 'invalidate']);
    },
  );

  test('navigation rejects malformed actions and degrades absent detail IDs to Today', () {
    expect(
      TodayWidgetNavigation.parse({'action': 'attention'})!.action,
      TodayWidgetAction.attention,
    );
    expect(TodayWidgetNavigation.parse(null), isNull);
    expect(TodayWidgetNavigation.parse({'action': 'confirm'}), isNull);
    expect(
      TodayWidgetNavigation.parse({'action': 'details'})!.action,
      TodayWidgetAction.today,
    );
    expect(
      TodayWidgetNavigation.parse({'action': 'quickAdd'})!.action,
      TodayWidgetAction.quickAdd,
    );
  });

  test('cold hint is not consumed before readiness; resolves durable ID once unlocked', () async {
    final platform = FakeWidgetPlatform()
      ..hints.add(const TodayWidgetNavigation(TodayWidgetAction.details, 'id'));
    var ready = false;
    final opened = <String>[];
    final navigator = TodayWidgetNavigator<String>(
      platform: platform,
      ready: () => ready,
      resolve: (id) async => 'durable-$id',
      open: (action, target) async => opened.add('$action:$target'),
    );
    await navigator.drain();
    expect(platform.takes, 0);
    ready = true;
    await navigator.drain();
    expect(opened, ['${TodayWidgetAction.details}:durable-id']);
    await navigator.drain();
    expect(opened.length, 1);
  });

  test(
    'lock during durable resolution retains hint and re-resolves on unlock',
    () async {
      final platform = FakeWidgetPlatform()
        ..hints.add(
          const TodayWidgetNavigation(TodayWidgetAction.details, 'id'),
        );
      var ready = true;
      var reads = 0;
      final gate = Completer<String?>();
      final opened = <TodayWidgetAction>[];
      final navigator = TodayWidgetNavigator<String>(
        platform: platform,
        ready: () => ready,
        resolve: (_) {
          reads++;
          return reads == 1 ? gate.future : Future.value(null);
        },
        open: (action, _) async => opened.add(action),
      );
      final first = navigator.drain();
      await Future<void>.delayed(Duration.zero);
      ready = false;
      gate.complete('old');
      await first;
      expect(opened, isEmpty);
      ready = true;
      await navigator.drain();
      expect(reads, 2);
      expect(opened, [TodayWidgetAction.today]);
    },
  );

  test(
    'failed resolution retries and warm taps queued during route are drained',
    () async {
      final platform = FakeWidgetPlatform()
        ..hints.add(
          const TodayWidgetNavigation(TodayWidgetAction.details, 'id'),
        );
      var failed = false;
      final opened = <TodayWidgetAction>[];
      final navigator = TodayWidgetNavigator<String>(
        platform: platform,
        ready: () => true,
        resolve: (_) async {
          if (!failed) {
            failed = true;
            throw StateError('read failed');
          }
          return 'fresh';
        },
        open: (action, _) async {
          opened.add(action);
          if (opened.length == 1) {
            platform.hints.add(
              const TodayWidgetNavigation(TodayWidgetAction.quickAdd),
            );
          }
        },
      );
      await expectLater(navigator.drain(), throwsStateError);
      await navigator.drain();
      expect(opened, [TodayWidgetAction.details, TodayWidgetAction.quickAdd]);
    },
  );
}
