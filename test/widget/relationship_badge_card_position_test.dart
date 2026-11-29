import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/calendar/presentation/calendar_commitment_card.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/commitments/presentation/commitment_card_layout.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/transaction_card.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/presentation/financial_relationship_badge.dart';

void main() {
  for (final dark in [false, true]) {
    for (final direction in TextDirection.values) {
      for (final kind in ['transaction', 'commitment', 'calendar']) {
        testWidgets('$kind top-end at 320dp / 2x $direction dark=$dark', (
          tester,
        ) async {
          tester.view.physicalSize = const Size(320, 1400);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          var taps = 0;
          final owner = Commitment.create(title: 'عنوان تعهد');
          Widget card(bool related) => switch (kind) {
            'transaction' => TransactionCard(
              entry: AccountEntry(
                id: StableId.generate(),
                accountId: StableId.generate(),
                type: AccountEntryType.expense,
                amount: const Money(minorUnits: 1200, currency: 'IRR'),
                occurredAt: DateTime(2026, 11, 28),
              ),
              label: 'عنوان تراکنش',
              amount: '۱٬۲۰۰ ریال',
              relationshipSummary: TransactionFinancialRelationshipSummary(
                related
                    ? FinancialRelationshipKind.descriptive
                    : FinancialRelationshipKind.none,
              ),
              onTap: () => taps++,
              children: const [Text('فراداده')],
            ),
            'calendar' => CalendarCommitmentCard(
              commitment: owner,
              occurrences: const [],
              reminderRules: const [],
              summary: CommitmentFinancialRelationshipSummary(
                activeTransactionCount: related ? 12 : 0,
                hasHistory: false,
              ),
              onTap: () => taps++,
            ),
            _ => CommitmentCardLayout(
              leading: const Icon(Icons.event),
              title: owner.title,
              metadata: const Text('فراداده'),
              actions: const [],
              relationshipBadge: FinancialRelationshipBadge.commitment(
                summary: CommitmentFinancialRelationshipSummary(
                  activeTransactionCount: related ? 12 : 0,
                  hasHistory: false,
                ),
              ),
              onOpen: () => taps++,
            ),
          };
          Future<void> pump(bool related) => tester.pumpWidget(
            MaterialApp(
              locale: const Locale('fa'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
              home: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                child: Directionality(
                  textDirection: direction,
                  child: Scaffold(body: ListView(children: [card(related)])),
                ),
              ),
            ),
          );
          await pump(true);
          await tester.pumpAndSettle();
          final badge = find.byType(FinancialRelationshipBadge);
          expect(badge, findsOneWidget);
          expect(find.byIcon(Icons.link), findsOneWidget);
          final label = find.text(
            kind == 'transaction' ? 'سابقهٔ ارتباط' : '۱۲ تراکنش مرتبط',
          );
          final title = find.text(
            kind == 'transaction' ? 'عنوان تراکنش' : owner.title,
          );
          final content = tester.getRect(find.byType(Card));
          final textRect = tester.getRect(label);
          final iconRect = tester.getRect(find.byIcon(Icons.link));
          final left = textRect.left < iconRect.left
              ? textRect.left
              : iconRect.left;
          final right = textRect.right > iconRect.right
              ? textRect.right
              : iconRect.right;
          final inset = kind == 'transaction'
              ? PlanActSpacing.md
              : PlanActSpacing.lg;
          expect(textRect.bottom, lessThanOrEqualTo(tester.getRect(title).top));
          expect(iconRect.top - content.top, closeTo(inset, 0.01));
          if (direction == TextDirection.rtl) {
            expect(left - content.left, closeTo(inset, 0.01));
          } else {
            expect(content.right - right, closeTo(inset, 0.01));
          }
          expect(left, greaterThanOrEqualTo(content.left));
          expect(right, lessThanOrEqualTo(content.right));
          expect(
            find.descendant(of: badge, matching: find.byType(InkWell)),
            findsNothing,
          );
          await tester.tap(title);
          expect(taps, 1);
          expect(tester.takeException(), isNull);
          await pump(false);
          expect(find.byIcon(Icons.link), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
