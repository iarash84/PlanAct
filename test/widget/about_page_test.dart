import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/features/settings/presentation/about_page.dart';
import 'package:planact/features/settings/presentation/licenses_page.dart';
import 'package:planact/features/settings/presentation/app_version_info.dart';

void main() {
  void metadata() => PackageInfo.setMockInitialValues(
    appName: 'Internal native name',
    packageName: 'test.planact',
    version: '2.3.4',
    buildNumber: '57',
    buildSignature: '',
  );

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Widget app({
    bool dark = false,
    double scale = 1,
    Widget home = const AboutPage(),
  }) => MaterialApp(
    locale: const Locale('fa'),
    supportedLocales: const [Locale('fa')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: home,
  );

  testWidgets('uses the injected effective brand asset', (tester) async {
    metadata();
    await tester.pumpWidget(
      app(home: const AboutPage(logoAsset: 'assets/icons/Yalda_icon.webp')),
    );
    await tester.pumpAndSettle();
    final logo = tester.widget<Image>(find.byKey(const ValueKey('about-logo')));
    expect(
      (logo.image as AssetImage).assetName,
      'assets/icons/Yalda_icon.webp',
    );
  });

  testWidgets('metadata loading, failure and retry do not hide content', (
    tester,
  ) async {
    final pending = Completer<PackageInfo>();
    var calls = 0;
    Future<PackageInfo> load() async {
      calls++;
      if (calls == 1) return pending.future;
      return PackageInfo(
        appName: 'Native',
        packageName: 'test',
        version: '9.8.7',
        buildNumber: '42',
      );
    }

    await tester.pumpWidget(app(home: AboutPage(loadPackageInfo: load)));
    await tester.pump();
    await reveal(tester, find.text('در حال خواندن اطلاعات نسخه…'));
    pending.completeError(StateError('unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('خواندن اطلاعات نسخه انجام نشد.'), findsOneWidget);
    await tester.tap(find.text('تلاش دوباره'));
    await tester.pumpAndSettle();
    expect(find.text('نسخه: ۹.۸.۷\nشمارهٔ ساخت: ۴۲'), findsOneWidget);
    expect(calls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings opens About and back preserves Settings', (
    tester,
  ) async {
    metadata();
    await tester.pumpWidget(const PlanActApp());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'بیشتر'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('تنظیمات'));
    await tester.tap(find.text('تنظیمات'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('درباره پلن‌اکت'));
    await tester.tap(find.text('درباره پلن‌اکت'));
    await tester.pumpAndSettle();
    expect(find.byType(AboutPage), findsOneWidget);
    expect(find.text('پلن‌اکت'), findsOneWidget);
    expect(find.text('Internal native name'), findsNothing);
    expect(
      Directionality.of(tester.element(find.text('پلن‌اکت'))),
      TextDirection.rtl,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('تنظیمات'), findsOneWidget);
    expect(find.byType(AboutPage), findsNothing);
  });

  for (final dark in [false, true]) {
    testWidgets(
      '320dp 2x text scrolls to metadata and full license, dark=$dark',
      (tester) async {
        metadata();
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(app(dark: dark, scale: 2));
        await tester.pumpAndSettle();
        await reveal(tester, find.text('نسخه: ۲.۳.۴\nشمارهٔ ساخت: ۵۷'));
        await reveal(tester, find.text('مشاهدهٔ مجوزها'));
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          await tester.tap(find.text('مشاهدهٔ مجوزها'));
          await tester.pumpAndSettle();
        });
        expect(find.byType(LicensesPage), findsOneWidget);
        expect(find.text('مجوزهای نرم‌افزاری'), findsOneWidget);
        expect(find.byType(AppVersionInfo), findsNothing);
        await reveal(tester, find.text('PlanAct'));
        await tester.tap(find.text('PlanAct'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Copyright (c) 2026 Iarash'), findsWidgets);
        expect(
          find.textContaining('PolyForm Noncommercial License 1.0.0'),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        await reveal(tester, find.text('Vazirmatn'));
        await tester.tap(find.text('Vazirmatn'));
        await tester.pumpAndSettle();
        expect(find.textContaining('SIL OPEN FONT LICENSE'), findsWidgets);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byType(AboutPage), findsOneWidget);
        expect(find.text('مشاهدهٔ مجوزها'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'license loading, failure, retry and all notices survive grouping',
    (tester) async {
      final pending = StreamController<LicenseEntry>();
      var calls = 0;
      Stream<LicenseEntry> load() {
        calls++;
        if (calls == 1) return pending.stream;
        return Stream.fromIterable([
          LicenseEntryWithLineBreaks(['Example'], 'First copyright notice'),
          LicenseEntryWithLineBreaks([
            'Example',
            'Second',
          ], 'Second copyright notice'),
        ]);
      }

      await tester.pumpWidget(app(home: LicensesPage(loadLicenses: load)));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      pending.add(LicenseEntryWithLineBreaks(['Incomplete'], 'Partial notice'));
      pending.addError(StateError('unavailable'));
      await pending.close();
      await tester.pumpAndSettle();
      expect(find.text('Incomplete'), findsNothing);
      expect(
        find.text('خواندن مجوزها انجام نشد. دوباره تلاش کنید.'),
        findsOneWidget,
      );
      await tester.tap(find.text('تلاش دوباره'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text('Example'), findsOneWidget);
      await tester.tap(find.text('Example'));
      await tester.pumpAndSettle();
      expect(find.text('First copyright notice'), findsOneWidget);
      expect(find.text('Second copyright notice'), findsOneWidget);
      expect(find.byType(SelectionArea), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('Example'))),
        TextDirection.rtl,
      );
      expect(
        tester.widget<Text>(find.text('First copyright notice')).textDirection,
        TextDirection.ltr,
      );
    },
  );

  testWidgets('empty license registry has an explicit state', (tester) async {
    await tester.pumpWidget(
      app(home: LicensesPage(loadLicenses: () => const Stream.empty())),
    );
    await tester.pumpAndSettle();
    expect(find.text('مجوزی برای نمایش وجود ندارد.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('bundled app license exactly preserves repository terms', () {
    expect(
      File('assets/licenses/planact.txt').readAsBytesSync(),
      File('LICENSE').readAsBytesSync(),
    );
  });
}
