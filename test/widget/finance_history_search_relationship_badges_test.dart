import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/core/presentation/planact_state_message.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/commitments/presentation/commitment_browse_sheet.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/finance_page.dart';
import 'package:planact/features/finance/presentation/transaction_card.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/search/application/search_reader.dart';
import 'package:planact/features/search/domain/search.dart';
import 'package:planact/features/search/presentation/search_page.dart';

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  for (var attempt = 0; target.evaluate().isEmpty && attempt < 30; attempt++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -250));
    await tester.pumpAndSettle();
  }
  expect(target, findsWidgets);
  await tester.ensureVisible(target.first);
  await tester.pumpAndSettle();
}

class _SummaryRequest {
  _SummaryRequest(
    Iterable<StableId> commitments,
    Iterable<StableId> transactions,
  ) : commitments = commitments.toSet(),
      transactions = transactions.toSet();
  final Set<StableId> commitments;
  final Set<StableId> transactions;
  final result = Completer<FinancialRelationshipSummaries>();

  void complete(FinancialRelationshipKind kind) {
    result.complete(
      FinancialRelationshipSummaries(
        transactions: {
          for (final id in transactions)
            id: TransactionFinancialRelationshipSummary(kind),
        },
        commitments: {
          for (final id in commitments)
            id: CommitmentFinancialRelationshipSummary(
              activeTransactionCount: kind == FinancialRelationshipKind.none
                  ? 0
                  : 1,
              hasHistory: false,
            ),
        },
      ),
    );
  }
}

class _Summaries implements FinancialRelationshipSummaryReader {
  final requests = <_SummaryRequest>[];
  @override
  Future<FinancialRelationshipSummaries> readSummaries({
    Iterable<StableId> commitmentIds = const [],
    Iterable<StableId> transactionIds = const [],
  }) {
    final request = _SummaryRequest(commitmentIds, transactionIds);
    requests.add(request);
    return request.result.future;
  }
}

class _Finance extends InMemoryFinanceRepository {
  bool fail = false;
  @override
  Future<List<FinancialAccount>> listAccounts() async {
    if (fail) throw StateError('read failed');
    return super.listAccounts();
  }
}

class _Search implements SearchReader {
  _Search(this.documents);
  final List<SearchDocument> documents;
  @override
  Future<List<SearchDocument>> read() async => documents;
}

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('fa'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: child,
);

Future<AccountEntry> _seed(_Finance repository, {int count = 2}) async {
  final account = FinancialAccount(
    id: StableId.generate(),
    name: 'حساب',
    currency: 'IRR',
    type: FinancialAccountType.cash,
  );
  await repository.saveAccount(account);
  late AccountEntry entry;
  for (var i = 0; i < count; i++) {
    entry = AccountEntry(
      id: StableId.generate(),
      accountId: account.id,
      type: AccountEntryType.expense,
      amount: const Money(minorUnits: 1000, currency: 'IRR'),
      occurredAt: DateTime(2026, 11, 28),
      note: 'تراکنش $i',
    );
    await repository.saveEntry(entry);
  }
  return entry;
}

void main() {
  testWidgets(
    'Finance summary failure is actionable, keeps record usable and retry recovers',
    (tester) async {
      final repository = _Finance();
      final entry = await _seed(repository, count: 1);
      final summaries = _Summaries();
      final key = GlobalKey<FinancePageState>();
      await tester.pumpWidget(
        _app(
          FinancePage(
            key: key,
            repository: repository,
            focusedRecordId: entry.id.value,
            summaryReader: summaries,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = planActL10n(tester.element(find.byType(FinancePage)));
      summaries.requests.single.complete(FinancialRelationshipKind.allocation);
      await tester.pumpAndSettle();
      expect(find.text(l10n.relationshipBadgeAllocation), findsOneWidget);

      final refresh = key.currentState!.refreshData();
      await tester.pumpAndSettle();
      expect(find.text(l10n.relationshipBadgeAllocation), findsNothing);
      summaries.requests.last.result.completeError(
        StateError('summary failed'),
      );
      await refresh;
      await tester.pumpAndSettle();
      expect(find.text(l10n.relatedFinanceLoadError), findsOneWidget);
      expect(find.byType(PlanActStateMessage), findsOneWidget);
      expect(find.byType(TransactionCard), findsOneWidget);
      final menu = find.byKey(ValueKey('entry-menu:${entry.id.value}'));
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.byType(PopupMenuItem<String>), findsWidgets);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text(l10n.commonRetry));
      await tester.tap(find.text(l10n.commonRetry));
      await tester.pumpAndSettle();
      expect(find.text(l10n.relatedFinanceLoadError), findsNothing);
      expect(find.text(l10n.relationshipBadgeAllocation), findsNothing);
      expect(summaries.requests, hasLength(3));
      final newer = key.currentState!.refreshData();
      await tester.pumpAndSettle();
      summaries.requests.last.complete(FinancialRelationshipKind.descriptive);
      await newer;
      await tester.pumpAndSettle();
      summaries.requests[2].result.completeError(
        StateError('obsolete failure'),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.relatedFinanceLoadError), findsNothing);
      expect(find.text(l10n.relationshipBadgeHistory), findsOneWidget);
      expect(await repository.listEntries(), hasLength(1));
    },
  );

  testWidgets(
    'Search summary failure leaves results enabled, retry retains query and recovers',
    (tester) async {
      final commitment = Commitment.create(title: 'نمونه تعهد');
      final summaries = _Summaries();
      final refresh = ChangeNotifier();
      addTearDown(refresh.dispose);
      var opened = false;
      await tester.pumpWidget(
        _app(
          SearchPage(
            reader: _Search([
              SearchDocument(
                target: CommitmentSearchTarget(commitment),
                title: commitment.title,
                description: '',
                keywords: const [],
                sortDate: commitment.createdAt,
              ),
            ]),
            summaryReader: summaries,
            refreshListenable: refresh,
            onOpenCommitment: (_) async {
              opened = true;
            },
            onOpenNote: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = planActL10n(tester.element(find.byType(SearchPage)));
      final result = find.byKey(
        ValueKey('search-result-commitment-${commitment.id.value}'),
      );
      await tester.enterText(
        find.byKey(const ValueKey('global-search-query')),
        'نمونه',
      );
      await tester.pump(const Duration(milliseconds: 200));
      summaries.requests.single.complete(FinancialRelationshipKind.allocation);
      await tester.pumpAndSettle();
      expect(find.text(l10n.relationshipBadgeTransaction), findsOneWidget);
      refresh.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.text(l10n.relationshipBadgeTransaction), findsNothing);
      summaries.requests.last.result.completeError(
        StateError('summary failed'),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.relatedFinanceLoadError), findsOneWidget);
      expect(tester.widget<ListTile>(result).enabled, isTrue);
      expect(tester.widget<ListTile>(result).onTap, isNotNull);
      await tester.tap(find.text(l10n.commonRetry));
      await tester.pumpAndSettle();
      expect(find.text(l10n.relatedFinanceLoadError), findsNothing);
      expect(find.text(l10n.relationshipBadgeTransaction), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'نمونه',
      );
      summaries.requests.last.complete(FinancialRelationshipKind.allocation);
      await tester.pumpAndSettle();
      expect(find.text(l10n.relationshipBadgeTransaction), findsOneWidget);
      refresh.notifyListeners();
      await tester.pumpAndSettle();
      final obsolete = summaries.requests.last;
      refresh.notifyListeners();
      await tester.pumpAndSettle();
      summaries.requests.last.complete(FinancialRelationshipKind.allocation);
      await tester.pumpAndSettle();
      obsolete.result.completeError(StateError('obsolete failure'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.relatedFinanceLoadError), findsNothing);
      expect(find.text(l10n.relationshipBadgeTransaction), findsOneWidget);
      await tester.ensureVisible(result);
      await tester.tap(result);
      await tester.pumpAndSettle();
      expect(opened, isTrue);
      summaries.requests.last.complete(FinancialRelationshipKind.none);
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Finance batches loaded IDs, clears refresh/error, rejects stale summaries',
    (tester) async {
      final repository = _Finance();
      await _seed(repository, count: 25);
      final entries = await repository.listEntries()
        ..sort((a, b) => b.id.value.compareTo(a.id.value));
      final ids = entries.take(20).map((entry) => entry.id).toSet();
      final summaries = _Summaries();
      final key = GlobalKey<FinancePageState>();
      await tester.pumpWidget(
        _app(
          FinancePage(
            key: key,
            repository: repository,
            summaryReader: summaries,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(summaries.requests, hasLength(1));
      expect(summaries.requests.single.transactions, ids);
      expect(summaries.requests.single.commitments, isEmpty);
      summaries.requests.single.complete(FinancialRelationshipKind.allocation);
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.byType(TransactionCard));
      expect(
        tester
            .widget<TransactionCard>(find.byType(TransactionCard).first)
            .relationshipSummary
            ?.kind,
        FinancialRelationshipKind.allocation,
      );

      final older = key.currentState!.refreshData();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TransactionCard>(find.byType(TransactionCard).first)
            .relationshipSummary,
        isNull,
      );
      final newer = key.currentState!.refreshData();
      await tester.pumpAndSettle();
      expect(summaries.requests, hasLength(3));
      summaries.requests[2].complete(FinancialRelationshipKind.none);
      await newer;
      await tester.pumpAndSettle();
      summaries.requests[1].complete(FinancialRelationshipKind.both);
      await older;
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TransactionCard>(find.byType(TransactionCard).first)
            .relationshipSummary
            ?.kind,
        FinancialRelationshipKind.none,
      );

      final failedSummary = key.currentState!.refreshData();
      await tester.pumpAndSettle();
      summaries.requests.last.result.completeError(
        StateError('summary failed'),
      );
      await failedSummary;
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TransactionCard>(find.byType(TransactionCard).first)
            .relationshipSummary,
        isNull,
      );
      repository.fail = true;
      await key.currentState!.refreshData();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TransactionCard>(find.byType(TransactionCard).first)
            .relationshipSummary,
        isNull,
      );
      expect(summaries.requests, hasLength(4));
      expect(await repository.listEntries(), hasLength(25));
    },
  );

  testWidgets(
    'Finance summary batches follow page and filters and discard obsolete reads',
    (tester) async {
      final repository = _Finance();
      await _seed(repository, count: 45);
      final entries = await repository.listEntries()
        ..sort((a, b) => b.id.value.compareTo(a.id.value));
      final other = FinancialAccount(
        id: StableId.generate(),
        name: 'حساب دوم',
        currency: 'IRR',
        type: FinancialAccountType.cash,
      );
      await repository.saveAccount(other);
      final income = AccountEntry(
        id: StableId.generate(),
        accountId: other.id,
        type: AccountEntryType.income,
        amount: const Money(minorUnits: 1000, currency: 'IRR'),
        occurredAt: DateTime(2026, 11, 27),
      );
      await repository.saveEntry(income);
      final summaries = _Summaries();
      await tester.pumpWidget(
        _app(FinancePage(repository: repository, summaryReader: summaries)),
      );
      await tester.pumpAndSettle();
      expect(
        summaries.requests.single.transactions,
        entries.take(20).map((entry) => entry.id).toSet(),
      );

      Future<void> page(String label) async {
        await _scrollTo(tester, find.widgetWithText(OutlinedButton, label));
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, label).first,
            )
            .onPressed!();
      }

      await page(PersianCopy.commonNextPage);
      await tester.pumpAndSettle();
      expect(summaries.requests, hasLength(2));
      expect(
        summaries.requests.last.transactions,
        entries.skip(20).take(20).map((entry) => entry.id).toSet(),
      );
      await page(PersianCopy.commonNextPage);
      await tester.pumpAndSettle();
      expect(summaries.requests, hasLength(3));
      expect(summaries.requests.last.transactions, {
        ...entries.skip(40).map((entry) => entry.id),
        income.id,
      });
      await page(PersianCopy.commonPreviousPage);
      await tester.pumpAndSettle();
      expect(summaries.requests, hasLength(4));
      expect(
        summaries.requests.last.transactions,
        entries.skip(20).take(20).map((entry) => entry.id).toSet(),
      );

      // Type changes reset pagination and issue a fresh bounded batch.
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      tester
          .widget<DropdownButton<AccountEntryType?>>(
            find.byType(DropdownButton<AccountEntryType?>),
          )
          .onChanged!(AccountEntryType.income);
      await tester.pumpAndSettle();
      expect(summaries.requests, hasLength(5));
      expect(summaries.requests.last.transactions, {income.id});
      summaries.requests.last.complete(FinancialRelationshipKind.none);
      for (final request in summaries.requests.take(4)) {
        request.complete(FinancialRelationshipKind.both);
      }
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.byType(TransactionCard));
      expect(
        tester
            .widget<TransactionCard>(find.byType(TransactionCard))
            .relationshipSummary
            ?.kind,
        FinancialRelationshipKind.none,
      );

      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      tester
          .widget<DropdownButton<AccountEntryType?>>(
            find.byType(DropdownButton<AccountEntryType?>),
          )
          .onChanged!(null);
      await tester.pumpAndSettle();
      expect(summaries.requests, hasLength(6));
      expect(
        summaries.requests.last.transactions,
        entries.take(20).map((entry) => entry.id).toSet(),
      );
      tester
          .widget<DropdownButtonFormField<StableId>>(
            find.byKey(const ValueKey('finance-account-filter:null')),
          )
          .onChanged!(other.id);
      await tester.pumpAndSettle();
      expect(summaries.requests, hasLength(7));
      expect(summaries.requests.last.transactions, {income.id});
      summaries.requests.last.complete(FinancialRelationshipKind.descriptive);
      summaries.requests[5].complete(FinancialRelationshipKind.allocation);
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.byType(TransactionCard));
      expect(
        tester
            .widget<TransactionCard>(find.byType(TransactionCard))
            .relationshipSummary
            ?.kind,
        FinancialRelationshipKind.descriptive,
      );
      expect(await repository.listEntries(), hasLength(46));
    },
  );

  testWidgets(
    'focused Finance requests only target; relationship menu refreshes on return',
    (tester) async {
      final repository = _Finance();
      final entry = await _seed(repository);
      final summaries = _Summaries();
      StableId? opened;
      await tester.pumpWidget(
        _app(
          FinancePage(
            repository: repository,
            focusedRecordId: entry.id.value,
            summaryReader: summaries,
            onDetermineRelationship: (id) async {
              opened = id;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(summaries.requests.single.transactions, {entry.id});
      summaries.requests.single.complete(FinancialRelationshipKind.descriptive);
      await tester.pumpAndSettle();
      final menu = find.byKey(ValueKey('entry-menu:${entry.id.value}'));
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(PersianCopy.financePageEntryOperationsItemBuilder),
      );
      await tester.pumpAndSettle();
      expect(opened, entry.id);
      expect(summaries.requests, hasLength(2));
      summaries.requests.last.complete(FinancialRelationshipKind.none);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TransactionCard>(find.byType(TransactionCard))
            .relationshipSummary
            ?.kind,
        FinancialRelationshipKind.none,
      );
    },
  );

  testWidgets(
    'history sheet batches owners, keeps tap, refreshes return and input replacement',
    (tester) async {
      final first = Commitment.create(title: 'تعهد اول');
      final second = Commitment.create(title: 'تعهد دوم');
      final summaries = _Summaries();
      Commitment? opened;
      Widget sheet(List<Commitment> items) => _app(
        Scaffold(
          body: CommitmentBrowseSheet(
            title: 'سوابق',
            items: items,
            subtitle: (_) => 'شرح',
            summaryReader: summaries,
            onRetry: () {},
            onOpen: (item) async {
              opened = item;
            },
          ),
        ),
      );
      await tester.pumpWidget(sheet([first, second]));
      await tester.pumpAndSettle();
      expect(summaries.requests.single.commitments, {first.id, second.id});
      expect(summaries.requests.single.transactions, isEmpty);
      summaries.requests.single.complete(FinancialRelationshipKind.descriptive);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(ValueKey('commitment-browse-${first.id.value}')),
      );
      await tester.pumpAndSettle();
      expect(opened?.id, first.id);
      expect(summaries.requests, hasLength(2));
      await tester.pumpWidget(sheet([second]));
      await tester.pumpAndSettle();
      expect(summaries.requests.last.commitments, {second.id});
      summaries.requests.last.complete(FinancialRelationshipKind.none);
      summaries.requests[1].complete(FinancialRelationshipKind.both);
      await tester.pumpAndSettle();
      expect(find.text(first.title), findsNothing);
      expect(find.text(second.title), findsOneWidget);
    },
  );

  testWidgets(
    'Search batches snapshot IDs once, query does not read, tap reload retains query',
    (tester) async {
      final commitment = Commitment.create(title: 'نمونه تعهد');
      final repository = _Finance();
      final entry = await _seed(repository, count: 1);
      final account = (await repository.listAccounts()).single;
      final documents = [
        SearchDocument(
          target: CommitmentSearchTarget(commitment),
          title: commitment.title,
          description: '',
          keywords: const [],
          sortDate: commitment.createdAt,
        ),
        SearchDocument(
          target: TransactionSearchTarget(entry, account),
          title: 'نمونه تراکنش',
          description: '',
          keywords: const [],
          sortDate: entry.occurredAt,
        ),
      ];
      final summaries = _Summaries();
      var opened = false;
      await tester.pumpWidget(
        _app(
          SearchPage(
            reader: _Search(documents),
            summaryReader: summaries,
            onOpenCommitment: (_) async {
              opened = true;
            },
            onOpenNote: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(summaries.requests.single.commitments, {commitment.id});
      expect(summaries.requests.single.transactions, {entry.id});
      summaries.requests.single.complete(FinancialRelationshipKind.allocation);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('global-search-query')),
        'نمونه',
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(summaries.requests, hasLength(1));
      await tester.tap(
        find.byKey(ValueKey('search-result-commitment-${commitment.id.value}')),
      );
      await tester.pumpAndSettle();
      expect(opened, isTrue);
      expect(summaries.requests, hasLength(2));
      summaries.requests.last.complete(FinancialRelationshipKind.none);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'نمونه',
      );
      expect(find.text(commitment.title), findsOneWidget);
    },
  );
}
