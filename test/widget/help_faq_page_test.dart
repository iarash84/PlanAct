import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/features/help/presentation/help_faq_page.dart';

void main() {
  Widget app() => MaterialApp(
    locale: const Locale('fa'),
    supportedLocales: const [Locale('fa')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: PlanActTheme.light(),
    home: const PlanActApp(),
  );

  testWidgets('More page includes help FAQ and opens a readable RTL route', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'بیشتر'));
    await tester.pumpAndSettle();

    final helpTitle = find.text('راهنما و سوالات متداول');
    expect(helpTitle, findsOneWidget);
    await tester.tap(helpTitle.first);
    await tester.pumpAndSettle();

    expect(find.byType(HelpFaqPage), findsOneWidget);
    expect(find.byType(ExpansionTile), findsWidgets);
    final tiles = tester.widgetList<ExpansionTile>(find.byType(ExpansionTile));
    for (final tile in tiles) {
      expect(tile.initiallyExpanded, isFalse);
    }
    final firstQuestion = find.text('پلن‌اکت برای چه کاری است؟');
    expect(firstQuestion, findsOneWidget);
    expect(Directionality.of(tester.element(firstQuestion)), TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drawer opens help and Back retains the current tab', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'تقویم'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shell-menu')));
    await tester.pumpAndSettle();
    final help = find.byKey(const ValueKey('navigation-help'));
    await tester.ensureVisible(help);
    await tester.pumpAndSettle();
    await tester.tap(help);
    await tester.pumpAndSettle();
    expect(find.byType(HelpFaqPage), findsOneWidget);
    expect(find.byType(Drawer), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(HelpFaqPage), findsNothing);
    expect(find.widgetWithText(AppBar, 'تقویم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('account help explains consent and recovery dark=$dark', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: const HelpFaqPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final catalog = jsonDecode(
        File('lib/l10n/app_fa.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      final questions = catalog.entries.where(
        (entry) =>
            entry.key.startsWith('help') && entry.key.endsWith('Question'),
      );
      expect(questions.length, greaterThan(40));
      for (final entry in questions) {
        final question = entry.value as String;
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        final tile = find.byKey(ValueKey(question));
        await tester.scrollUntilVisible(tile, 250, maxScrolls: 100);
        await tester.pumpAndSettle();
        await tester.tap(find.text(question));
        await tester.pumpAndSettle();
        final answer = tester.widget<Text>(
          find.descendant(of: tile, matching: find.byType(Text)).last,
        );
        expect(answer.data, isNotEmpty);
        expect(
          answer.data,
          catalog[entry.key.replaceFirst('Question', 'Answer')],
        );
        final requiredCopy = <String, List<String>>{
          'چگونه یک تعهد جدید بسازم؟': ['منوی کناری', 'پس از ساخت'],
          'تفاوت زمان‌بندی با اعتبار جلسات چیست؟': [
            'اعتبار ایجاد نمی‌کند',
            'ندارد',
          ],
          'چگونه یک رخداد را تکمیل، لغو یا جابه‌جا کنم؟': [
            'هماهنگ',
            'نباید فعال بماند',
            'تأیید دوم ندارد',
          ],
          'تفاوت ویرایش شرح با اصلاح یا لغو تراکنش چیست؟': [
            'همان تراکنش',
            'جایگزین',
            'خودکار',
          ],
          'چرا نسخه‌های قبلی تراکنش اصلاح‌شده را در مالی نمی‌بینم؟': [
            'پیش‌فرض خاموش',
            'نسخهٔ قدیمی را برنمی‌گرداند',
          ],
          'چرا تکمیل یک رخداد به‌تنهایی به معنی پرداخت‌شدن آن نیست؟': [
            'لغوشدن آن فرق دارد',
            'تأیید',
          ],
          'مبالغ چگونه ذخیره و نمایش داده می‌شوند؟': [
            'پیش‌فرض ریال',
            'گرد نمی‌شود',
          ],
          'پیامک بانکی چگونه وارد صندوق ورودی می‌شود؟': [
            'به‌تنهایی رضایت خواندن نیست',
            'ابتدا خاموش',
            'بررسی دستی',
          ],
          'اعلان تشخیص پیامک با دریافت خودکار چه فرقی دارد؟': [
            'جدا',
            'تضمین نمی‌شود',
          ],
          'چرا تراکنش‌ها در تقویم دیده نمی‌شوند؟': [
            'پیش‌فرض خاموش',
            'ماه و هفته',
          ],
          'چرا فایل پشتیبان و کلید بازیابی باید جداگانه نگهداری شوند؟': [
            'نمی‌تواند آن را بازیابی کند',
            'هر خروجی جدید',
          ],
          'چگونه دورهٔ فعلی تعهد را تمام و دورهٔ بعد را شروع کنم؟': [
            'تاریخ واقعی پایان',
            'منتقل نمی‌شوند',
            'فقط خواندنی',
          ],
          'یادداشت نتیجه با توضیحات تکمیلی چه فرقی دارد؟': [
            'تاریخچهٔ نسخه‌هایش',
            'منتقل یا حذف نمی‌کند',
          ],
          'دو پیامک انتقال بین حساب‌های خودم را چگونه ثبت کنم؟': [
            'خودتان',
            'زمان دریافت همان پیامک',
            'ویرایش‌ها محلی‌اند',
            'کارمزد',
          ],
          'چرا پیامک مقابل انتقال پیشنهاد نمی‌شود؟': [
            '۱۰ دقیقه',
            'زمان دریافت جای زمان منبع نیست',
            'انتخاب دستی',
          ],
          'گزارش برچسب‌ها و نقشهٔ سالانه چه چیزی را نشان می‌دهند؟': [
            'میله‌های مستقل',
            'ردیف‌ها جمع‌پذیر نیستند',
            'تعداد رکوردهای مالی',
          ],
          'در تحلیل زمانی، «بازهٔ ماه» و میانگین روزانه یعنی چه؟': [
            '۲۲ تا پایان ماه',
            'تا دیروز',
            'روز ناموجود نمونه ندارد',
          ],
          'آیا پشتیبان ابری یا همگام‌سازی بین دستگاه‌ها در دسترس است؟': [
            'با رضایت صریح',
            'حساب شخصی Google',
            'کلید بازیابی را جداگانه و امن نگه دارید',
            'همگام‌سازی چنددستگاهی ارائه نمی‌شوند',
          ],
          'بررسی گزارش موجودی چه چیزی را تغییر می‌دهد؟': [
            'پیشنهاد قابل تغییر',
            'فقط تأیید نهایی',
            'منوی حساب',
            '۲۰ مورد',
          ],
        };
        for (final phrase in requiredCopy[question] ?? <String>[]) {
          expect(answer.data, contains(phrase), reason: question);
        }
        expect(answer.data, isNot(contains('提醒')));
        expect(Directionality.of(tester.element(tile)), TextDirection.rtl);
        if (question.startsWith('بررسی گزارش')) {
          expect(answer.data, contains('تراکنش یا موجودی دفتر تغییر نمی‌کند'));
        }
        if (question.startsWith('لغو')) {
          expect(answer.data, contains('خالص اثر لغو هر حساب'));
          expect(answer.data, contains('گزارش یا پیامک خودکار ذخیره نمی‌شود'));
        }
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(tile, 250, maxScrolls: 100);
        await tester.pumpAndSettle();
        await tester.tap(find.text(question));
        await tester.pumpAndSettle();
      }
    });
  }
}
