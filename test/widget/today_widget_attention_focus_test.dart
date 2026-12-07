import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/today/application/attention_engine.dart';
import 'package:planact/features/today/presentation/today_page.dart';

void main() {
  testWidgets(
    'attention hint returns a scrolled Today page to its real section',
    (tester) async {
      final center = TodayActionCenter(
        attention: List.generate(
          20,
          (i) => TodayActionItem(
            id: 'review-$i',
            type: TodayActionItemType.financialReview,
            title: 'بررسی $i',
            subtitle: 'نیازمند توجه',
            urgency: 100,
          ),
        ),
        today: const [],
        upcoming: const [],
      );
      Widget host(int request) => MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: PlanActTheme.light(),
        home: Scaffold(
          body: TodayPage(
            attentionFocusRequest: request,
            commitments: const [],
            scheduledDates: const {},
            actionCenter: center,
            onReview: (_) {},
            onAdd: () {},
            onCommitmentTap: (_) {},
            onCommitmentArchive: (_) {},
          ),
        ),
      );
      await tester.pumpWidget(host(0));
      await tester.pumpAndSettle();
      final list = tester.widget<ListView>(find.byType(ListView).first);
      list.controller!.jumpTo(500);
      await tester.pumpAndSettle();
      expect(list.controller!.offset, greaterThan(0));
      await tester.pumpWidget(host(1));
      await tester.pumpAndSettle();
      expect(list.controller!.offset, lessThan(300));
      final retainedOffset = list.controller!.offset;
      await tester.pumpWidget(host(1));
      await tester.pumpAndSettle();
      expect(list.controller!.offset, retainedOffset);
      expect(tester.takeException(), isNull);
    },
  );
}
