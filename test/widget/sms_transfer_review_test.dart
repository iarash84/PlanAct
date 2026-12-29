import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/core/presentation/planact_jalali_date_picker.dart';
import 'package:planact/features/inbox/domain/sms_currency_evidence.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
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
import 'package:planact/features/calendar/data/drift_calendar_transaction_reader.dart';
import 'package:planact/features/calendar/domain/calendar_visibility.dart';
import 'package:planact/features/reports/data/drift_reports_reader.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/today/application/attention_engine.dart';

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
  for (final scenario in [
    'alone',
    'same-direction',
    'rejected',
    'unknown',
    'different-amount',
    'unresolved-unit',
  ]) {
    testWidgets(
      'manual transfer action remains available with $scenario counterpart',
      (tester) async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(database.close);
        final repository = DriftInboxRepository(database);
        final commands = InboxUseCases(repository);
        await commands.stageSms(
          rawText: 'برداشت مبلغ ۲۵۰۰ rial',
          sourceKey: 'visibility:source',
          currency: 'IRR',
          importedAt: DateTime(2026, 9, 20, 12),
        );
        if (scenario != 'alone') {
          final other = await commands.stageSms(
            rawText:
                '${scenario == 'same-direction' ? 'برداشت' : 'واریز'} مبلغ ${scenario == 'different-amount' ? '۳۰۰۰' : '۲۵۰۰'}${scenario == 'unresolved-unit' ? '' : ' rial'}',
            sourceKey: 'visibility:other',
            currency: 'IRR',
            importedAt: DateTime(2026, 9, 21, 12),
          );
          if (scenario == 'rejected') await commands.reject(other);
          if (scenario == 'unknown') {
            await commands.edit(
              other,
              TransactionDraft.fromReviewJson({
                ...other.draft.toReviewJson(),
                'direction': 'unknown',
              }),
            );
          }
        }
        await _route(tester, database);
        expect(find.text(_manual), findsWidgets);
        await _tap(tester, find.text(_manual).last);
        if (scenario != 'unresolved-unit') {
          expect(
            find.textContaining('مبلغ مثبت و برابر پیدا نشد'),
            findsOneWidget,
          );
        }
        await _tap(tester, find.text('انصراف'));
        expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'manual transfer pair on a later page is discoverable without a write',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftInboxRepository(database);
      final commands = InboxUseCases(repository);
      final source = await commands.stageSms(
        rawText: 'برداشت مبلغ ۲۵۰۰ rial',
        sourceKey: 'paged:outgoing',
        currency: 'IRR',
        importedAt: DateTime(2026, 9, 1, 12),
      );
      final counterpart = await commands.stageSms(
        rawText: 'واریز مبلغ ۲۵۰۰ rial',
        sourceKey: 'paged:incoming',
        currency: 'IRR',
        importedAt: DateTime(2026, 9, 1, 12, 1),
      );
      for (var index = 0; index < 50; index++) {
        await commands.stageSms(
          rawText: 'برداشت مبلغ ۱۰۰۰ rial',
          sourceKey: 'paged:noise:$index',
          currency: 'IRR',
          importedAt: DateTime(2026, 9, 2, 12).add(Duration(minutes: index)),
        );
      }
      final before = (await repository.listSuggestions())
          .map(SmsTransferPairing.snapshot)
          .toList();
      await _route(tester, database);

      expect(
        find.byKey(ValueKey('transfer-counterpart:${source.id}')),
        findsNothing,
      );
      expect(
        find.byKey(ValueKey('transfer-counterpart:${counterpart.id}')),
        findsNothing,
      );
      final discover = find.byKey(const ValueKey('inbox-manual-pair-page'));
      expect(discover, findsOneWidget);

      await _tap(tester, discover);
      expect(
        find.byKey(ValueKey('transfer-counterpart:${source.id}')),
        findsOneWidget,
      );
      expect(
        (await repository.listSuggestions()).map(SmsTransferPairing.snapshot),
        before,
      );
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);

      await _tap(
        tester,
        find.byKey(ValueKey('transfer-counterpart:${source.id}')),
      );
      await _tap(tester, find.text('انصراف'));
      expect(
        (await repository.listSuggestions()).map(SmsTransferPairing.snapshot),
        before,
      );
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'manual action stays inside card for delayed equal-amount unknown-time SMS $dark',
      (tester) async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(database.close);
        final repository = DriftInboxRepository(database);
        final commands = InboxUseCases(repository);
        var source = await commands.stageSms(
          rawText: 'برداشت مبلغ ۲۵۰۰ rial',
          sourceKey: 'visibility:source',
          currency: 'IRR',
          importedAt: DateTime(2026, 9, 20, 12),
        );
        var other = await commands.stageSms(
          rawText: 'واریز مبلغ ۲۵۰۰ rial',
          sourceKey: 'visibility:delayed',
          currency: 'IRR',
          importedAt: DateTime(2026, 9, 23, 12),
        );
        source = await commands.edit(
          source,
          TransactionDraft.fromReviewJson({
            ...source.draft.toReviewJson(),
            'accountHint': '****7890',
          }),
        );
        other = await commands.edit(
          other,
          TransactionDraft.fromReviewJson({
            ...other.draft.toReviewJson(),
            'accountHint': '••••3210',
          }),
        );
        expect(other.draft.currencyEvidence!.requiresSelection, isFalse);
        expect(SmsTransferPairing.sourceTime(source), isNull);
        expect(SmsTransferPairing.sourceTime(other), isNull);
        final before = (await repository.listSuggestions())
            .map(SmsTransferPairing.snapshot)
            .toList();
        await _route(tester, database, dark: dark, width: 320, scale: 2);
        final action = find.byKey(
          ValueKey('transfer-counterpart:${source.id}'),
        );
        await _tap(tester, action);
        await _tap(tester, find.text('انصراف'));
        final card = find
            .ancestor(of: action, matching: find.byType(Card))
            .first;
        expect(card, findsOneWidget);
        final actions = find
            .ancestor(of: action, matching: find.byType(Wrap))
            .first;
        expect(
          find.descendant(of: actions, matching: find.text('ویرایش')),
          findsOneWidget,
        );
        expect(
          (await repository.listSuggestions()).map(SmsTransferPairing.snapshot),
          before,
        );
        expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
        expect(await repository.dismissedTransferPairs(), isEmpty);
        await commands.reject(other);
        final refresh = tester.widget<RefreshIndicator>(
          find.byType(RefreshIndicator).first,
        );
        await refresh.onRefresh();
        await tester.pumpAndSettle();
        expect(find.text(_manual), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'explicit unit and Jalali date/time UI edits unblock real pairing',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final finance = DriftFinanceRepository(database);
      for (final name in ['مبدأ', 'مقصد']) {
        await finance.saveAccount(
          FinancialAccount(
            id: StableId.generate(),
            name: name,
            currency: 'IRR',
            type: FinancialAccountType.bank,
          ),
        );
      }
      final repository = DriftInboxRepository(database);
      final commands = InboxUseCases(repository);
      final originals = <InboxSuggestion>[];
      for (final direction in ['برداشت', 'واریز']) {
        originals.add(
          await commands.stageSms(
            rawText: '$direction مبلغ ۲۵۰۰',
            sourceKey: 'picker:$direction',
            currency: 'IRR',
            importedAt: DateTime(2026, 9, 20, 12),
          ),
        );
      }
      expect(
        originals.every((s) => s.draft.currencyEvidence!.requiresSelection),
        isTrue,
      );
      await _route(tester, database);
      expect(find.text(_manual), findsNWidgets(2));
      for (final original in originals) {
        // The existing editor is reached from the item's own card, not invoked directly.
        final card = find.byKey(ValueKey(original.id));
        await _tap(
          tester,
          find.descendant(of: card, matching: find.text('ویرایش')),
        );
        await _tap(tester, find.byType(DropdownButtonFormField<SmsMoneyUnit>));
        await _tap(tester, find.text('ریال').last);
        await _tap(tester, find.byIcon(Icons.calendar_month_outlined).last);
        expect(find.byType(PlanActJalaliDatePicker), findsOneWidget);
        await _tap(tester, find.text('تأیید تاریخ'));
        await _tap(tester, find.text('انتخاب ساعت تراکنش (نامشخص)'));
        expect(find.byType(TimePickerDialog), findsOneWidget);
        await _tap(tester, find.text('تأیید ساعت'));
        await _tap(tester, find.text('ذخیره و بررسی'));
        final edited = (await repository.listSuggestions()).singleWhere(
          (s) => s.id == original.id,
        );
        expect(edited.revision, original.revision + 1);
        expect(edited.draft.currencyEvidence!.selectedUnit, SmsMoneyUnit.rial);
        expect(edited.draft.dateSource, TransactionDateSource.reviewer);
        expect(
          edited.draft.occurredAt.isAtSameMomentAs(DateTime(2026, 9, 20, 12)),
          isTrue,
        );
        expect(
          edited.extractedEvidence!.toJson(),
          original.extractedEvidence!.toJson(),
        );
        expect(await finance.listEntries(), isEmpty);
      }
      await _tap(
        tester,
        find.byKey(ValueKey('transfer-counterpart:${originals.first.id}')),
      );
      await _tap(tester, find.byType(SimpleDialogOption));
      await _tap(tester, find.byKey(const ValueKey('from:null')));
      await _tap(tester, find.text('مبدأ').last);
      await _tap(tester, find.byKey(const ValueKey('to:null')));
      await _tap(tester, find.text('مقصد').last);
      await _tap(tester, find.text(_confirm));
      expect(await finance.listEntries(), hasLength(2));
      expect(
        (await repository.listSuggestions()).every(
          (s) => s.status == SuggestionStatus.confirmed,
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );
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
      PersonalReport? refreshedReport;
      TodayDashboard? refreshedToday;
      var refreshedCalendarCount = -1;
      await _route(
        tester,
        database,
        onChanged: () async {
          changed++;
          final filter = ReportFilter(
            from: LocalDate(2026, 9, 20),
            to: LocalDate(2026, 9, 20),
          );
          final snapshot = await DriftReportsReader(database)
              .read(filter, now: DateTime(2026, 9, 21));
          refreshedReport = buildPersonalReport(
            snapshot,
            filter,
            kind: PersonalReportKind.accounts,
            now: DateTime(2026, 9, 21),
          );
          refreshedToday = const AttentionEngine().build(
            now: DateTime(2026, 9, 21),
            commitments: snapshot.commitments,
            plans: const {},
            expectations: snapshot.expectations,
            matches: snapshot.matches,
            inboxSuggestions: await repository.listSuggestions(),
            entries: snapshot.entries,
            accounts: snapshot.accounts,
          );
          refreshedCalendarCount =
              (await DriftCalendarTransactionReader(database).loadRange(
                LocalDate(2026, 9, 20),
                LocalDate(2026, 9, 21),
                const CalendarVisibility(transfers: true),
              )).length;
        },
      );
      expect(find.text(_review), findsOneWidget);
      expect(find.text(_manual), findsNothing);
      await _tap(tester, find.text(_review));
      expect(find.byKey(const ValueKey('from:null')), findsOneWidget);
      expect(find.byKey(const ValueKey('to:null')), findsOneWidget);
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
      await _tap(tester, find.text('انصراف'));
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
      expect(
        (await repository.listSuggestions()).every(SmsTransferPairing.eligible),
        isTrue,
      );
      await _tap(tester, find.text(_review));
      await _selectAccounts(tester);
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
      expect(refreshedCalendarCount, 1);
      expect(refreshedReport!.cashTotals, isEmpty);
      expect(refreshedReport!.movements, hasLength(2));
      expect(
        refreshedReport!.accounts
            .singleWhere((a) => a.account.id == pair.fromAccountId)
            .closing,
        -2500,
      );
      expect(
        refreshedReport!.accounts
            .singleWhere((a) => a.account.id == pair.toAccountId)
            .closing,
        2500,
      );
      expect(refreshedToday!.inbox, isEmpty);
      expect(refreshedToday!.attention, isEmpty);
      expect(refreshedToday!.financialSnapshot.unmatchedTransactionCount, 0);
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
      // The candidate card carries source time; its separate action selects it.
      final delayedCard = find.byKey(
        ValueKey('transfer-candidate:${delayed.id}'),
      );
      expect(
        find.descendant(
          of: delayedCard,
          matching: find.textContaining(
            smsReviewTimestamp(SmsTransferPairing.sourceTime(delayed)!),
          ),
        ),
        findsOneWidget,
      );
      final option = find.descendant(
        of: delayedCard,
        matching: find.byType(SimpleDialogOption),
      );
      expect(option, findsOneWidget);
      await _tap(tester, option);
      final review = tester.widget<SmsTransferReview>(
        find.byType(SmsTransferReview),
      );
      expect(review.outgoing.id, pair.outgoing.id);
      expect(review.incoming.id, delayed.id);
      expect(await DriftFinanceRepository(database).listEntries(), isEmpty);
      await _selectAccounts(tester);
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

  testWidgets(
    'account archived while review is open rejects save; refresh disables stale selection and explicit restore retry succeeds',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final pair = await _exactPair(database);
      final finance = DriftFinanceRepository(database);
      final account = (await finance.listAccounts()).singleWhere(
        (a) => a.id == pair.toAccountId,
      );
      await _route(tester, database);
      await _tap(tester, find.text(_review));
      await _selectAccounts(tester);
      await FinanceUseCases(finance).archive(account);
      await _tap(tester, find.text(_confirm));
      expect(find.text(_refresh), findsOneWidget);
      expect(await finance.listEntries(), isEmpty);
      await _tap(tester, find.text(_refresh));
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, _confirm))
            .onPressed,
        isNull,
      );
      expect(await finance.listEntries(), isEmpty);
      await _tap(tester, find.text('انصراف'));
      await FinanceUseCases(finance).restore(account);
      await tester.pumpWidget(const SizedBox());
      await _route(tester, database);
      await _tap(tester, find.text(_review));
      await _selectAccounts(tester);
      await _tap(tester, find.text(_confirm));
      expect(await finance.listEntries(), hasLength(2));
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
          contains('تاریخ تراکنش و منشأ تاریخ ذخیره‌شده نامشخص است.'),
        );
        expect(
          text,
          contains(
            'دریافت پیامک: ${smsReviewTimestamp(unknown.draft.receivedAt!)}',
          ),
        );
        expect(
          text,
          isNot(
            contains(
              'تاریخ استخراج‌شدهٔ تراکنش: ${smsReviewTimestamp(unknown.draft.occurredAt)}',
            ),
          ),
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

Future<void> _selectAccounts(WidgetTester tester) async {
  await _tap(tester, find.byKey(const ValueKey('from:null')));
  await _tap(tester, find.text('مبدأ').last);
  await _tap(tester, find.byKey(const ValueKey('to:null')));
  await _tap(tester, find.text('مقصد').last);
}
