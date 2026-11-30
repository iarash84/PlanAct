import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/domain/account_identifiers.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_transfer_pair.dart';
import 'package:planact/features/inbox/presentation/sms_review_editor.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/presentation/sms_transfer_review.dart';
import 'package:planact/features/inbox/presentation/inbox_page.dart';

import '../repository/sms_transfer_pair_test.dart' show stagePair;

const _review = 'بررسی انتقال';
const _manual = 'انتخاب پیامک مقابل برای انتقال';
const _confirm = 'تأیید و ثبت انتقال';
const _refresh = 'تازه‌سازی اطلاعات برای بررسی دوباره';

Future<SmsTransferRequest> _exactPair(AppDatabase database) async {
  final finance = DriftFinanceRepository(database);
  final accounts = <FinancialAccount>[];
  for (final (name, number) in [
    ('مبدأ', '1234567890'),
    ('مقصد', '9876543210'),
  ]) {
    final account = FinancialAccount(
      id: StableId.generate(),
      name: name,
      currency: 'IRR',
      type: FinancialAccountType.bank,
      identifiers: AccountIdentifiers(accountNumber: number),
    );
    await finance.saveAccount(account);
    accounts.add(account);
  }
  final inbox = InboxUseCases(DriftInboxRepository(database));
  final outgoing = await inbox.stageSms(
    rawText: 'برداشت مبلغ ۲۵۰۰ rial; account: 1234567890; balance: 9000 rial; date: 2026-09-20; time: 12:00',
    sourceKey: 'exact:out',
    currency: 'IRR',
    importedAt: DateTime.utc(2026, 9, 21),
  );
  final incoming = await _incoming(database, 'exact:in');
  // These are parser-produced originals, not reviewed hints injected into fixtures.
  expect(outgoing.extractedEvidence!.draft.accountHint, '1234567890');
  expect(incoming.extractedEvidence!.draft.accountHint, '9876543210');
  return SmsTransferRequest(
    outgoing: outgoing,
    incoming: incoming,
    fromAccountId: accounts.first.id,
    toAccountId: accounts.last.id,
  );
}

Future<InboxSuggestion> _incoming(
  AppDatabase database,
  String key, {
  String? time = '12:02',
}) => InboxUseCases(DriftInboxRepository(database)).stageSms(
  rawText:
      'واریز مبلغ ۲۵۰۰ rial; account: 9876543210; balance: 6000 rial${time == null ? '' : '; date: 2026-09-20; time: $time'}',
  sourceKey: key,
  currency: 'IRR',
  importedAt: DateTime.utc(2026, 9, 23, 19, 47),
);

Future<void> _route(
  WidgetTester tester,
  AppDatabase database, {
  bool dark = false,
  double width = 900,
  double scale = 1,
  Future<void> Function()? onChanged,
}) async {
  final unit = MoneyUnitController(null);
  addTearDown(unit.dispose);
  await tester.binding.setSurfaceSize(Size(width, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MoneyUnitScope(
      controller: unit,
      child: MaterialApp(
        theme: dark ? PlanActTheme.dark() : PlanActTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: Scaffold(
          body: InboxPage(
            inbox: InboxUseCases(DriftInboxRepository(database)),
            finance: DriftFinanceRepository(database),
            pendingOnly: true,
            onDataChanged: onChanged,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      350,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'automatic route requires explicit confirmation and retains both originals',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final pair = await _exactPair(database);
      final repository = DriftInboxRepository(database);
      final original = (await repository.listSuggestions())
          .map((s) => s.extractedEvidence!.toJson())
          .toList();
      var changed = 0;
      await _route(
        tester,
        database,
        onChanged: () async {
          changed++;
        },
      );
      expect(find.text(_review), findsOneWidget);
      expect(find.text(_manual), findsNothing);
      await _tap(tester, find.text(_review));
      expect(
        find.byKey(ValueKey('from:${pair.fromAccountId}')),
        findsOneWidget,
      );
      expect(find.byKey(ValueKey('to:${pair.toAccountId}')), findsOneWidget);
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
      await _tap(tester, find.text('انصراف'));
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
      expect(
        (await repository.listSuggestions()).every(SmsTransferPairing.eligible),
        isTrue,
      );
      await _tap(tester, find.text(_review));
      await _tap(tester, find.text(_confirm));
      final entries = await DriftFinanceRepository(database).listEntries();
      expect(entries, hasLength(2));
      expect(entries.map((e) => e.type).toSet(), {
        AccountEntryType.transferOut,
        AccountEntryType.transferIn,
      });
      expect(entries.map((e) => e.transferGroupId).toSet(), hasLength(1));
      expect(
        (await repository.listSuggestions())
            .map((s) => s.extractedEvidence!.toJson())
            .toList(),
        original,
      );
      expect(find.text(_review), findsNothing);
      expect(changed, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ambiguous automatic candidates require chooser; delayed counterpart remains selectable',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final pair = await _exactPair(database);
      await _incoming(database, 'ambiguous');
      final delayed = await _incoming(database, 'delayed', time: '15:30');
      await _route(tester, database);
      expect(find.text(_review), findsNothing);
      // Locate the outgoing route, regardless of Inbox sort order.
      final manual = find.text(_manual);
      for (var i = 0; i < manual.evaluate().length; i++) {
        await _tap(tester, manual.at(i));
        if (find.byType(SimpleDialogOption).evaluate().length == 3) break;
        Navigator.of(tester.element(find.byType(SimpleDialog))).pop();
        await tester.pumpAndSettle();
      }
      expect(find.byType(SimpleDialogOption), findsNWidgets(3));
      // Options carry their complete source timestamp, including the delayed one.
      final option = find.byWidgetPredicate(
        (w) =>
            w is SimpleDialogOption &&
            w.child is Text &&
            (w.child as Text).data!.contains(
              smsReviewTimestamp(SmsTransferPairing.sourceTime(delayed)!),
            ),
      );
      expect(option, findsOneWidget);
      await _tap(tester, option);
      final review = tester.widget<SmsTransferReview>(
        find.byType(SmsTransferReview),
      );
      expect(review.outgoing.id, pair.outgoing.id);
      expect(review.incoming.id, delayed.id);
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
      await _tap(tester, find.text(_confirm));
      expect(
        await DriftFinanceRepository(database).listEntries(),
        hasLength(2),
      );
      expect(
        (await DriftInboxRepository(
          database,
        ).listSuggestions()).where(SmsTransferPairing.eligible),
        hasLength(2),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'route dismissal is pair-specific, refreshes and survives cold reopen',
    (tester) async {
      final directory = await tester.runAsync(
        () => Directory.systemTemp.createTemp('inbox-pair-route-'),
      );
      addTearDown(() => directory!.delete(recursive: true));
      final file = File('${directory!.path}/state.sqlite');
      final database = AppDatabase(NativeDatabase(file));
      final pair = await _exactPair(database);
      await _route(tester, database);
      await _tap(tester, find.text(_review));
      await _tap(tester, find.text('این دو مربوط نیستند'));
      expect(find.text(_review), findsNothing);
      final repository = DriftInboxRepository(database);
      expect(await repository.dismissedTransferPairs(), {pair.pairKey});
      expect(
        (await repository.listSuggestions()).every(SmsTransferPairing.eligible),
        isTrue,
      );
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
      await tester.pumpWidget(const SizedBox());
      await database.close();
      final reopened = AppDatabase(NativeDatabase(file));
      addTearDown(reopened.close);
      await _route(tester, reopened);
      expect(find.text(_review), findsNothing);
      await tester.pumpWidget(const SizedBox());
      final other = await _incoming(reopened, 'other-pair');
      await _route(tester, reopened);
      expect(find.text(_review), findsOneWidget);
      await _tap(tester, find.text(_review));
      expect(
        tester
            .widget<SmsTransferReview>(find.byType(SmsTransferReview))
            .incoming
            .id,
        other.id,
      );
      await _tap(tester, find.text('انصراف'));
      expect(await DriftInboxRepository(reopened).dismissedTransferPairs(), {
        pair.pairKey,
      });
      expect(await DriftFinanceRepository(reopened).listEntries(), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'stale concurrent edit requires explicit refresh and retry, retaining selected accounts',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final pair = await stagePair(database);
      final repository = DriftInboxRepository(database);
      await _route(tester, database);
      await _tap(tester, find.text(_manual).first);
      await _tap(tester, find.byType(SimpleDialogOption));
      await _tap(tester, find.byKey(const ValueKey('from:null')));
      await _tap(tester, find.text('مبدأ').last);
      await _tap(tester, find.byKey(const ValueKey('to:null')));
      await _tap(tester, find.text('مقصد').last);
      final editedJson = pair.incoming.draft.toReviewJson()
        ..['merchant'] = 'پیش‌نویس تازه';
      final edited = await InboxUseCases(repository)
          .edit(pair.incoming, TransactionDraft.fromReviewJson(editedJson));
      await _tap(tester, find.text(_confirm));
      expect(find.text(_refresh), findsOneWidget);
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
      expect(
        find.byKey(ValueKey('from:${pair.fromAccountId}')),
        findsOneWidget,
      );
      expect(find.byKey(ValueKey('to:${pair.toAccountId}')), findsOneWidget);
      await _tap(tester, find.text(_refresh));
      expect(find.text(_refresh), findsNothing);
      expect(
        find.byKey(ValueKey('from:${pair.fromAccountId}')),
        findsOneWidget,
      );
      expect(find.byKey(ValueKey('to:${pair.toAccountId}')), findsOneWidget);
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
      await _tap(tester, find.text(_confirm));
      expect(
        await DriftFinanceRepository(database).listEntries(),
        hasLength(2),
      );
      final stored = (await repository.listSuggestions()).singleWhere(
        (s) => s.id == edited.id,
      );
      expect(stored.draft.merchant, 'پیش‌نویس تازه');
      expect(
        stored.extractedEvidence!.toJson(),
        pair.incoming.extractedEvidence!.toJson(),
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'narrow 320 text2 ${dark ? 'dark' : 'light'} route and unknown-time chooser',
      (tester) async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(database.close);
        final pair = await _exactPair(database);
        await _route(tester, database, dark: dark, width: 320, scale: 2);
        await _tap(tester, find.text(_review));
        expect(tester.takeException(), isNull);
        await _tap(tester, find.text('انصراف'));
        await tester.pumpWidget(const SizedBox());
        await InboxUseCases(DriftInboxRepository(database))
            .reject(pair.incoming);
        final unknown = await _incoming(database, 'unknown', time: null);
        await _route(tester, database, dark: dark, width: 320, scale: 2);
        expect(find.text(_review), findsNothing);
        // Open the outgoing item's chooser so it displays the unknown counterpart.
        await _tap(
          tester,
          find.byKey(ValueKey('transfer-counterpart:${pair.outgoing.id}')),
        );
        final chooser = find.byType(SimpleDialog);
        expect(chooser, findsOneWidget);
        final text = tester
            .widgetList<Text>(
              find.descendant(of: chooser, matching: find.byType(Text)),
            )
            .map((w) => w.data ?? '')
            .join('\n');
        expect(
          text,
          isNot(contains(smsReviewTimestamp(unknown.draft.occurredAt))),
        );
        expect(text, contains('زمان دریافت جای زمان منبع نیست.'));
        expect(tester.takeException(), isNull);
        await _tap(tester, find.byType(SimpleDialogOption));
        expect(
          tester
              .widget<SmsTransferReview>(find.byType(SmsTransferReview))
              .incoming
              .id,
          unknown.id,
        );
        final confirm = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, _confirm),
        );
        expect(confirm.onPressed, isNull);
        expect(tester.takeException(), isNull);
        await _tap(tester, find.text('انصراف'));
        expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
      },
    );
  }
  testWidgets(
    'Inbox manual counterpart review confirms both legs and refreshes',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      await stagePair(database);
      final repository = DriftInboxRepository(database);
      final finance = DriftFinanceRepository(database);
      final unit = MoneyUnitController(null);
      addTearDown(unit.dispose);
      await tester.binding.setSurfaceSize(const Size(900, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var refreshed = 0;
      await tester.pumpWidget(
        MoneyUnitScope(
          controller: unit,
          child: MaterialApp(
            theme: PlanActTheme.light(),
            home: Scaffold(
              body: InboxPage(
                inbox: InboxUseCases(repository),
                finance: finance,
                pendingOnly: true,
                onDataChanged: () async {
                  refreshed++;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final manual = find.text('انتخاب پیامک مقابل برای انتقال').first;
      await tester.ensureVisible(manual);
      await tester.tap(manual);
      await tester.pumpAndSettle();
      final option = find.byType(SimpleDialogOption);
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(await finance.listEntries(), isEmpty);
      await tester.tap(find.byKey(const ValueKey('from:null')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('مبدأ').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('to:null')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('مقصد').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأیید و ثبت انتقال'));
      await tester.pumpAndSettle();
      expect(await finance.listEntries(), hasLength(2));
      expect(find.byType(SmsTransferReview), findsNothing);
      expect(refreshed, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'opening and cancelling shared transfer review write nothing; dismissal keeps SMS',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final request = await stagePair(database);
      final repository = DriftInboxRepository(database);
      final finance = DriftFinanceRepository(database);
      final unit = MoneyUnitController(null);
      addTearDown(unit.dispose);
      await tester.binding.setSurfaceSize(const Size(900, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MoneyUnitScope(
          controller: unit,
          child: MaterialApp(
            theme: PlanActTheme.light(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showDialog<bool>(
                    context: context,
                    builder: (_) => SmsTransferReview(
                      outgoing: request.outgoing,
                      incoming: request.incoming,
                      repository: repository,
                      finance: finance,
                      inbox: InboxUseCases(repository),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(await finance.listEntries(), isEmpty);
      expect(await repository.dismissedTransferPairs(), isEmpty);
      await tester.tap(find.text('انصراف'));
      await tester.pumpAndSettle();
      expect(await finance.listEntries(), isEmpty);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('این دو مربوط نیستند'));
      await tester.pumpAndSettle();
      expect(await repository.dismissedTransferPairs(), {request.pairKey});
      expect(await finance.listEntries(), isEmpty);
      expect(await repository.listSuggestions(), hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );
}
