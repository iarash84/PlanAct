import 'package:planact/features/finance/domain/finance_transfer_grouping.dart';
import 'package:planact/core/presentation/planact_state_message.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/finance/domain/transaction_history.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/finance/presentation/accounts_management_view.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/presentation/bank_balance_panel.dart';
import 'package:planact/core/presentation/undo_feedback.dart';
import 'package:planact/core/application/undo_token.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/core/money/money_input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:planact/features/finance/presentation/account_form_sheet.dart';
import 'package:planact/features/finance/presentation/account_information_card.dart';
import 'package:planact/features/finance/presentation/account_identity_icon.dart';
import 'package:planact/features/finance/presentation/transaction_account_icon.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/features/finance/presentation/financial_account_picker.dart';
import 'package:planact/features/finance/presentation/transaction_direction.dart';
import 'package:planact/features/finance/presentation/transaction_card.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/features/finance/domain/finance_period.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/domain/tag.dart';
import 'package:planact/features/classification/presentation/tag_controls.dart';
import 'package:planact/core/presentation/persian_money_text.dart';
import 'package:planact/core/presentation/planact_form_sheet.dart';
import 'package:planact/core/presentation/planact_jalali_date_picker.dart';
import 'package:planact/core/logging/app_logger.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/core/money/currency.dart';
import 'package:planact/features/finance/application/financial_expectation_use_cases.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/domain/finance_reports.dart';

/// Keep the calling draft mounted while using the existing Finance account form.
Future<void> openFinancialAccountCreation(
  BuildContext context,
  FinanceRepository repository,
) async {
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => _AccountCreationRoute(repository: repository),
    ),
  );
}

class _AccountCreationRoute extends StatefulWidget {
  const _AccountCreationRoute({required this.repository});
  final FinanceRepository repository;
  @override
  State<_AccountCreationRoute> createState() => _AccountCreationRouteState();
}

class _AccountCreationRouteState extends State<_AccountCreationRoute> {
  final _key = GlobalKey<FinancePageState>();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _key.currentState?.openAccountForm();
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(planActL10n(context).financePageBuildTitle)),
    body: FinancePage(key: _key, repository: widget.repository, embedded: true),
  );
}

enum FinanceRecordKind { account, entry }

class FinancePage extends StatefulWidget {
  const FinancePage({
    super.key,
    required this.repository,
    this.expectationRepository,
    this.summaryReader,
    this.tagRepository,
    this.onTagsChanged,
    this.onDataChanged,
    this.onDetermineRelationship,
    this.onOpenRelatedCommitments,
    this.embedded = false,
    this.bottomContentPadding = 0,
    this.showArchivedAccounts = false,
    this.showTransactionCorrectionHistory = false,
    this.manageAccounts = false,
    this.initialAccountFilter,
    this.focusedRecordId,
    this.focusedKind = FinanceRecordKind.entry,
  });

  final Future<void> Function(StableId transactionId)? onDetermineRelationship;
  final Future<void> Function(StableId transactionId)? onOpenRelatedCommitments;
  final TagRepository? tagRepository;
  final Future<void> Function()? onTagsChanged;
  final Future<void> Function()? onDataChanged;
  final FinanceRepository repository;
  final bool embedded;
  final double bottomContentPadding;
  final bool showArchivedAccounts;
  final bool showTransactionCorrectionHistory;
  final bool manageAccounts;
  final StableId? initialAccountFilter;

  /// Search opens the existing controls for exactly one durable record.
  final String? focusedRecordId;
  final FinanceRecordKind focusedKind;
  final FinancialExpectationRepository? expectationRepository;
  final FinancialRelationshipSummaryReader? summaryReader;

  @override
  State<FinancePage> createState() => FinancePageState();
}

class FinancePageState extends State<FinancePage> {
  Future<void> openTransactionForm({
    required bool income,
    Set<String> initialTags = const {},
  }) => _recordTransaction(income: income, initialTags: initialTags);

  Future<void> openAccountForm() => _addAccount();
  Future<void> refreshData() => _refresh();

  static const _logger = AppLogger();
  late final FinanceUseCases _finance = FinanceUseCases(widget.repository);
  List<FinancialAccount> _accounts = const [];
  List<AccountEntry> _entries = const [];
  Map<StableId, TransactionFinancialRelationshipSummary>
  _relationshipSummaries = {};
  int _readRevision = 0;
  int _summaryRevision = 0;
  bool _summaryFailed = false;
  Map<String, BankBalanceSnapshot> _bankBalances = {};
  static const _entriesPerPage = 20;
  int _entryPage = 0;
  final _transactionsKey = GlobalKey();
  bool _loading = true;
  String? _loadError;
  bool _hasLoaded = false;
  List<Tag> _tags = [];
  Map<String, Set<StableId>> _entryTags = {};
  StableId? _tagFilter;
  late StableId? _accountFilter = widget.initialAccountFilter;
  Set<String>? _tagMatches;
  bool _filterBusy = false;
  AccountEntryType? _typeFilter;
  int? _periodYear;
  int? _periodMonth;
  final Set<StableId> _pendingEntries = {};
  final Set<StableId> _pendingAccounts = {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant FinancePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showTransactionCorrectionHistory !=
        widget.showTransactionCorrectionHistory) {
      _entryPage = 0;
    }
    if (oldWidget.summaryReader != widget.summaryReader) {
      _refresh();
    } else if (oldWidget.showTransactionCorrectionHistory !=
            widget.showTransactionCorrectionHistory ||
        oldWidget.focusedRecordId != widget.focusedRecordId ||
        oldWidget.focusedKind != widget.focusedKind ||
        oldWidget.manageAccounts != widget.manageAccounts) {
      _refreshRelationshipSummaries();
    }
  }

  Future<void> _refresh() async {
    final revision = ++_readRevision;
    ++_summaryRevision;
    setState(() {
      _relationshipSummaries = {};
      _summaryFailed = false;
      if (!_hasLoaded) _loading = true;
    });
    try {
      final accounts = await widget.repository.listAccounts();
      final entries = await widget.repository.listEntries();
      final bankBalances = <String, BankBalanceSnapshot>{};
      if (widget.repository case final BankBalanceRepository repository) {
        for (final account in accounts.where((a) => a.currency == 'IRR')) {
          bankBalances[account.id.value] = await repository.bankBalance(
            account.id.value,
          );
        }
      }
      final tags = await widget.tagRepository?.list() ?? <Tag>[];
      final memberships = <String, Set<StableId>>{};
      if (widget.tagRepository case final TagRepository repository) {
        // Keep the full ledger for balance/reversal rules; only memberships
        // depend on which records this route actually presents.
        final entriesWithTags = widget.focusedRecordId == null
            ? entries
            : widget.focusedKind == FinanceRecordKind.entry
            ? entries.where((entry) => entry.id.value == widget.focusedRecordId)
            : const <AccountEntry>[];
        for (final entry in entriesWithTags) {
          memberships[entry.id.value] = await repository.tagsFor(
            entry.id.value,
            TaggableType.accountEntry,
          );
        }
      }
      final selected = tags.any((tag) => tag.id == _tagFilter)
          ? _tagFilter
          : null;
      final matches = selected == null
          ? null
          : await widget.tagRepository!.recordsWithTag(
              selected,
              TaggableType.accountEntry,
            );
      if (!mounted || revision != _readRevision) return;
      setState(() {
        _tags = tags;
        _entryTags = memberships;
        _tagFilter = selected;
        _tagMatches = matches;
        _accounts = accounts;
        if (!accounts.any((account) => account.id == _accountFilter)) {
          _accountFilter = null;
        }
        _bankBalances = bankBalances;
        _entries = entries;
        final count = _filteredEntries.length;
        _entryPage = _entryPage.clamp(
          0,
          count == 0 ? 0 : (count - 1) ~/ _entriesPerPage,
        );
        _hasLoaded = true;
        _loadError = null;
        _loading = false;
      });
      await _refreshRelationshipSummaries();
    } catch (error) {
      _logger.error(
        'Finance refresh failed',
        fields: {'errorType': error.runtimeType.toString()},
      );
      if (mounted && revision == _readRevision) {
        setState(() {
          _relationshipSummaries = {};
          _loading = false;
          _loadError = PersianCopy.financePageRefreshMessage;
        });
      }
    }
  }

  Future<void> _refreshRelationshipSummaries() async {
    final revision = ++_summaryRevision;
    setState(() {
      _relationshipSummaries = {};
      _summaryFailed = false;
    });
    final reader = widget.summaryReader;
    if (reader == null || widget.manageAccounts || !_hasLoaded) return;
    final ids = _visibleEntries.map((entry) => entry.id).toSet();
    if (ids.isEmpty) return;
    try {
      final summaries = await reader.readSummaries(transactionIds: ids);
      if (!mounted || revision != _summaryRevision) return;
      setState(() => _relationshipSummaries = summaries.transactions);
    } catch (_) {
      if (!mounted || revision != _summaryRevision) return;
      setState(() {
        _relationshipSummaries = {};
        _summaryFailed = true;
      });
    }
  }

  Future<void> _filterTag(StableId? id) async {
    if (_filterBusy) return;
    setState(() => _filterBusy = true);
    try {
      final matches = id == null
          ? null
          : await widget.tagRepository!.recordsWithTag(
              id,
              TaggableType.accountEntry,
            );
      if (mounted) {
        setState(() {
          _tagFilter = id;
          _tagMatches = matches;
          _entryPage = 0;
        });
        _refreshRelationshipSummaries();
      }
    } catch (_) {
      if (mounted) _showMessage(PersianCopy.financePageFilterTagMessage);
    } finally {
      if (mounted) setState(() => _filterBusy = false);
    }
  }

  Future<void> _tagsChanged() async {
    await widget.onTagsChanged?.call();
    await _refresh();
    if (_loadError != null) throw StateError('Tag refresh failed');
  }

  Future<void> _editEntryTags(AccountEntry entry) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    builder: (context) => SingleChildScrollView(
      padding: EdgeInsetsDirectional.only(
        start: PlanActSpacing.page,
        end: PlanActSpacing.page,
        top: PlanActSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + PlanActSpacing.lg,
      ),
      child: RecordTagEditor(
        repository: widget.tagRepository!,
        recordId: entry.id.value,
        allowPrimaryReportTag:
            entry.type == AccountEntryType.income ||
            entry.type == AccountEntryType.expense,
        type: TaggableType.accountEntry,
        onChanged: _tagsChanged,
      ),
    ),
  );

  Future<void> _openFinanceRoute({
    bool manageAccounts = false,
    FinancialAccount? account,
    bool transactions = false,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FinancePage(
          repository: widget.repository,
          expectationRepository: widget.expectationRepository,
          summaryReader: widget.summaryReader,
          tagRepository: widget.tagRepository,
          onTagsChanged: widget.onTagsChanged,
          onDataChanged: widget.onDataChanged,
          onDetermineRelationship: widget.onDetermineRelationship,
          onOpenRelatedCommitments: widget.onOpenRelatedCommitments,
          showArchivedAccounts: widget.showArchivedAccounts,
          manageAccounts: manageAccounts,
          focusedRecordId: transactions ? null : account?.id.value,
          focusedKind: FinanceRecordKind.account,
          initialAccountFilter: transactions ? account?.id : null,
        ),
      ),
    );
    if (mounted) await _refresh();
  }

  Future<void> _openAccountTransactions(FinancialAccount account) =>
      _openFinanceRoute(account: account, transactions: true);

  Widget _buildAccountsEntry() {
    final count = _accounts
        .where(
          (account) =>
              widget.showArchivedAccounts ||
              account.status == FinancialAccountStatus.active,
        )
        .length;
    final l10n = planActL10n(context);
    return Card(
      child: ListTile(
        key: const ValueKey('finance-accounts-entry'),
        leading: const Icon(Icons.account_balance_wallet_outlined),
        title: Text(l10n.financeAccountsTitle),
        subtitle: Text(
          l10n.financeAccountsCount(PersianNumbers.format('$count')),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _openFinanceRoute(manageAccounts: true),
      ),
    );
  }

  Widget _buildAccountFilter() {
    final l10n = planActL10n(context);
    return DropdownButtonFormField<StableId>(
      key: ValueKey('finance-account-filter:${_accountFilter?.value}'),
      initialValue: _accountFilter,
      isExpanded: true,
      itemHeight: null,
      decoration: InputDecoration(labelText: l10n.financeAccountsFilter),
      hint: Text(l10n.financeAccountsAll),
      items: [
        DropdownMenuItem(value: null, child: Text(l10n.financeAccountsAll)),
        for (final account in _accounts)
          DropdownMenuItem(
            value: account.id,
            child: Text(
              [
                account.name,
                if (account.status == FinancialAccountStatus.archived)
                  l10n.financeAccountsArchived,
              ].join(' · '),
            ),
          ),
      ],
      onChanged: (id) {
        setState(() {
          _accountFilter = id;
          _entryPage = 0;
        });
        _refreshRelationshipSummaries();
      },
    );
  }

  Future<void> _editAccount(FinancialAccount account) =>
      _accountForm(account: account);

  Future<void> _addAccount() => _accountForm();

  Future<void> _accountForm({FinancialAccount? account}) async {
    final saved = await showAccountForm(context, _finance, account: account);
    if (saved != true || !mounted) return;
    _showMessage(
      account == null
          ? PersianCopy.financePageAccountFormMessage
          : PersianCopy.financePageAccountFormMessage2,
    );
    await _refresh();
    try {
      await widget.onDataChanged?.call();
    } catch (_) {
      if (mounted) {
        _showMessage(PersianCopy.financePageAccountFormMessage3);
      }
    }
  }

  Future<void> _addIncome() => _recordTransaction(income: true);

  Future<void> _recordTransaction({
    required bool income,
    Set<String> initialTags = const {},
    AccountEntry? original,
  }) async {
    var draftTags = {...initialTags};
    final moneyInput = PinnedMoneyInput(MoneyUnitScope.of(context));
    final amount = TextEditingController(
      text: original == null
          ? ''
          : moneyInput.inputText(
              original.amount.minorUnits,
              currency: original.amount.currency,
            ),
    );
    final note = TextEditingController(text: original?.note);
    FinancialAccount? account = original == null
        ? null
        : _accounts.where((a) => a.id == original.accountId).firstOrNull;
    final originalAccount = account;
    var occurredAt = original?.occurredAt.toLocal() ?? DateTime.now();
    String? formError;
    var saving = false;
    Future<void>? sheetRemoved;
    try {
      final result = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        isDismissible: false,
        enableDrag: true,
        showDragHandle: false,
        builder: (context) {
          sheetRemoved ??= ModalRoute.of(context)!.completed.then((_) {});
          return StatefulBuilder(
            builder: (context, setDialogState) => PopScope(
              canPop: !saving,
              child: PlanActFormSheet(
                title: original != null
                    ? planActL10n(context).financeCorrectAction
                    : income
                    ? PersianCopy.financePageResultTitle
                    : PersianCopy.financePageResultTitle2,
                primaryLabel: PersianCopy.financePageResultPrimaryLabel,
                isLoading: saving,
                onPrimary: () async {
                  if (saving) return;
                  final selectedAccount = account;
                  if (selectedAccount == null) {
                    setDialogState(
                      () => formError = PersianCopy.financePageResultOnPrimary,
                    );
                    return;
                  }
                  final value = moneyInput.parse(
                    amount.text,
                    currency: account?.currency ?? CurrencyCodes.irr,
                  );
                  if (value == null || value <= 0) {
                    setDialogState(
                      () => formError = PersianCopy.financePageResultOnPrimary2,
                    );
                    return;
                  }
                  setDialogState(() {
                    saving = true;
                    formError = null;
                  });
                  try {
                    if (original != null) {
                      final noteOnly = original.hasSameFinancialDetails(
                        accountId: selectedAccount.id,
                        type: income
                            ? AccountEntryType.income
                            : AccountEntryType.expense,
                        amount: Money(
                          minorUnits: value,
                          currency: selectedAccount.currency,
                        ),
                        occurredAt: occurredAt,
                        category: original.category,
                      );
                      if ((!noteOnly &&
                              !await confirmRecordedAction(
                                context,
                                '${planActL10n(context).financeCorrectAccountEffects(originalAccount?.name ?? original.accountId.value, PersianMoneyText.money(-original.signedAmount, unit: moneyInput.unit, isolateNumber: true), selectedAccount.name, PersianMoneyText.amount(income ? value : -value, selectedAccount.currency, unit: moneyInput.unit, isolateNumber: true))}\n\n${planActL10n(context).financeCorrectMessage}',
                              )) ||
                          !context.mounted) {
                        if (context.mounted) {
                          setDialogState(() => saving = false);
                        }
                        return;
                      }
                      await _finance.correctEntry(
                        original: original,
                        account: selectedAccount,
                        type: income
                            ? AccountEntryType.income
                            : AccountEntryType.expense,
                        amount: Money(
                          minorUnits: value,
                          currency: selectedAccount.currency,
                        ),
                        occurredAt: occurredAt,
                        note: note.text.trim().isEmpty
                            ? null
                            : note.text.trim(),
                        category: original.category,
                      );
                    } else {
                      await _finance.record(
                        account: selectedAccount,
                        type: income
                            ? AccountEntryType.income
                            : AccountEntryType.expense,
                        amount: Money(
                          minorUnits: value,
                          currency: selectedAccount.currency,
                        ),
                        occurredAt: occurredAt,
                        note: note.text.trim().isEmpty
                            ? null
                            : note.text.trim(),
                        category: income
                            ? PersianCopy.financePageResultCategory
                            : PersianCopy.commonGeneral,
                        tags: draftTags,
                      );
                    }
                    if (context.mounted) {
                      setDialogState(() => saving = false);
                      Navigator.pop(context, true);
                    }
                  } catch (error) {
                    _logger.error(
                      'Finance transaction creation failed',
                      fields: {'errorType': error.runtimeType.toString()},
                    );
                    if (context.mounted) {
                      setDialogState(() {
                        saving = false;
                        formError = PersianCopy.financePageResultOnPrimary3;
                      });
                    }
                  }
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FinancialAccountPicker(
                      repository: widget.repository,
                      initialAccount: originalAccount,
                      currency: original?.amount.currency,
                      enabled: !saving,
                      onChanged: (value) =>
                          setDialogState(() => account = value),
                      onCreateAccount: () => openFinancialAccountCreation(
                        context,
                        widget.repository,
                      ),
                    ),
                    TextField(
                      controller: amount,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      inputFormatters: const [
                        MoneyInputFormatter(decimal: true),
                      ],
                      decoration: InputDecoration(
                        labelText: PersianCopy.financePageResultLabelText(
                          (moneyInput.label(
                            account?.currency ?? CurrencyCodes.irr,
                          )).toString(),
                        ),
                      ),
                    ),
                    const SizedBox(height: PlanActSpacing.sm),
                    TextField(
                      controller: note,
                      decoration: InputDecoration(
                        labelText: income
                            ? PersianCopy.financePageResultLabelText2
                            : PersianCopy.financePageResultLabelText3,
                      ),
                    ),
                    if (original == null) ...[
                      const SizedBox(height: PlanActSpacing.sm),
                      DraftTagPicker(
                        repository: widget.tagRepository,
                        selected: draftTags,
                        enabled: !saving,
                        onChanged: (tags) =>
                            setDialogState(() => draftTags = tags),
                      ),
                    ],
                    const SizedBox(height: PlanActSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final selected = await showDialog<DateTime>(
                                context: context,
                                builder: (_) => PlanActJalaliDatePicker(
                                  initialDate: occurredAt,
                                ),
                              );
                              if (selected == null) return;
                              setDialogState(() {
                                occurredAt = DateTime(
                                  selected.year,
                                  selected.month,
                                  selected.day,
                                  occurredAt.hour,
                                  occurredAt.minute,
                                );
                              });
                            },
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text(
                              PersianDateFormatter.date(
                                JalaliDate.fromDateTime(occurredAt),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final selected = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.fromDateTime(occurredAt),
                              );
                              if (selected == null) return;
                              setDialogState(() {
                                occurredAt = DateTime(
                                  occurredAt.year,
                                  occurredAt.month,
                                  occurredAt.day,
                                  selected.hour,
                                  selected.minute,
                                );
                              });
                            },
                            icon: const Icon(Icons.schedule_outlined),
                            label: Text(
                              PersianNumbers.format(
                                '${occurredAt.hour.toString().padLeft(2, '0')}:${occurredAt.minute.toString().padLeft(2, '0')}',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (formError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            formError!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
      if (result == true) {
        try {
          await _refresh();
          await widget.onDataChanged?.call();
        } catch (_) {
          if (mounted) _showMessage(planActL10n(context).undoRefreshPending);
          return;
        }
        if (mounted && _loadError == null) {
          _showMessage(PersianCopy.financePageRecordTransactionMessage);
        }
      }
    } catch (error) {
      _logger.error(
        'Finance transaction creation failed',
        fields: {'errorType': error.runtimeType.toString()},
      );
      if (mounted) {
        _showMessage(PersianCopy.financePageRecordTransactionMessage2);
      }
    } finally {
      if (sheetRemoved != null) await sheetRemoved;
      amount.dispose();
      note.dispose();
    }
  }

  Future<void> _voidEntry(AccountEntry entry) async {
    if (!_pendingEntries.add(entry.id)) return;
    setState(() {});
    try {
      await _confirmVoidEntry(entry);
    } finally {
      if (mounted) setState(() => _pendingEntries.remove(entry.id));
    }
  }

  Future<void> _confirmVoidEntry(AccountEntry entry) async {
    final account = _accounts
        .where((item) => item.id == entry.accountId)
        .firstOrNull;
    if (account == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(PersianCopy.financePageConfirmedTitle),
        content: Text(
          entry.transferGroupId == null
              ? PersianCopy.financePageConfirmedContent
              : planActL10n(context).financeCancelTransferMessage,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(PersianCopy.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(PersianCopy.financePageConfirmedActions),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _finance.voidEntry(original: entry, account: account);
    } catch (_) {
      if (mounted) _showMessage(PersianCopy.financePageVoidEntryMessage2);
      return;
    }
    try {
      await _refresh();
      await widget.onDataChanged?.call();
      if (mounted) _showMessage(PersianCopy.financePageVoidEntryMessage);
    } catch (_) {
      if (mounted) _showMessage(planActL10n(context).undoRefreshPending);
    }
  }

  void _showMessage(String message) {
    showRecordedActionFeedback(context, message);
  }

  String _money(Money money) => PersianMoneyText.money(
    money,
    unit: MoneyUnitScope.of(context),
    isolateNumber: true,
  );

  Future<void> _reorderAccounts() async {
    final ordered = List<FinancialAccount>.from(_accounts);
    final result = await showModalBottomSheet<List<FinancialAccount>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _AccountReorderSheet(accounts: ordered),
    );
    if (!mounted || result == null) return;
    try {
      await _finance.reorderAccounts(
        result.map((account) => account.id).toList(),
      );
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(planActL10n(context).financePageReorderAccountsDone),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(planActL10n(context).financePageReorderAccountsError),
          ),
        );
      }
    }
  }

  List<AccountEntry> get _filteredEntries {
    final byId = {for (final e in _entries) e.id.value: e};
    AccountEntry classification(AccountEntry e) =>
        e.type == AccountEntryType.reversal ? byId[e.referenceId] ?? e : e;
    final period = _periodYear == null
        ? null
        : FinancePeriod(year: _periodYear!, month: _periodMonth);
    final entries =
        _entries
            .where(
              (entry) =>
                  widget.focusedRecordId != null ||
                  showInFinanceTransactionList(
                    entry,
                    showCorrectionHistory:
                        widget.showTransactionCorrectionHistory,
                  ),
            )
            .where(
              (entry) => period == null || period.contains(entry.occurredAt),
            )
            .where(
              (entry) =>
                  _accountFilter == null || entry.accountId == _accountFilter,
            )
            .where(
              (entry) =>
                  _tagMatches == null || _tagMatches!.contains(entry.id.value),
            )
            .where(
              (entry) =>
                  _typeFilter == null ||
                  classification(entry).type == _typeFilter,
            )
            .toList()
          ..sort((a, b) {
            final byTime = b.occurredAt.compareTo(a.occurredAt);
            return byTime != 0 ? byTime : b.id.value.compareTo(a.id.value);
          });
    return groupFinanceTransfers(
      entries,
      _entries,
      focused: widget.focusedRecordId != null,
    );
  }

  Iterable<AccountEntry> get _visibleEntries {
    final filteredEntries = _filteredEntries;
    if (widget.focusedRecordId != null) {
      return filteredEntries.where(
        (entry) =>
            widget.focusedKind == FinanceRecordKind.entry &&
            entry.id.value == widget.focusedRecordId,
      );
    }
    final lastPage = filteredEntries.isEmpty
        ? 0
        : (filteredEntries.length - 1) ~/ _entriesPerPage;
    final page = _entryPage.clamp(0, lastPage);
    return filteredEntries.skip(page * _entriesPerPage).take(_entriesPerPage);
  }

  void _changeEntryPage(int page) {
    setState(() => _entryPage = page);
    _refreshRelationshipSummaries();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _transactionsKey.currentContext;
      if (mounted && target != null) {
        Scrollable.ensureVisible(target);
      }
    });
  }

  Widget _buildPagination(int count, int page) {
    final pages = (count + _entriesPerPage - 1) ~/ _entriesPerPage;
    final start = page * _entriesPerPage + 1;
    final end = ((page + 1) * _entriesPerPage).clamp(0, count);
    final l10n = planActL10n(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: PlanActSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.financeTransactionPageRange(
                PersianNumbers.format('$start'),
                PersianNumbers.format('$end'),
                PersianNumbers.format('$count'),
                PersianNumbers.format('${page + 1}'),
                PersianNumbers.format('$pages'),
              ),
            ),
          ),
          Wrap(
            spacing: PlanActSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: page == 0 ? null : () => _changeEntryPage(page - 1),
                icon: const Icon(Icons.arrow_back),
                label: Text(l10n.commonPreviousPage),
              ),
              OutlinedButton.icon(
                onPressed: page + 1 >= pages
                    ? null
                    : () => _changeEntryPage(page + 1),
                icon: const Icon(Icons.arrow_forward),
                label: Text(l10n.commonNextPage),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(List<AccountEntry> filteredEntries) {
    final selectedAccount = _accounts
        .where((account) => account.id == _accountFilter)
        .firstOrNull;
    final currency =
        selectedAccount?.currency ??
        (_accounts.isEmpty ? CurrencyCodes.irr : _accounts.first.currency);
    final summary = cashFlowSummary(
      filteredEntries.where((entry) => entry.amount.currency == currency),
      currency,
      sourceEntries: _entries,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              PersianCopy.financePageBuildSummaryChildren,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              PersianCopy.financePageBuildSummaryChildren2(
                (PersianMoneyText.amount(
                  summary.incoming,
                  currency,
                  unit: MoneyUnitScope.of(context),
                )).toString(),
              ),
            ),
            Text(
              PersianCopy.financePageBuildSummaryChildren3(
                (PersianMoneyText.amount(
                  summary.outgoing,
                  currency,
                  unit: MoneyUnitScope.of(context),
                )).toString(),
              ),
            ),
            Text(
              PersianCopy.financePageBuildSummaryChildren4(
                (PersianMoneyText.amount(
                  summary.net,
                  currency,
                  unit: MoneyUnitScope.of(context),
                )).toString(),
              ),
            ),
            const SizedBox(height: 8),
            const Text(PersianCopy.financePageBuildSummaryChildren5),
            if (_accounts.any((account) => account.currency != currency))
              const Text(PersianCopy.financePageBuildSummaryChildren6),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButton<AccountEntryType?>(
          isExpanded: true,
          itemHeight: null,
          value: _typeFilter,
          hint: const Text(PersianCopy.financePageBuildFiltersHint),
          items: const [
            DropdownMenuItem(
              value: null,
              child: Text(PersianCopy.financePageBuildFiltersItems),
            ),
            DropdownMenuItem(
              value: AccountEntryType.income,
              child: Text(PersianCopy.financePageBuildFiltersItems2),
            ),
            DropdownMenuItem(
              value: AccountEntryType.expense,
              child: Text(PersianCopy.financePageBuildFiltersItems3),
            ),
          ],
          onChanged: (value) {
            setState(() {
              _typeFilter = value;
              _entryPage = 0;
            });
            _refreshRelationshipSummaries();
          },
        ),
      ],
    );
  }

  Widget _buildPeriodFilter() {
    final l10n = planActL10n(context);
    final years = financePeriodYears(
      _entries.map((entry) => entry.occurredAt),
      selectedYear: _periodYear,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<int?>(
          key: ValueKey('finance-period-year:${_periodYear ?? 'all'}'),
          initialValue: _periodYear,
          isExpanded: true,
          itemHeight: null,
          decoration: InputDecoration(labelText: l10n.financePeriodYearLabel),
          items: [
            DropdownMenuItem(
              value: null,
              child: Text(l10n.financePeriodAllYears),
            ),
            for (final year in years)
              DropdownMenuItem(
                value: year,
                child: Text(PersianNumbers.format('$year')),
              ),
          ],
          onChanged: (year) {
            setState(() {
              _periodYear = year;
              if (year == null) _periodMonth = null;
              _entryPage = 0;
            });
            _refreshRelationshipSummaries();
          },
        ),
        const SizedBox(height: PlanActSpacing.md),
        DropdownButtonFormField<int?>(
          key: ValueKey('finance-period-month:${_periodMonth ?? 'all'}'),
          initialValue: _periodMonth,
          isExpanded: true,
          itemHeight: null,
          decoration: InputDecoration(labelText: l10n.financePeriodMonthLabel),
          items: [
            DropdownMenuItem(
              value: null,
              child: Text(l10n.financePeriodAllMonths),
            ),
            for (var month = 1; month <= 12; month++)
              DropdownMenuItem(
                value: month,
                child: Text(PersianDateFormatter.monthNames[month - 1]),
              ),
          ],
          onChanged: _periodYear == null
              ? null
              : (month) {
                  setState(() {
                    _periodMonth = month;
                    _entryPage = 0;
                  });
                  _refreshRelationshipSummaries();
                },
        ),
      ],
    );
  }

  bool get _hasActiveFilters =>
      _accountFilter != null ||
      _typeFilter != null ||
      _tagFilter != null ||
      _periodYear != null;

  void _clearFilters() {
    setState(() {
      _accountFilter = null;
      _typeFilter = null;
      _tagFilter = null;
      _tagMatches = null;
      _periodYear = null;
      _periodMonth = null;
      _entryPage = 0;
    });
    _refreshRelationshipSummaries();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    final filteredEntries = _filteredEntries;
    final lastPage = filteredEntries.isEmpty
        ? 0
        : (filteredEntries.length - 1) ~/ _entriesPerPage;
    final page = _entryPage.clamp(0, lastPage);
    final visibleEntries = _visibleEntries;
    return PopScope(
      canPop:
          widget.focusedRecordId == null ||
          (_pendingEntries.isEmpty && _pendingAccounts.isEmpty),
      child: Scaffold(
        appBar: widget.embedded
            ? null
            : AppBar(
                title: Text(
                  widget.manageAccounts
                      ? planActL10n(context).financeAccountsTitle
                      : planActL10n(context).navigationFinance,
                ),
              ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : !_hasLoaded
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _loadError ??
                          planActL10n(context).financePageBuildChildren,
                    ),
                    TextButton(
                      onPressed: _refresh,
                      child: Text(planActL10n(context).commonRetry),
                    ),
                  ],
                ),
              )
            : RefreshIndicator(
                onRefresh: _refresh,
                child: widget.manageAccounts
                    ? AccountsManagementView(
                        accounts: _accounts,
                        loadError: _loadError,
                        onRetry: _refresh,
                        showArchivedInitially: widget.showArchivedAccounts,
                        accountBuilder: (context, account) =>
                            _buildAccountCard(account),
                        onCreate: _addAccount,
                        onReorder: _accounts.length < 2
                            ? null
                            : _reorderAccounts,
                      )
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          PlanActSpacing.page,
                          PlanActSpacing.lg,
                          PlanActSpacing.page,
                          PlanActSpacing.lg + widget.bottomContentPadding,
                        ),
                        children: [
                          if (_loadError != null)
                            Card(
                              child: ListTile(
                                leading: const Icon(
                                  Icons.warning_amber_outlined,
                                ),
                                title: Text(
                                  planActL10n(context).financePageBuildTitle2,
                                ),
                                subtitle: Text(_loadError!),
                                trailing: TextButton(
                                  onPressed: _refresh,
                                  child: Text(planActL10n(context).commonRetry),
                                ),
                              ),
                            ),
                          if (widget.focusedRecordId == null) ...[
                            _buildAccountsEntry(),
                            const SizedBox(height: PlanActSpacing.lg),
                            _buildSummary(filteredEntries),
                            const SizedBox(height: PlanActSpacing.lg),
                            _buildAccountFilter(),
                            const SizedBox(height: PlanActSpacing.lg),
                            _buildPeriodFilter(),
                            const SizedBox(height: PlanActSpacing.lg),
                            _buildFilters(),
                            if (widget.tagRepository != null) ...[
                              if (_filterBusy) const LinearProgressIndicator(),
                              TagFilter(
                                tags: _tags,
                                selected: _tagFilter,
                                enabled: !_filterBusy,
                                onChanged: _filterTag,
                              ),
                              TextButton(
                                onPressed: () => showTagManager(
                                  context,
                                  repository: widget.tagRepository!,
                                  onChanged: _tagsChanged,
                                ),
                                child: Text(
                                  planActL10n(context)
                                      .tagControlsContentChildren,
                                ),
                              ),
                            ],
                            if (_hasActiveFilters)
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: TextButton.icon(
                                  key: const ValueKey('finance-clear-filters'),
                                  onPressed: _filterBusy ? null : _clearFilters,
                                  icon: const Icon(Icons.filter_alt_off),
                                  label: Text(l10n.financeClearFilters),
                                ),
                              ),
                            const SizedBox(height: PlanActSpacing.lg),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton.icon(
                                onPressed: _addIncome,
                                icon: const Icon(Icons.add_circle_outline),
                                label: Text(
                                  planActL10n(context).financePageBuildTooltip,
                                ),
                              ),
                            ),
                          ],
                          if (_accounts.isEmpty)
                            Card(
                              child: ListTile(
                                title: Text(
                                  planActL10n(context).financePageBuildTitle3,
                                ),
                              ),
                            ),
                          for (final account in _accounts.where(
                            (a) =>
                                widget.focusedRecordId != null &&
                                widget.focusedKind ==
                                    FinanceRecordKind.account &&
                                a.id.value == widget.focusedRecordId,
                          ))
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: PlanActSpacing.md,
                              ),
                              child: _buildAccountCard(account),
                            ),
                          const SizedBox(height: PlanActSpacing.lg),
                          Column(
                            key: _transactionsKey,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_summaryFailed) ...[
                                PlanActStateMessage(
                                  message: planActL10n(context)
                                      .relatedFinanceLoadError,
                                  isError: true,
                                  action: TextButton(
                                    onPressed: _refreshRelationshipSummaries,
                                    child: Text(
                                      planActL10n(context).commonRetry,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: PlanActSpacing.lg),
                              ],
                              if (widget.focusedRecordId == null)
                                Text(
                                  planActL10n(context)
                                      .financePageBuildChildren3,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              if (widget.focusedRecordId == null &&
                                  filteredEntries.isNotEmpty)
                                _buildPagination(filteredEntries.length, page),
                              if ((widget.focusedRecordId == null &&
                                      filteredEntries.isEmpty) ||
                                  (widget.focusedRecordId != null &&
                                      (widget.focusedKind ==
                                              FinanceRecordKind.account
                                          ? !_accounts.any(
                                              (a) =>
                                                  a.id.value ==
                                                  widget.focusedRecordId,
                                            )
                                          : !_entries.any(
                                              (e) =>
                                                  e.id.value ==
                                                  widget.focusedRecordId,
                                            ))))
                                Card(
                                  child: ListTile(
                                    title: Text(
                                      _periodYear == null
                                          ? planActL10n(context)
                                                .financePageBuildTitle4
                                          : planActL10n(context)
                                                .financePeriodEmptyMessage,
                                    ),
                                  ),
                                ),
                              for (final entry in visibleEntries)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: PlanActSpacing.lg,
                                  ),
                                  child: TransactionCard(
                                    key: ValueKey(
                                      'finance-transaction:${entry.id.value}',
                                    ),
                                    entry: entry,
                                    relationshipSummary:
                                        _relationshipSummaries[entry.id],
                                    label:
                                        financeTransferAccounts(
                                              entry,
                                              _entries,
                                              _accounts,
                                            ) ==
                                            null
                                        ? transactionLabel(entry)
                                        : planActL10n(context).smsTransferTitle,
                                    amount: _money(entry.amount),
                                    operations: _entryOperations(entry),
                                    children: [
                                      DefaultTextStyle.merge(
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              [
                                                PersianDateFormatter.date(
                                                  JalaliDate.fromDateTime(
                                                    entry.occurredAt.toLocal(),
                                                  ),
                                                ),
                                                PersianNumbers.format(
                                                  '${entry.occurredAt.toLocal().hour.toString().padLeft(2, '0')}:${entry.occurredAt.toLocal().minute.toString().padLeft(2, '0')}',
                                                ),
                                              ].join(' · '),
                                            ),
                                            const SizedBox(
                                              height: PlanActSpacing.sm,
                                            ),
                                            Text(
                                              [
                                                if (entry.category != null)
                                                  entry.category!,
                                                entry.note ??
                                                    planActL10n(
                                                      context,
                                                    ).financePageBuildChildren4,
                                              ].join(' · '),
                                            ),
                                            const SizedBox(
                                              height: PlanActSpacing.sm,
                                            ),
                                            if (financeTransferAccounts(
                                                  entry,
                                                  _entries,
                                                  _accounts,
                                                )
                                                case final pair?)
                                              Text(
                                                '${planActL10n(context).smsTransferFrom}: ${pair.$1?.name ?? planActL10n(context).commonUnknown} · ${planActL10n(context).smsTransferTo}: ${pair.$2?.name ?? planActL10n(context).commonUnknown}',
                                              )
                                            else
                                              _buildEntryAccountIdentity(entry),
                                            const SizedBox(
                                              height: PlanActSpacing.sm,
                                            ),
                                            TagLabels(
                                              labels: _tags
                                                  .where(
                                                    (tag) =>
                                                        _entryTags[entry
                                                                .id
                                                                .value]
                                                            ?.contains(
                                                              tag.id,
                                                            ) ??
                                                        false,
                                                  )
                                                  .map((tag) => tag.label),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (widget.focusedRecordId == null &&
                                  filteredEntries.length > _entriesPerPage)
                                _buildPagination(filteredEntries.length, page),
                            ],
                          ),
                        ],
                      ),
              ),
      ),
    );
  }

  Widget _buildAccountCard(FinancialAccount account) => AccountInformationCard(
    key: ValueKey(account.id),
    account: account,
    balance: rebuildBalance(account, _entries),
    bankBalance: _bankBalances[account.id.value] == null
        ? null
        : BankBalancePanel(
            snapshot: _bankBalances[account.id.value]!,
            repository: widget.repository as BankBalanceRepository,
            enabled: account.status == FinancialAccountStatus.active,
            onChanged: () async {
              await _refresh();
              widget.onDataChanged?.call();
            },
          ),
    operations: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: planActL10n(context).financeAccountTransactions,
          onPressed: () => _openAccountTransactions(account),
          icon: const Icon(Icons.receipt_long_outlined),
        ),
        IconButton(
          tooltip: planActL10n(context).accountFormSheetBuildTitle2,
          onPressed: _pendingAccounts.contains(account.id)
              ? null
              : () => _editAccount(account),
          icon: const Icon(Icons.edit_outlined),
        ),
        PopupMenuButton<String>(
          key: ValueKey('account-menu:${account.id.value}'),
          tooltip: account.status == FinancialAccountStatus.active
              ? planActL10n(context).financeArchivedAccountAction
              : planActL10n(context).financeRestoreAccountAction,
          enabled: !_pendingAccounts.contains(account.id),
          onSelected: (action) {
            if (action == 'delete') {
              _deleteAccount(account);
            } else {
              _changeAccountStatus(account);
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'status',
              child: Text(
                account.status == FinancialAccountStatus.active
                    ? planActL10n(context).financeArchivedAccountAction
                    : planActL10n(context).financeRestoreAccountAction,
              ),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Text(planActL10n(context).financeDeleteAccountAction),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _buildEntryAccountIdentity(AccountEntry entry) {
    final account = _accounts.where((a) => a.id == entry.accountId).firstOrNull;
    if (account == null) {
      return Text(planActL10n(context).financeTransactionAccountUnavailable);
    }
    return Row(
      key: ValueKey('transaction-account:${entry.id.value}'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        TransactionAccountIcon(account: account),
        const SizedBox(width: PlanActSpacing.sm),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: PlanActSpacing.sm,
            runSpacing: PlanActSpacing.xs,
            children: [
              Text(account.name),
              Text(
                [
                  accountTypeLabel(account.type),
                  if (account.bank != null)
                    iranianBankLabel(context, account.bank!),
                  if (account.status == FinancialAccountStatus.archived)
                    planActL10n(context).financeAccountsArchived,
                ].join(' · '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _entryOperations(AccountEntry entry) => PopupMenuButton<String>(
    key: ValueKey('entry-menu:${entry.id.value}'),
    enabled:
        !_pendingEntries.contains(entry.id) &&
        (widget.tagRepository != null ||
            _hasRelatedCommitments(entry) ||
            (widget.onDetermineRelationship != null &&
                (entry.type == AccountEntryType.income ||
                    entry.type == AccountEntryType.expense)) ||
            (!_isReversed(entry) && entry.type != AccountEntryType.reversal)),
    tooltip: PersianCopy.financePageEntryOperationsTooltip,
    onSelected: (value) async {
      if (value == 'void') _voidEntry(entry);
      if (value == 'correct') {
        _recordTransaction(
          income: entry.type == AccountEntryType.income,
          original: entry,
        );
      }
      if (value == 'tags') _editEntryTags(entry);
      if (value == 'related-commitments') {
        await widget.onOpenRelatedCommitments?.call(entry.id);
        if (mounted) await _refresh();
      }
      if (value == 'relationship') {
        await widget.onDetermineRelationship?.call(entry.id);
        if (mounted) await _refresh();
      }
    },
    itemBuilder: (context) => [
      if (_hasRelatedCommitments(entry))
        PopupMenuItem(
          value: 'related-commitments',
          child: Text(planActL10n(context).relatedCommitmentsTitle),
        ),
      if (widget.onDetermineRelationship != null &&
          (entry.type == AccountEntryType.income ||
              entry.type == AccountEntryType.expense))
        PopupMenuItem(
          value: 'relationship',
          child: Text(
            _isReversed(entry)
                ? planActL10n(context).relatedFinanceTitle
                : PersianCopy.financePageEntryOperationsItemBuilder,
          ),
        ),
      if (widget.tagRepository != null)
        const PopupMenuItem(
          value: 'tags',
          child: Text(PersianCopy.financePageEntryOperationsItemBuilder2),
        ),
      if (!_isReversed(entry) &&
          entry.type != AccountEntryType.reversal &&
          {
            AccountEntryType.income,
            AccountEntryType.expense,
          }.contains(entry.type) &&
          entry.transferGroupId == null)
        PopupMenuItem(
          value: 'correct',
          child: Text(planActL10n(context).financeCorrectAction),
        ),
      if (!_isReversed(entry) && entry.type != AccountEntryType.reversal)
        PopupMenuItem(
          value: 'void',
          child: Text(PersianCopy.financePageConfirmedTitle),
        ),
    ],
  );

  bool _hasRelatedCommitments(AccountEntry entry) =>
      widget.onOpenRelatedCommitments != null &&
      _relationshipSummaries[entry.id] != null &&
      _relationshipSummaries[entry.id]!.kind != FinancialRelationshipKind.none;

  bool _isReversed(AccountEntry entry) => _entries.any(
    (e) =>
        e.type == AccountEntryType.reversal && e.referenceId == entry.id.value,
  );

  Future<void> _changeAccountStatus(FinancialAccount account) async {
    if (!_pendingAccounts.add(account.id)) return;
    setState(() {});
    try {
      if (!await confirmRecordedAction(
            context,
            account.status == FinancialAccountStatus.active
                ? planActL10n(context).financeArchiveAccountMessage
                : planActL10n(context).undoConfirmMessage,
          ) ||
          !mounted) {
        return;
      }
      try {
        if (account.status == FinancialAccountStatus.active) {
          await _finance.archive(account);
        } else {
          await _finance.restore(account);
        }
      } catch (_) {
        if (mounted) _showMessage(planActL10n(context).undoConflict);
        return;
      }
      await _refresh();
      try {
        await widget.onDataChanged?.call();
      } catch (_) {
        if (mounted) _showMessage(planActL10n(context).undoRefreshPending);
        return;
      }
      final repo = widget.repository;
      final token = repo is AccountStatusUndoRepository
          ? await (repo as AccountStatusUndoRepository).accountStatusUndo(
              account.id,
            )
          : null;
      if (mounted) {
        showRecordedActionFeedback(
          context,
          planActL10n(context).undoStateSaved,
          onUndo: token == null
              ? null
              : () => _undoAccountStatus(account.id, token),
        );
      }
    } finally {
      if (mounted) setState(() => _pendingAccounts.remove(account.id));
    }
  }

  Future<void> _deleteAccount(FinancialAccount account) async {
    if (!_pendingAccounts.add(account.id)) return;
    setState(() {});
    try {
      if (!await confirmRecordedAction(
            context,
            planActL10n(context).financeDeleteAccountMessage,
          ) ||
          !mounted) {
        return;
      }
      try {
        await _finance.deleteAccount(account.id);
      } catch (_) {
        if (mounted) {
          _showMessage(planActL10n(context).financeDeleteAccountFailed);
        }
        return;
      }
      await _refresh();
      try {
        await widget.onDataChanged?.call();
      } catch (_) {
        if (mounted) {
          _showMessage(planActL10n(context).undoRefreshPending);
        }
        return;
      }
      if (mounted) {
        _showMessage(planActL10n(context).financeDeleteAccountSuccess);
      }
    } finally {
      if (mounted) setState(() => _pendingAccounts.remove(account.id));
    }
  }

  Future<void> _undoAccountStatus(StableId id, UndoToken token) async {
    final repository = widget.repository;
    if (repository is! AccountStatusUndoRepository ||
        !_pendingAccounts.add(id)) {
      return;
    }
    setState(() {});
    try {
      if (!await confirmRecordedAction(
            context,
            planActL10n(context).undoConfirmMessage,
          ) ||
          !mounted) {
        return;
      }
      try {
        await (repository as AccountStatusUndoRepository).undoAccountStatus(
          id,
          token,
        );
      } catch (_) {
        if (mounted) _showMessage(planActL10n(context).undoConflict);
        return;
      }
      await _refresh();
      try {
        await widget.onDataChanged?.call();
      } catch (_) {
        if (mounted) _showMessage(planActL10n(context).undoRefreshPending);
        return;
      }
      if (mounted) _showMessage(planActL10n(context).undoSuccess);
    } finally {
      if (mounted) setState(() => _pendingAccounts.remove(id));
    }
  }
}

class _AccountReorderSheet extends StatefulWidget {
  const _AccountReorderSheet({required this.accounts});

  final List<FinancialAccount> accounts;

  @override
  State<_AccountReorderSheet> createState() => _AccountReorderSheetState();
}

class _AccountReorderSheetState extends State<_AccountReorderSheet> {
  late final List<FinancialAccount> _accounts = List.of(widget.accounts);

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(PlanActSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            planActL10n(context).financePageReorderAccounts,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: PlanActSpacing.md),
          Flexible(
            child: ReorderableListView.builder(
              shrinkWrap: true,
              itemCount: _accounts.length,
              onReorderItem: (oldIndex, newIndex) {
                setState(() {
                  final account = _accounts.removeAt(oldIndex);
                  _accounts.insert(newIndex, account);
                });
              },
              itemBuilder: (context, index) {
                final account = _accounts[index];
                return ListTile(
                  key: ValueKey(account.id),
                  leading: const Icon(Icons.drag_handle),
                  title: Text(account.name),
                  subtitle: Text(account.bank?.label ?? account.currency),
                );
              },
            ),
          ),
          const SizedBox(height: PlanActSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(planActL10n(context).commonCancel),
              ),
              const SizedBox(width: PlanActSpacing.sm),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(_accounts),
                child: Text(planActL10n(context).commonSave),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
