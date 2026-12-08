import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/inbox/domain/sms_balance_acceptance.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/features/inbox/presentation/sms_balance_proposal.dart';

import '../repository/sms_transfer_review_proposals_test.dart'
    show stagePartialPair;

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'balance receipt proposal wraps in RTL large text dark=$dark without writes',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final pair = await stagePartialPair(db);
        final item = pair.outgoing;
        final value = SmsBalanceAcceptance.propose(item, SmsMoneyUnit.toman)!;
        await tester.binding.setSurfaceSize(const Size(320, 700));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: SmsBalanceProposal(
                      item: item,
                      value: value,
                      busy: false,
                      onChanged: (_) => fail('cancel must not change proposal'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(SmsBalanceProposal));
        final l10n = planActL10n(context);
        expect(find.text(l10n.smsBalanceReceiptProposal), findsOneWidget);
        expect(find.text(l10n.smsBalanceAcceptance), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(value.actualTime, isNull);
        final entries = await db.select(db.accountEntries).get();
        expect(entries, isEmpty);
      },
    );
  }
}
