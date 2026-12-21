import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:planact/features/today/data/android_today_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/app_settings.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/settings/presentation/background_settings_card.dart';
import 'package:planact/features/settings/presentation/settings_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const seasonalChannel = MethodChannel('planact/seasonal-icons');
  setUp(() {
    messenger.setMockMethodCallHandler(seasonalChannel, (call) async {
      expect(call.method, 'reconcile');
      return null;
    });
    messenger.setMockMethodCallHandler(AndroidTodayWidget.channel, (
      call,
    ) async {
      switch (call.method) {
        case 'invalidate':
        case 'publish':
        case 'takeNavigation':
          return null;
        default:
          throw StateError('Unexpected Today widget call: ${call.method}');
      }
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(seasonalChannel, null);
    messenger.setMockMethodCallHandler(AndroidTodayWidget.channel, null);
  });

  testWidgets(
    'fresh default and settings selection apply with durable saving',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await tester.pumpWidget(
        PlanActApp(repository: DriftCommitmentRepository(database)),
      );
      await tester.pumpAndSettle();
      expect(
        await AppSettings(database).readBackground(),
        AppBackground.persianWaves,
      );
      expect(await database.readMetadata('app_background_v1'), isNull);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/backgrounds/persian-waves.webp',
        ),
        findsWidgets,
      );

      await tester.tap(find.widgetWithText(NavigationDestination, 'بیشتر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تنظیمات'));
      await tester.pumpAndSettle();
      final settingsList = find.descendant(
        of: find.byType(SettingsPage),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('تاریک'),
        150,
        scrollable: settingsList,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('تاریک').hitTestable());
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('background-navigation')),
        150,
        scrollable: settingsList,
      );
      await tester.pumpAndSettle();
      expect(find.text('موج ایرانی'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('background-navigation')));
      await tester.pumpAndSettle();
      expect(find.text('تصویر پس‌زمینه'), findsWidgets);
      await tester.tap(find.text('مه کوهستان').hitTestable());
      await tester.pumpAndSettle();
      expect(
        await AppSettings(database).readBackground(),
        AppBackground.mistyMountains,
      );
      expect(
        find.byKey(const ValueKey('background-selected-misty_mountains')),
        findsOneWidget,
      );
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);
      expect(app.darkTheme!.scaffoldBackgroundColor, Colors.transparent);
      expect(app.darkTheme!.cardTheme.color!.a, closeTo(0.62, 0.01));
      expect(
        app.darkTheme!.appBarTheme.backgroundColor!.a,
        closeTo(0.72, 0.01),
      );
      expect(
        app.darkTheme!.navigationBarTheme.backgroundColor!.a,
        closeTo(0.72, 0.01),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('مه کوهستان'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('روشن'),
        -150,
        scrollable: settingsList,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('روشن').hitTestable());
      await tester.pumpAndSettle();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
        ThemeMode.light,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'failed selection retains value; retry saves; pending blocks duplicate taps',
    (tester) async {
      var calls = 0;
      final pending = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: BackgroundSettingsCard(
                value: AppBackground.none,
                onChanged: (_) async {
                  calls++;
                  if (calls == 1) throw StateError('write failed');
                  await pending.future;
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('موج ایرانی'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('background-selected-none')),
        findsOneWidget,
      );
      expect(
        find.text('ذخیرهٔ پس‌زمینه انجام نشد؛ دوباره انتخاب کنید.'),
        findsOneWidget,
      );
      await tester.tap(find.text('موج ایرانی'));
      await tester.pump();
      await tester.tap(find.text('موج شب'));
      await tester.pump();
      expect(calls, 2);
      expect(
        find.byKey(const ValueKey('background-selected-none')),
        findsOneWidget,
      );
      pending.complete();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('background-selected-persian_waves')),
        findsOneWidget,
      );
      expect(
        find.text('ذخیرهٔ پس‌زمینه انجام نشد؛ دوباره انتخاب کنید.'),
        findsNothing,
      );
    },
  );

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('gallery fits RTL 320px $brightness scale $scale', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 900);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        AppBackground? saved;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: BackgroundSettingsCard(
                      value: AppBackground.persianWaves,
                      onChanged: (value) async {
                        saved = value;
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final rects = AppBackground.values
            .map(
              (background) => tester.getRect(
                find.byKey(
                  ValueKey('background-option-${background.storageValue}'),
                ),
              ),
            )
            .toList();
        expect(rects, hasLength(8));
        expect(rects.map((rect) => rect.top).toSet().length, greaterThan(1));
        expect(
          rects.every(
            (rect) =>
                rect.width >= 48 &&
                rect.height >= 48 &&
                rect.left >= 0 &&
                rect.right <= 320,
          ),
          isTrue,
        );
        if (scale == 1) expect(rects[0].left, greaterThan(rects[1].left));
        for (final background in AppBackground.values) {
          final option = find.byKey(
            ValueKey('background-option-${background.storageValue}'),
          );
          await tester.ensureVisible(option);
          await tester.pumpAndSettle();
          await tester.tap(option);
          await tester.pumpAndSettle();
          expect(
            find.byKey(
              ValueKey('background-selected-${background.storageValue}'),
            ),
            findsOneWidget,
          );
        }
        expect(saved, AppBackground.quietDawn);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
