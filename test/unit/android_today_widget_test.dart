import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/today/application/today_widget.dart';
import 'package:planact/features/today/data/android_today_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  final snapshot = TodayWidgetSnapshot(
    date: DateTime(2026, 12, 7),
    generatedAt: DateTime(2026, 12, 7, 12),
    attentionCount: 2,
    private: true,
    rows: const [],
  );

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(AndroidTodayWidget.channel, (
      call,
    ) async {
      calls.add(call);
      return call.method == 'takeNavigation' ? {'action': 'attention'} : null;
    });
  });

  tearDown(() {
    AndroidTodayWidget().listen(null);
    AndroidTodayWidget.supportedOverride = null;
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(AndroidTodayWidget.channel, null);
  });

  Future<void> send(String method) async {
    await messenger.handlePlatformMessage(
      AndroidTodayWidget.channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall(method)),
      (_) {},
    );
  }

  test('non-Android host ignores simulated Android UI platform', () async {
    if (Platform.isAndroid) return;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(defaultTargetPlatform, TargetPlatform.android);
    final adapter = AndroidTodayWidget();
    var callbacks = 0;
    adapter.listen(() async => callbacks++, onRefresh: () async => callbacks++);
    await adapter.publish(snapshot);
    await adapter.invalidate();
    expect(await adapter.takeNavigation(), isNull);
    final publisher = TodayWidgetPublisher(adapter);
    await publisher.setPrivate(true);
    await publisher.retire();
    await send('navigationAvailable');
    await send('refreshRequested');
    expect(calls, isEmpty);
    expect(callbacks, 0);
  });

  test(
    'Android bridge publishes, invalidates and handles navigation',
    () async {
      AndroidTodayWidget.supportedOverride = true;
      final adapter = AndroidTodayWidget();
      await adapter.publish(snapshot);
      await adapter.invalidate();
      expect(
        (await adapter.takeNavigation())!.action,
        TodayWidgetAction.attention,
      );
      expect(calls.map((call) => call.method), [
        'publish',
        'invalidate',
        'takeNavigation',
      ]);
      expect(calls.first.arguments, snapshot.toMap());
      var navigations = 0;
      var refreshes = 0;
      adapter.listen(
        () async => navigations++,
        onRefresh: () async => refreshes++,
      );
      await send('navigationAvailable');
      await send('refreshRequested');
      expect(navigations, 1);
      expect(refreshes, 1);
      adapter.listen(null);
      await send('refreshRequested');
      expect(refreshes, 1);
    },
  );

  test('Android failures propagate through privacy and retirement', () async {
    AndroidTodayWidget.supportedOverride = true;
    messenger.setMockMethodCallHandler(AndroidTodayWidget.channel, (_) async {
      throw PlatformException(code: 'native_failure');
    });
    final adapter = AndroidTodayWidget();
    final publisher = TodayWidgetPublisher(adapter);
    final failure = isA<PlatformException>().having(
      (error) => error.code,
      'code',
      'native_failure',
    );
    await expectLater(adapter.publish(snapshot), throwsA(failure));
    await expectLater(adapter.takeNavigation(), throwsA(failure));
    await expectLater(publisher.setPrivate(true), throwsA(failure));
    await expectLater(publisher.retire(), throwsA(failure));
    expect(publisher.private, isTrue);
    expect(publisher.epoch, 1);
    // A failed native operation must not poison the serial queue's retry.
    messenger.setMockMethodCallHandler(
      AndroidTodayWidget.channel,
      (_) async => null,
    );
    await publisher.retire();
    expect(publisher.epoch, 2);
  });
}
