import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/domain/finance_period.dart';
import 'package:planact/features/finance/domain/finance_reports.dart';
import 'package:planact/features/finance/domain/finance_transfer_grouping.dart';
import 'package:planact/features/finance/domain/transaction_history.dart';

/// Optional read capability. A result owns only a page and its card dependencies,
/// not the ledger used transiently to validate historical evidence.
abstract interface class FinancePageReader {
  Future<FinancePageSnapshot> readFinancePage(FinancePageRequest request);
}

class FinancePageRequest {
  const FinancePageRequest({
    this.page = 0,
    this.pageSize = 20,
    this.accountId,
    this.type,
    this.tagId,
    this.period,
    this.showCorrectionHistory = false,
    this.focused = false,
    this.focusedEntryId,
    this.accountsOnly = false,
  }) : assert(page >= 0),
       assert(pageSize > 0 && pageSize <= 100);

  final int page;
  final int pageSize;
  final StableId? accountId;
  final AccountEntryType? type;
  final StableId? tagId;
  final FinancePeriod? period;
  final bool showCorrectionHistory;
  final bool focused;
  final String? focusedEntryId;
  final bool accountsOnly;
}

class FinancePageSnapshot {
  const FinancePageSnapshot({
    required this.accounts,
    required this.entries,
    required this.cardDependencies,
    required this.totalCount,
    required this.page,
    required this.years,
    required this.summaries,
    required this.balances,
    required this.bankBalances,
  });

  final List<FinancialAccount> accounts;
  final List<AccountEntry> entries;
  final List<AccountEntry> cardDependencies;
  final int totalCount;
  final int page;
  final List<int> years;
  final Map<String, CashFlowSummary> summaries;
  final Map<String, Money> balances;
  final Map<String, BankBalanceSnapshot> bankBalances;
}

/// Compatibility projection for repositories without database page selection.
/// Production selects pages in SQLite and shares only the summary calculation.
FinancePageSnapshot projectFinancePage({
  required FinancePageRequest request,
  required List<FinancialAccount> accounts,
  required List<AccountEntry> entries,
  Set<String>? tagMatches,
  Map<String, BankBalanceSnapshot> bankBalances = const {},
}) {
  final grouped = financePageSummaryEntries(
    request: request,
    entries: entries,
    tagMatches: tagMatches,
  );
  final lastPage = grouped.isEmpty
      ? 0
      : (grouped.length - 1) ~/ request.pageSize;
  final page = request.page.clamp(0, lastPage);
  final visible = request.accountsOnly
      ? <AccountEntry>[]
      : request.focused
      ? grouped
            .where((entry) => entry.id.value == request.focusedEntryId)
            .toList()
      : grouped.skip(page * request.pageSize).take(request.pageSize).toList();
  final ids = visible.map((entry) => entry.id.value).toSet();
  final references = visible.map((entry) => entry.referenceId).toSet();
  final transferGroups = visible
      .map((entry) => entry.transferGroupId)
      .whereType<StableId>()
      .toSet();
  return FinancePageSnapshot(
    accounts: List.unmodifiable(accounts),
    entries: List.unmodifiable(visible),
    cardDependencies: List.unmodifiable(
      entries.where(
        (entry) =>
            ids.contains(entry.id.value) ||
            references.contains(entry.id.value) ||
            (entry.type == AccountEntryType.reversal &&
                ids.contains(entry.referenceId)) ||
            (entry.transferGroupId != null &&
                transferGroups.contains(entry.transferGroupId)),
      ),
    ),
    totalCount: grouped.length,
    page: page,
    years: List.unmodifiable(
      financePeriodYears(
        entries.map((entry) => entry.occurredAt),
        selectedYear: request.period?.year,
      ),
    ),
    summaries: Map.unmodifiable({
      for (final currency
          in accounts.map((account) => account.currency).toSet())
        currency: cashFlowSummary(grouped, currency, sourceEntries: entries),
    }),
    balances: Map.unmodifiable({
      for (final account in accounts)
        account.id.value: rebuildBalance(account, entries),
    }),
    bankBalances: Map.unmodifiable(bankBalances),
  );
}

/// Full-ledger summary calculation, never production page selection.
List<AccountEntry> financePageSummaryEntries({
  required FinancePageRequest request,
  required List<AccountEntry> entries,
  Set<String>? tagMatches,
}) {
  final byId = {for (final entry in entries) entry.id.value: entry};
  final filtered =
      entries.where((entry) {
        final classification = entry.type == AccountEntryType.reversal
            ? byId[entry.referenceId] ?? entry
            : entry;
        return (request.focused ||
                showInFinanceTransactionList(
                  entry,
                  showCorrectionHistory: request.showCorrectionHistory,
                )) &&
            (request.period == null ||
                request.period!.contains(entry.occurredAt)) &&
            (request.accountId == null ||
                entry.accountId == request.accountId) &&
            (tagMatches == null || tagMatches.contains(entry.id.value)) &&
            (request.type == null || classification.type == request.type);
      }).toList()..sort((a, b) {
        final time = b.occurredAt.compareTo(a.occurredAt);
        return time != 0 ? time : b.id.value.compareTo(a.id.value);
      });
  final grouped = groupFinanceTransfers(
    filtered,
    entries,
    focused: request.focused,
  );
  return grouped;
}
