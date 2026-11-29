import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/commitments/data/drift_commitment_plan_repository.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/finance_page.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_reader.dart';
import 'package:planact/features/reconciliation/data/drift_reconciliation_repository.dart';
import 'package:planact/features/reconciliation/presentation/related_financial_relationships.dart';
import 'package:planact/features/reconciliation/presentation/related_financial_relationships_page.dart';
import 'package:planact/features/reconciliation/presentation/transaction_relationship_page.dart';
import 'package:planact/l10n/generated/app_localizations.dart';
import 'package:planact/features/today/presentation/today_page.dart';

import '../fixtures/counted_commitment.dart';

void main() {
  late AppDatabase database;
  late DriftFinanceRepository finance;
  late AccountEntry transaction;
  final first = countedPlan();
  final second = countedPlan();
  late StableId allocationId;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    finance = DriftFinanceRepository(database);
    final account = FinancialAccount(
      id: StableId.generate(),
      name: 'حساب آزمون',
      currency: 'IRR',
      type: FinancialAccountType.bank,
    );
    await finance.saveAccount(account);
    transaction = AccountEntry(
      id: StableId.generate(),
      accountId: account.id,
      type: AccountEntryType.expense,
      amount: const Money(minorUnits: 1000, currency: 'IRR'),
      occurredAt: DateTime(2026, 11, 28),
      note: 'یادداشت پرداخت مشترک',
    );
    await finance.saveEntry(transaction);
    for (final plan in [first, second]) {
      await DriftCommitmentRepository(database).save(plan.commitment);
      await DriftCommitmentPlanRepository(database).save(plan);
    }
    final reconciliation = DriftReconciliationRepository(database);
    await reconciliation.associateCommitment(
      expected: await reconciliation.loadAssociation(transaction.id),
      transactionId: transaction.id,
      commitmentId: first.commitment.id,
    );
    final match = StableId.generate();
    await database.customStatement(
      'INSERT INTO transaction_matches(id,transaction_id,minor_units,currency,created_at,status) VALUES(?,?,?,?,?,?)',
      [match.value, transaction.id.value, 1000, 'IRR', 1, 0],
    );
    allocationId = StableId.generate();
    for (final (id, occurrence, amount) in [
      (allocationId, first.occurrences.first, 200),
      (StableId.generate(), second.occurrences.first, 300),
    ]) {
      await database.customStatement(
        'INSERT INTO match_allocations(id,match_id,occurrence_id,minor_units,currency,type) VALUES(?,?,?,?,?,?)',
        [id.value, match.value, occurrence.id.value, amount, 'IRR', 0],
      );
    }
  });
  tearDown(() => database.close());

  Future<int> changes() async =>
      (await database.customSelect('SELECT total_changes() AS n').getSingle())
          .read<int>('n');

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(
      PlanActApp(
        repository: DriftCommitmentRepository(database),
        planRepository: DriftCommitmentPlanRepository(database),
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(NavigationDestination, 'مالی'));
    // Invoke the production Finance navigation seam; subsequent steps use UI.
    tester
        .widget<FinancePage>(find.byType(FinancePage).last)
        .onDetermineRelationship!(transaction.id);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'root card menus browse related lists and focused records without writes',
    (tester) async {
      await tester.pumpWidget(
        PlanActApp(
          repository: DriftCommitmentRepository(database),
          planRepository: DriftCommitmentPlanRepository(database),
        ),
      );
      await tester.pumpAndSettle();
      final before = await changes();
      final homeContext = tester.element(find.byType(NavigationBar));
      await tap(tester, find.widgetWithText(NavigationDestination, 'مالی'));
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('entry-menu:${transaction.id.value}')),
        300,
        scrollable: find
            .descendant(
              of: find.byType(FinancePage).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tap(
        tester,
        find.byKey(ValueKey('entry-menu:${transaction.id.value}')),
      );
      expect(find.text('تعیین ارتباط'), findsOneWidget);
      await tap(tester, find.text('تعهدهای مرتبط'));
      expect(find.byType(RelatedFinancialRelationshipsPage), findsOneWidget);
      expect(find.byType(TransactionRelationshipPage), findsNothing);
      await tap(
        tester,
        find.byKey(ValueKey('related-association-${transaction.id}')),
      );
      expect(find.byType(CommitmentDetailsPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(
        tester,
        find.byKey(ValueKey('related-transaction-${transaction.id}')),
      );
      expect(
        tester.widget<FinancePage>(find.byType(FinancePage)).focusedRecordId,
        transaction.id.value,
      );
      expect(await changes(), before);
      await tap(
        tester,
        find.byKey(ValueKey('entry-menu:${transaction.id.value}')),
      );
      await tap(tester, find.text('تعیین ارتباط'));
      await tester.ensureVisible(
        find.byKey(const ValueKey('association-unlink')),
      );
      await tester.tap(find.byKey(const ValueKey('association-unlink')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();
      final afterCommand = await changes();
      expect(afterCommand, greaterThan(before));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(RelatedFinancialRelationshipsPage), findsOneWidget);
      expect(
        find.byKey(ValueKey('related-association-${transaction.id}')),
        findsNothing,
      );
      expect(
        find.byKey(
          ValueKey(
            'related-historical-association-${transaction.id}-${first.commitment.id}',
          ),
        ),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(homeContext.mounted, isTrue);
      expect(await changes(), afterCommand);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'commitment menu retains history-only destinations and omits unrelated owners',
    (tester) async {
      final historical = countedPlan();
      final unrelated = countedPlan();
      for (final plan in [historical, unrelated]) {
        await DriftCommitmentRepository(database).save(plan.commitment);
        await DriftCommitmentPlanRepository(database).save(plan);
      }
      final reconciliation = DriftReconciliationRepository(database);
      await reconciliation.associateCommitment(
        expected: await reconciliation.loadAssociation(transaction.id),
        transactionId: transaction.id,
        commitmentId: historical.commitment.id,
      );
      await reconciliation.associateCommitment(
        expected: await reconciliation.loadAssociation(transaction.id),
        transactionId: transaction.id,
        commitmentId: null,
      );
      await tester.pumpWidget(
        PlanActApp(
          repository: DriftCommitmentRepository(database),
          planRepository: DriftCommitmentPlanRepository(database),
        ),
      );
      await tester.pumpAndSettle();
      final before = await changes();
      // Exercise the root card callback, then use the actual rendered menu.
      tester
          .widget<TodayPage>(find.byType(TodayPage))
          .onCommitmentTap(historical.commitment);
      await tester.pumpAndSettle();
      await tap(
        tester,
        find.byKey(const ValueKey('commitment-related-transactions')),
      );
      expect(find.byType(RelatedFinancialRelationshipsPage), findsOneWidget);
      expect(
        find.byKey(
          ValueKey(
            'related-historical-association-${transaction.id}-${historical.commitment.id}',
          ),
        ),
        findsOneWidget,
      );
      await tap(
        tester,
        find.byKey(ValueKey('related-transaction-${transaction.id}')),
      );
      expect(
        tester.widget<FinancePage>(find.byType(FinancePage)).focusedRecordId,
        transaction.id.value,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(RelatedFinancialRelationshipsPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      tester
          .widget<TodayPage>(find.byType(TodayPage))
          .onCommitmentTap(unrelated.commitment);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('commitment-related-transactions')),
        findsNothing,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      tester
          .widget<TodayPage>(find.byType(TodayPage))
          .onCommitmentTap(first.commitment);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('commitment-related-transactions')),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(await changes(), before);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'root routes both directions retain origin, deduplicate and refresh after unlink',
    (tester) async {
      await start(tester);
      final before = await changes();
      expect(find.byType(TransactionRelationshipPage), findsOneWidget);
      expect(
        find.byKey(ValueKey('related-allocation-$allocationId')),
        findsOneWidget,
      );
      await tap(
        tester,
        find.byKey(ValueKey('related-association-${transaction.id}')),
      );
      expect(find.byType(CommitmentDetailsPage), findsOneWidget);
      final related = find.byType(RelatedFinancialRelationships);
      expect(
        find.descendant(
          of: related,
          matching: find.text('یادداشت پرداخت مشترک'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('related-transaction-${transaction.id}')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey('related-allocation-$allocationId')),
        findsOneWidget,
      );
      await tap(
        tester,
        find.byKey(ValueKey('related-transaction-${transaction.id}')),
      );
      expect(find.byType(FinancePage), findsOneWidget);
      expect(
        tester.widget<FinancePage>(find.byType(FinancePage)).focusedRecordId,
        transaction.id.value,
      );
      expect(
        await changes(),
        before,
        reason: 'Browsing and navigation do not write',
      );
      await tap(
        tester,
        find.byKey(ValueKey('entry-menu:${transaction.id.value}')),
      );
      await tap(tester, find.text('تعیین ارتباط'));
      await tester.ensureVisible(
        find.byKey(const ValueKey('association-unlink')),
      );
      await tester.tap(find.byKey(const ValueKey('association-unlink')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        (await DriftReconciliationRepository(database)
                .loadAssociation(transaction.id))
            .commitmentId,
        isNull,
      );
      expect(find.byType(TransactionRelationshipPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      // Focused Finance reuses its existing body-only route; system Back exits it.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(CommitmentDetailsPage), findsOneWidget);
      final detailsScroll = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CommitmentDetailsPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      detailsScroll.position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('related-association-${transaction.id}')),
        findsNothing,
      );
      expect(
        find.byKey(ValueKey('related-allocation-$allocationId')),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(TransactionRelationshipPage), findsOneWidget);
      expect(
        find.byKey(ValueKey('related-association-${transaction.id}')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'reversed relationship remains browsable, read only, narrow scaled $brightness',
      (tester) async {
        await finance.saveEntry(
          AccountEntry(
            id: StableId.generate(),
            accountId: transaction.accountId,
            type: AccountEntryType.reversal,
            amount: const Money(minorUnits: -1000, currency: 'IRR'),
            occurredAt: DateTime.now(),
            referenceId: transaction.id.value,
          ),
        );
        await database.customStatement(
          'UPDATE commitments SET status = 2 WHERE id = ?',
          [first.commitment.id.value],
        );
        tester.view.physicalSize = const Size(360, 900);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        tester.platformDispatcher.textScaleFactorTestValue = 1.8;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await start(tester);
        final before = await changes();
        expect(
          find.text('ارتباط‌های این تراکنش برگشت‌خورده فقط خواندنی هستند.'),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('association-save')), findsNothing);
        expect(find.textContaining('تعهد بایگانی‌شده'), findsWidgets);
        await tap(
          tester,
          find.byKey(ValueKey('related-allocation-$allocationId')),
        );
        expect(find.byType(CommitmentDetailsPage), findsOneWidget);
        await tap(
          tester,
          find.byKey(ValueKey('related-transaction-${transaction.id}')),
        );
        await tap(
          tester,
          find.byKey(ValueKey('entry-menu:${transaction.id.value}')),
        );
        await tap(tester, find.text('ارتباط‌های مالی موجود'));
        expect(find.byType(TransactionRelationshipPage), findsOneWidget);
        expect(find.byKey(const ValueKey('association-unlink')), findsNothing);
        expect(await changes(), before);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('reader loading, failure, explicit retry and empty state', (
    tester,
  ) async {
    final reader = _FailingReader();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: RelatedFinancialRelationshipsPage(
          reader: reader,
          commitmentId: first.commitment.id,
        ),
      ),
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(
      find.text('ارتباط‌های مالی خوانده نشد؛ دوباره تلاش کنید.'),
      findsOneWidget,
    );
    reader.fail = false;
    await tap(tester, find.text('تلاش دوباره'));
    expect(find.text('هنوز ارتباط مالی ثبت نشده است.'), findsOneWidget);
  });
}

class _FailingReader implements FinancialRelationshipReader {
  bool fail = true;
  @override
  Future<List<RelatedFinancialTransaction>> byCommitment(StableId id) async {
    if (fail) throw StateError('read failed');
    return [];
  }

  @override
  Future<RelatedFinancialTransaction?> byTransaction(StableId id) async => null;
}
