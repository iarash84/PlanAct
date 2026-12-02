import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/presentation/financial_relationship_badge.dart';

Widget _app(Widget child, {bool dark = false}) => MaterialApp(
  locale: const Locale('fa'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
  home: MediaQuery(
    data: const MediaQueryData(textScaler: TextScaler.linear(2)),
    child: Scaffold(body: SizedBox(width: 200, child: child)),
  ),
);

void main() {
  for (final dark in [false, true]) {
    testWidgets('neutral labels wrap in narrow RTL large text dark=$dark', (
      tester,
    ) async {
      final labels = <FinancialRelationshipKind, String>{
        FinancialRelationshipKind.descriptive: 'سابقهٔ ارتباط',
        FinancialRelationshipKind.allocation: 'تخصیص به نوبت',
        FinancialRelationshipKind.both: 'تخصیص به نوبت',
        FinancialRelationshipKind.history: 'سابقهٔ ارتباط',
      };
      for (final entry in labels.entries) {
        await tester.pumpWidget(
          _app(
            FinancialRelationshipBadge.transaction(
              summary: TransactionFinancialRelationshipSummary(entry.key),
            ),
            dark: dark,
          ),
        );
        expect(find.text(entry.value), findsOneWidget);
        expect(find.byIcon(Icons.link), findsOneWidget);
        expect(find.byIcon(Icons.check), findsNothing);
        final icon = tester.widget<Icon>(find.byIcon(Icons.link));
        final context = tester.element(find.byType(FinancialRelationshipBadge));
        expect(icon.color, Theme.of(context).colorScheme.onSurfaceVariant);
        expect(Directionality.of(context), TextDirection.rtl);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('commitment unique count labels and history only', (
    tester,
  ) async {
    for (final entry in <int, String>{
      1: 'تراکنش مرتبط',
      12: '۱۲ تراکنش مرتبط',
      0: 'سابقهٔ ارتباط',
    }.entries) {
      await tester.pumpWidget(
        _app(
          FinancialRelationshipBadge.commitment(
            summary: CommitmentFinancialRelationshipSummary(
              activeTransactionCount: entry.key,
              hasHistory: true,
            ),
          ),
        ),
      );
      expect(find.text(entry.value), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('no relationship or missing summary has no badge', (
    tester,
  ) async {
    for (final child in <Widget>[
      const FinancialRelationshipBadge.transaction(summary: null),
      const FinancialRelationshipBadge.transaction(
        summary: TransactionFinancialRelationshipSummary(
          FinancialRelationshipKind.none,
        ),
      ),
      const FinancialRelationshipBadge.commitment(
        summary: CommitmentFinancialRelationshipSummary(
          activeTransactionCount: 0,
          hasHistory: false,
        ),
      ),
    ]) {
      await tester.pumpWidget(_app(child));
      expect(find.byIcon(Icons.link), findsNothing);
      expect(find.byType(Text), findsNothing);
    }
  });

  testWidgets('badge has no action and preserves parent card tap', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        InkWell(
          onTap: () => taps++,
          child: const FinancialRelationshipBadge.transaction(
            summary: TransactionFinancialRelationshipSummary(
              FinancialRelationshipKind.both,
            ),
          ),
        ),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(FinancialRelationshipBadge),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
    await tester.tap(find.text('تخصیص به نوبت'));
    expect(taps, 1);
  });
}
