import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/app_settings.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/seasonal_launcher/data/android_seasonal_icons.dart';
import 'package:planact/features/seasonal_launcher/domain/seasonal_icon_policy.dart';
import 'package:planact/features/seasonal_launcher/presentation/seasonal_icons_controller.dart';
import 'package:planact/features/seasonal_launcher/presentation/seasonal_icons_settings.dart';
import 'package:planact/features/settings/presentation/settings_page.dart';
import 'package:planact/features/today/data/android_today_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('planact/seasonal-icons');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  var nativeFails = false;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    calls = [];
    nativeFails = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (nativeFails) throw PlatformException(code: 'seasonal_icons_failed');
      return null;
    });
    messenger.setMockMethodCallHandler(
      AndroidTodayWidget.channel,
      (_) async => null,
    );
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(AndroidTodayWidget.channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'adapter sends exact domain wire and propagates native failure',
    () async {
      const adapter = AndroidSeasonalIcons();
      final date = LocalDate(2026, 12, 8);
      await adapter.reconcile(enabled: false, referenceDate: date);
      expect(calls.single.method, 'reconcile');
      expect(
        calls.single.arguments,
        SeasonalIconPolicy.nativeArguments(enabled: false, referenceDate: date),
      );
      nativeFails = true;
      await expectLater(
        adapter.reconcile(enabled: true, referenceDate: date),
        throwsA(isA<PlatformException>()),
      );
    },
  );

  test(
    'effective Flutter branding follows durable state and civil window',
    () async {
      var now = DateTime(2026, 12, 21, 12);
      var stored = true;
      var failWrite = false;
      final controller = SeasonalIconsController(
        read: () async => stored,
        write: (value) async {
          if (failWrite) throw StateError('write');
          stored = value;
        },
        now: () => now,
      );
      addTearDown(controller.dispose);

      expect(controller.effectiveKey, SeasonalIconPolicy.defaultKey);
      expect(controller.effectiveAsset, 'assets/icons/app_icon.webp');
      await controller.load();
      expect(controller.effectiveKey, 'yalda');
      expect(controller.effectiveAsset, 'assets/icons/Yalda_icon.webp');

      failWrite = true;
      await controller.setEnabled(false);
      expect(controller.failure, SeasonalIconsFailure.save);
      expect(controller.enabled, isTrue);
      expect(controller.effectiveKey, 'yalda');

      failWrite = false;
      nativeFails = true;
      await controller.retry();
      expect(controller.failure, SeasonalIconsFailure.apply);
      expect(controller.enabled, isFalse);
      expect(controller.effectiveKey, SeasonalIconPolicy.defaultKey);

      nativeFails = false;
      now = DateTime(2026, 12, 26);
      await controller.setEnabled(true);
      expect(controller.effectiveKey, SeasonalIconPolicy.defaultKey);
    },
  );

  testWidgets(
    'Settings route keeps unresolved reads and failed saves retryable; native retry never resaves',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final settings = AppSettings(db);
      var failRead = true;
      var failWrite = false;
      var writes = 0;
      Completer<void>? pending;
      final controller = SeasonalIconsController(
        read: () async {
          if (failRead) throw StateError('read');
          return settings.readSeasonalIconsEnabled();
        },
        write: (value) async {
          writes++;
          await pending?.future;
          if (failWrite) throw StateError('write');
          await settings.writeSeasonalIconsEnabled(value);
        },
      );
      addTearDown(controller.dispose);
      await controller.load();
      await tester.pumpWidget(PlanActApp());
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(HomeShell));
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(),
            body: SettingsPage(
              themeMode: ThemeMode.system,
              onThemeModeChanged: (_) {},
              seasonalIcons: controller,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('seasonal-icons-toggle')), findsNothing);
      expect(controller.enabled, isNull);
      expect(calls, isEmpty);
      failRead = false;
      final retry = find.byKey(const ValueKey('seasonal-icons-retry'));
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      final toggle = find.byKey(const ValueKey('seasonal-icons-toggle'));
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(writes, 0);
      calls.clear();
      failWrite = true;
      pending = Completer<void>();
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pump();
      expect(controller.busy, isTrue);
      expect(controller.enabled, isTrue);
      expect(tester.widget<SwitchListTile>(toggle).onChanged, isNull);
      expect(calls, isEmpty);
      pending.complete();
      await tester.pumpAndSettle();
      expect(controller.failure, SeasonalIconsFailure.save);
      expect(await settings.readSeasonalIconsEnabled(), isTrue);
      expect(calls, isEmpty);
      failWrite = false;
      pending = null;
      nativeFails = true;
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(await settings.readSeasonalIconsEnabled(), isFalse);
      expect(controller.enabled, isFalse);
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      expect(controller.failure, SeasonalIconsFailure.apply);
      expect(
        find.text(
          'تنظیم ذخیره شده است، اما اعمال آیکون انجام نشد. برای اعمال دوباره تلاش کنید.',
        ),
        findsOneWidget,
      );
      expect(calls.single.arguments['enabled'], isFalse);
      expect(writes, 2);
      nativeFails = false;
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(controller.failure, isNull);
      expect(writes, 2);
      expect(calls, hasLength(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets(
    'root startup, resume and replacement generation use durable preference',
    (tester) async {
      final first = AppDatabase.forTesting(NativeDatabase.memory());
      final restored = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(first.close);
      addTearDown(restored.close);
      await AppSettings(first).writeSeasonalIconsEnabled(false);
      await tester.pumpWidget(
        PlanActApp(
          key: const ValueKey(1),
          repository: DriftCommitmentRepository(first),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls.last.arguments['enabled'], isFalse);
      await tester.tap(find.widgetWithText(NavigationDestination, 'بیشتر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تنظیمات'));
      await tester.pumpAndSettle();
      final toggle = find.byKey(const ValueKey('seasonal-icons-toggle'));
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(await AppSettings(first).readSeasonalIconsEnabled(), isTrue);
      expect(calls.last.arguments['enabled'], isTrue);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(await AppSettings(first).readSeasonalIconsEnabled(), isFalse);
      expect(calls.last.arguments['enabled'], isFalse);
      calls.clear();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(calls.last.arguments['enabled'], isFalse);
      await tester.pumpWidget(
        PlanActApp(
          key: const ValueKey(2),
          repository: DriftCommitmentRepository(restored),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls.last.arguments['enabled'], isTrue);
      expect(await AppSettings(restored).readSeasonalIconsEnabled(), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets(
    'unsupported platforms neither read, write, bridge nor expose control',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final controller = SeasonalIconsController(
        read: () => throw StateError('must not read'),
        write: (_) => throw StateError('must not write'),
      );
      controller.start();
      await controller.load();
      await controller.setEnabled(false);
      await controller.refresh();
      await const AndroidSeasonalIcons().reconcile(
        enabled: true,
        referenceDate: LocalDate(2026, 12, 8),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: SeasonalIconsSettings(controller: controller)),
        ),
      );
      expect(find.byType(SwitchListTile), findsNothing);
      expect(calls, isEmpty);
      controller.dispose();
      debugDefaultTargetPlatformOverride = null;
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('seasonal setting wraps at large RTL text in $brightness', (
      tester,
    ) async {
      final controller = SeasonalIconsController(
        read: () async => true,
        write: (_) async {},
      );
      await controller.load();
      nativeFails = true;
      await controller.setEnabled(false);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.light
              ? PlanActTheme.light()
              : PlanActTheme.dark(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: SeasonalIconsSettings(controller: controller),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester
            .getSize(find.byKey(const ValueKey('seasonal-icons-toggle')))
            .height,
        greaterThanOrEqualTo(48),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets(
    'disposed load cannot publish or call native; resume renews date windows',
    (tester) async {
      final read = Completer<bool>();
      final retired = SeasonalIconsController(
        read: () => read.future,
        write: (_) async {},
      );
      final loading = retired.load();
      retired.dispose();
      read.complete(false);
      await loading;
      expect(calls, isEmpty);
      var now = DateTime(2026, 12, 31, 23, 59);
      final controller = SeasonalIconsController(
        read: () async => true,
        write: (_) async {},
        now: () => now,
      );
      controller.start();
      await tester.pump();
      expect(
        calls.last.arguments,
        SeasonalIconPolicy.nativeArguments(
          enabled: true,
          referenceDate: LocalDate(2026, 12, 31),
        ),
      );
      now = DateTime(2027, 1, 1);
      await tester.pump(const Duration(minutes: 1));
      expect(
        calls.last.arguments,
        SeasonalIconPolicy.nativeArguments(
          enabled: true,
          referenceDate: LocalDate(2027, 1, 1),
        ),
      );
      controller.dispose();
      debugDefaultTargetPlatformOverride = null;
    },
  );
}
