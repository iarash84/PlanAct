import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/home_shell.dart';
import 'package:planact/app/theme/planact_status_colors.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/presentation/inbox_page.dart';

import '../fixtures/sms_provider.dart';

const inboxKey = ValueKey('shell-inbox');
const badgeKey = ValueKey('shell-inbox-badge');

Future<void> mountShell(
  WidgetTester tester,
  AppDatabase db,
  TestSmsProvider source, {
  bool dark = false,
  double scale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('fa'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: HomeShell(
        repository: DriftCommitmentRepository(db),
        smsSource: source,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'root Inbox count and RTL placement, narrow large text ($dark)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 740));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final source = TestSmsProvider();
        addTearDown(source.events.close);
        final inbox = InboxUseCases(DriftInboxRepository(db));
        final pending = await inbox.stageSms(
          rawText: 'برداشت مبلغ 1000',
          sourceKey: 'top-bar:pending',
          currency: 'IRR',
        );
        final edited = await inbox.stageSms(
          rawText: 'برداشت مبلغ 2000',
          sourceKey: 'top-bar:edited',
          currency: 'IRR',
        );
        await inbox.edit(edited, edited.draft);
        final rejected = await inbox.stageSms(
          rawText: 'برداشت مبلغ 3000',
          sourceKey: 'top-bar:rejected',
          currency: 'IRR',
        );
        await inbox.reject(rejected);
        await mountShell(tester, db, source, dark: dark, scale: 2);
        final semantics = tester.ensureSemantics();
        await tester.pump();
        final action = find.byKey(inboxKey);
        expect(
          tester.getCenter(action).dx,
          lessThan(
            tester.getCenter(find.byKey(const ValueKey('shell-search'))).dx,
          ),
        );
        expect(tester.getSize(action).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
        expect(
          find.byTooltip('صندوق ورودی، ۲ پیامک در انتظار بررسی'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp('صندوق ورودی، ۲ پیامک در انتظار بررسی')),
          findsOneWidget,
        );
        semantics.dispose();
        final badge = tester.widget<Badge>(find.byKey(badgeKey));
        expect(badge.isLabelVisible, true);
        final colors = dark
            ? PlanActStatusColors.dark
            : PlanActStatusColors.light;
        expect(badge.backgroundColor, colors.attentionContainer);
        expect(badge.textColor, colors.attention);
        expect(
          find.descendant(of: action, matching: find.text('۲')),
          findsOneWidget,
        );

        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(find.byType(InboxPage), findsOneWidget);
        expect(
          (await inbox.repository.listSuggestions())
              .firstWhere((s) => s.id == pending.id)
              .status,
          SuggestionStatus.pending,
        );
        Navigator.of(tester.element(find.byType(InboxPage))).pop();
        await tester.pumpAndSettle();
        expect(
          find.byTooltip('صندوق ورودی، ۲ پیامک در انتظار بررسی'),
          findsOneWidget,
        );

        // The real Inbox command callback refreshes the retained shell, not a
        // separate badge query or an optimistic decrement.
        await tester.tap(action);
        await tester.pumpAndSettle();
        await inbox.reject(pending);
        await tester.widget<InboxPage>(find.byType(InboxPage)).onDataChanged!();
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(InboxPage))).pop();
        await tester.pumpAndSettle();
        expect(
          find.byTooltip('صندوق ورودی، ۱ پیامک در انتظار بررسی'),
          findsOneWidget,
        );
        final durable = (await inbox.repository.listSuggestions()).firstWhere(
          (s) => s.id == pending.id,
        );
        await tester.tap(action);
        await tester.pumpAndSettle();
        await inbox.rollback(durable);
        await tester.widget<InboxPage>(find.byType(InboxPage)).onDataChanged!();
        Navigator.of(tester.element(find.byType(InboxPage))).pop();
        await tester.pumpAndSettle();
        expect(
          find.byTooltip('صندوق ورودی، ۲ پیامک در انتظار بررسی'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        await mountShell(tester, db, source, dark: dark);
        expect(
          find.byTooltip('صندوق ورودی، ۲ پیامک در انتظار بررسی'),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets('empty count is hidden; overflow is capped only visually', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final source = TestSmsProvider();
    addTearDown(source.events.close);
    final inbox = InboxUseCases(DriftInboxRepository(db));
    await mountShell(tester, db, source);
    expect(tester.widget<Badge>(find.byKey(badgeKey)).isLabelVisible, false);
    expect(
      tester.widget<IconButton>(find.byKey(inboxKey)).tooltip,
      isNot(contains('۰')),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    for (var i = 0; i < 101; i++) {
      await inbox.stageSms(
        rawText: 'برداشت مبلغ ${1000 + i}',
        sourceKey: 'overflow:$i',
        currency: 'IRR',
      );
    }
    await mountShell(tester, db, source);
    expect(
      find.byTooltip('صندوق ورودی، ۱۰۱ پیامک در انتظار بررسی'),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(inboxKey), matching: find.text('۹۹+')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
