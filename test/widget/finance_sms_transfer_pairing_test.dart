import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/data/drift_tag_repository.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/finance_page.dart';
import 'package:planact/features/finance/presentation/transaction_card.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';

class _Fixture {
  final database = AppDatabase.forTesting(NativeDatabase.memory());
  late final finance = DriftFinanceRepository(database);
  late final tags = DriftTagRepository(database);
  late final inbox = DriftInboxRepository(database);
  late SmsTransferRequest request;
  late AccountEntry outgoing;
  late AccountEntry incoming;

  Future<void> seed({int ordinary = 0}) async {
    final accounts = [
      for (final name in ['مبدأ', 'مقصد'])
        FinancialAccount(
          id: StableId.generate(),
          name: name,
          currency: 'IRR',
          type: FinancialAccountType.bank,
        ),
    ];
    for (final account in accounts) {
      await finance.saveAccount(account);
    }
    final useCases = InboxUseCases(inbox);
    final out = await useCases.stageSms(
      rawText: 'برداشت مبلغ ۲۵۰۰ rial; date: 2026-09-20; time: 12:00',
      sourceKey: 'finance-pair:out',
      currency: 'IRR',
      importedAt: DateTime.utc(2026, 9, 20),
    );
    final inc = await useCases.stageSms(
      rawText: 'واریز مبلغ ۲۵۰۰ rial; date: 2026-09-20; time: 12:02',
      sourceKey: 'finance-pair:in',
      currency: 'IRR',
      importedAt: DateTime.utc(2026, 9, 20),
    );
    request = SmsTransferRequest(
      outgoing: out,
      incoming: inc,
      fromAccountId: accounts.first.id,
      toAccountId: accounts.last.id,
    );
    final pair = await inbox.confirmTransferPair(request);
    outgoing = pair.singleWhere((e) => e.type == AccountEntryType.transferOut);
    incoming = pair.singleWhere((e) => e.type == AccountEntryType.transferIn);
    // Nineteen newer rows place the transfer at the raw twentieth-row boundary.
    for (var i = 0; i < ordinary; i++) {
      await finance.saveEntry(
        AccountEntry(
          id: StableId.generate(),
          accountId: accounts.first.id,
          type: AccountEntryType.expense,
          amount: const Money(minorUnits: 100, currency: 'IRR'),
          occurredAt: i < 19 ? DateTime(2026, 10, i + 1) : DateTime(2026, 8, 1),
          note: 'عادی $i',
        ),
      );
    }
  }
}

Finder _card(AccountEntry entry) =>
    find.byKey(ValueKey('finance-transaction:${entry.id.value}'));
Finder get _scroll => find.byType(Scrollable).first;

Future<void> _transactions(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('آخرین تراکنش‌ها'),
    350,
    scrollable: _scroll,
  );
  await tester.pumpAndSettle();
}

Future<void> _open(
  WidgetTester tester,
  _Fixture fixture, {
  StableId? account,
  AccountEntry? focus,
  VoidCallback? changed,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: PlanActTheme.light(),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: FinancePage(
        repository: fixture.finance,
        tagRepository: fixture.tags,
        initialAccountFilter: account,
        focusedRecordId: focus?.id.value,
        onDataChanged: () async => changed?.call(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (focus == null) await _transactions(tester);
}

Future<void> _next(WidgetTester tester) async {
  final next = find.widgetWithText(OutlinedButton, 'صفحهٔ بعد').first;
  await tester.ensureVisible(next);
  await tester.pumpAndSettle();
  await tester.tap(next);
  await tester.pumpAndSettle();
}

void main() {
  for (final ordinary in [19, 20]) {
    testWidgets(
      'groups before count/page boundary with $ordinary ordinary rows',
      (tester) async {
        final fixture = _Fixture();
        addTearDown(fixture.database.close);
        await fixture.seed(ordinary: ordinary);
        await _open(tester, fixture);
        expect(find.byType(TransactionCard), findsNWidgets(20));
        expect(_card(fixture.incoming), findsOneWidget);
        expect(_card(fixture.outgoing), findsNothing);
        expect(
          find.textContaining('از ${ordinary == 19 ? '۲۰' : '۲۱'}'),
          findsWidgets,
        );
        final next = tester.widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, 'صفحهٔ بعد').first,
        );
        if (ordinary == 19) {
          expect(next.onPressed, isNull);
        } else {
          expect(next.onPressed, isNotNull);
          await _next(tester);
          expect(find.byType(TransactionCard), findsOneWidget);
          expect(_card(fixture.incoming), findsNothing);
          expect(_card(fixture.outgoing), findsNothing);
          expect(find.textContaining('عادی 19'), findsOneWidget);
        }
        expect(await fixture.finance.listEntries(), hasLength(ordinary + 2));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final outgoing in [true, false]) {
    testWidgets(
      'tag on ${outgoing ? 'outgoing' : 'incoming'} leg retains transfer',
      (tester) async {
        final fixture = _Fixture();
        addTearDown(fixture.database.close);
        await fixture.seed(ordinary: 20);
        final leg = outgoing ? fixture.outgoing : fixture.incoming;
        final tag = await fixture.tags.getOrCreate('انتقال');
        await fixture.tags.attach(
          recordId: leg.id.value,
          tag: tag,
          type: TaggableType.accountEntry,
        );
        await _open(tester, fixture);
        await _next(tester);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('tag-selection-open')),
          -350,
          scrollable: _scroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tag-selection-open')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(CheckboxListTile, '#انتقال'));
        await tester.pumpAndSettle();
        await _transactions(tester);
        expect(find.byType(TransactionCard), findsOneWidget);
        expect(_card(leg), findsOneWidget);
        expect(find.textContaining('صفحهٔ ۱ از ۱'), findsOneWidget);
        expect(
          await fixture.tags.tagsFor(leg.id.value, TaggableType.accountEntry),
          {tag.id},
        );
        final other = outgoing ? fixture.incoming : fixture.outgoing;
        expect(
          await fixture.tags.tagsFor(other.id.value, TaggableType.accountEntry),
          isEmpty,
        );
        expect(await fixture.finance.listEntries(), hasLength(22));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'account filter retains ${outgoing ? 'outgoing' : 'incoming'} leg',
      (tester) async {
        final fixture = _Fixture();
        addTearDown(fixture.database.close);
        await fixture.seed();
        final leg = outgoing ? fixture.outgoing : fixture.incoming;
        final other = outgoing ? fixture.incoming : fixture.outgoing;
        await _open(tester, fixture, account: leg.accountId);
        expect(find.byType(TransactionCard), findsOneWidget);
        expect(_card(leg), findsOneWidget);
        expect(_card(other), findsNothing);
        expect(tester.widget<TransactionCard>(_card(leg)).entry.type, leg.type);
        expect(await fixture.finance.listEntries(), hasLength(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'focused history retains exact ${outgoing ? 'outgoing' : 'incoming'} record',
      (tester) async {
        final fixture = _Fixture();
        addTearDown(fixture.database.close);
        await fixture.seed(ordinary: 20);
        final leg = outgoing ? fixture.outgoing : fixture.incoming;
        final account = (await fixture.finance.listAccounts()).singleWhere(
          (account) => account.id == leg.accountId,
        );
        await FinanceUseCases(fixture.finance)
            .voidEntry(original: leg, account: account);
        await _open(tester, fixture, focus: leg);
        expect(find.byType(TransactionCard), findsOneWidget);
        expect(_card(leg), findsOneWidget);
        expect(find.text('صفحهٔ بعد'), findsNothing);
        expect(tester.widget<TransactionCard>(_card(leg)).entry.id, leg.id);
        expect(await fixture.finance.listEntries(), hasLength(24));
        final reversal = (await fixture.finance.listEntries()).singleWhere(
          (entry) => entry.referenceId == leg.id.value,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await _open(tester, fixture, focus: reversal);
        expect(find.byType(TransactionCard), findsOneWidget);
        expect(_card(reversal), findsOneWidget);
        expect(_card(leg), findsNothing);
        expect(find.text('صفحهٔ بعد'), findsNothing);
        expect(await fixture.finance.listEntries(), hasLength(24));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'grouped cancellation confirms both legs and refreshes without replay',
    (tester) async {
      final fixture = _Fixture();
      addTearDown(fixture.database.close);
      await fixture.seed();
      var changes = 0;
      await _open(tester, fixture, changed: () => changes++);
      Future<void> cancelMenu() async {
        final menu = find.byKey(
          ValueKey('entry-menu:${fixture.incoming.id.value}'),
        );
        await tester.ensureVisible(menu);
        await tester.pumpAndSettle();
        await tester.tap(menu);
        await tester.pumpAndSettle();
        await tester.tap(find.text(PersianCopy.financePageConfirmedTitle).last);
        await tester.pumpAndSettle();
      }

      await cancelMenu();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text(PersianCopy.commonCancel).last);
      await tester.pumpAndSettle();
      expect(await fixture.finance.listEntries(), hasLength(2));
      expect(changes, 0);
      await cancelMenu();
      await tester.tap(
        find.widgetWithText(
          FilledButton,
          PersianCopy.financePageConfirmedActions,
        ),
      );
      await tester.pumpAndSettle();
      final entries = await fixture.finance.listEntries();
      expect(entries, hasLength(4));
      expect(changes, 1);
      for (final leg in [fixture.outgoing, fixture.incoming]) {
        final reversal = entries.singleWhere(
          (e) => e.referenceId == leg.id.value,
        );
        expect(reversal.type, AccountEntryType.reversal);
        expect(reversal.signedAmount.minorUnits, -leg.signedAmount.minorUnits);
        expect(
          entries
              .where((e) => e.accountId == leg.accountId)
              .fold<int>(0, (sum, e) => sum + e.signedAmount.minorUnits),
          0,
        );
      }
      final menu = tester.widget<PopupMenuButton<String>>(
        find.byKey(ValueKey('entry-menu:${fixture.incoming.id.value}')),
      );
      expect(
        menu
            .itemBuilder(tester.element(_card(fixture.incoming)))
            .whereType<PopupMenuItem<String>>()
            .map((e) => e.value),
        isNot(contains('void')),
      );
      expect(find.byType(TransactionCard), findsNWidgets(3));
      await fixture.inbox.confirmTransferPair(fixture.request);
      expect(await fixture.finance.listEntries(), hasLength(4));
      expect(
        (await fixture.inbox.listSuggestions()).every(
          (s) => s.status == SuggestionStatus.confirmed,
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
