import 'dart:async';

import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/presentation/financial_relationship_badge.dart';

import 'package:flutter/material.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/app/theme/commitment_identity_palette.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/presentation/persian_money_text.dart';
import 'package:planact/core/presentation/planact_state_message.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/commitments/presentation/commitment_identity_marker.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/presentation/account_information_card.dart';
import 'package:planact/features/finance/presentation/transaction_direction.dart';
import 'package:planact/features/notes/domain/calendar_note.dart';
import 'package:planact/features/search/application/search_reader.dart';
import 'package:planact/features/search/domain/search.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_widgets.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    required this.reader,
    required this.onOpenCommitment,
    required this.onOpenNote,
    this.onOpenFinancial,
    this.onOpenOccasion,
    this.onDeleteOccasion,
    this.refreshListenable,
    this.summaryReader,
  });
  final Future<void> Function(PersonalOccasion)? onOpenOccasion;
  final Future<void> Function(PersonalOccasion)? onDeleteOccasion;
  final SearchReader reader;
  final FinancialRelationshipSummaryReader? summaryReader;
  final Future<void> Function(Commitment) onOpenCommitment;
  final Future<void> Function(CalendarNote) onOpenNote;
  final Future<void> Function(SearchTarget target)? onOpenFinancial;

  /// Invalidates the transient snapshot after commands outside result opening,
  /// such as the shell's delayed snackbar Undo.
  final Listenable? refreshListenable;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  List<SearchDocument> _documents = const [];
  List<SearchDocument> _results = const [];
  SearchKind? _kind;
  bool _loading = true;
  bool _failed = false;
  bool _openFailed = false;
  bool _opening = false;
  int _readRevision = 0;
  FinancialRelationshipSummaries? _summaries;
  bool _summaryFailed = false;

  @override
  void initState() {
    super.initState();
    widget.refreshListenable?.addListener(_refreshIfIdle);
    _load();
  }

  @override
  void didUpdateWidget(SearchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reader != widget.reader ||
        oldWidget.summaryReader != widget.summaryReader) {
      unawaited(_load());
    }
    if (oldWidget.refreshListenable != widget.refreshListenable) {
      oldWidget.refreshListenable?.removeListener(_refreshIfIdle);
      widget.refreshListenable?.addListener(_refreshIfIdle);
    }
  }

  void _refreshIfIdle() {
    // An open result already reloads on return, after its command completes.
    if (!_opening) unawaited(_load());
  }

  @override
  void dispose() {
    widget.refreshListenable?.removeListener(_refreshIfIdle);
    _readRevision++;
    _debounce?.cancel();
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final revision = ++_readRevision;
    setState(() {
      _loading = true;
      _summaries = null;
      _summaryFailed = false;
      _failed = false;
      _openFailed = false;
    });
    try {
      final documents = await widget.reader.read();
      if (!mounted || revision != _readRevision) return;
      setState(() {
        _documents = documents;
        _results = searchDocuments(documents, _query.text, kind: _kind);
        _loading = false;
      });
      final reader = widget.summaryReader;
      if (reader != null) {
        final commitmentIds = <StableId>{};
        final transactionIds = <StableId>{};
        for (final document in documents) {
          switch (document.target) {
            case CommitmentSearchTarget(:final value):
              commitmentIds.add(value.id);
            case TransactionSearchTarget(:final value):
              transactionIds.add(value.id);
            case NoteSearchTarget() ||
                AccountSearchTarget() ||
                OccasionSearchTarget():
              break;
          }
        }
        if (commitmentIds.isNotEmpty || transactionIds.isNotEmpty) {
          try {
            final summaries = await reader.readSummaries(
              commitmentIds: commitmentIds,
              transactionIds: transactionIds,
            );
            if (!mounted || revision != _readRevision) return;
            setState(() => _summaries = summaries);
          } catch (_) {
            if (!mounted || revision != _readRevision) return;
            setState(() {
              _summaries = null;
              _summaryFailed = true;
            });
          }
        }
      }
    } catch (_) {
      if (!mounted || revision != _readRevision) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _search({bool resetScroll = true}) {
    _debounce?.cancel();
    setState(() {
      _results = searchDocuments(_documents, _query.text, kind: _kind);
      _openFailed = false;
    });
    if (resetScroll && _scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _open(
    SearchDocument document, {
    bool deleteOccasion = false,
  }) async {
    if (_opening) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _opening = true;
      _openFailed = false;
    });
    try {
      switch (document.target) {
        case OccasionSearchTarget(:final value):
          final action = deleteOccasion
              ? widget.onDeleteOccasion
              : widget.onOpenOccasion;
          await action?.call(value);
        case CommitmentSearchTarget(:final value):
          await widget.onOpenCommitment(value);
        case NoteSearchTarget(:final value):
          await widget.onOpenNote(value);
        case TransactionSearchTarget() || AccountSearchTarget():
          if (widget.onOpenFinancial case final open?) {
            await open(document.target);
          } else {
            await Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => _FinancialSearchDetails(document: document),
              ),
            );
          }
      }
      if (mounted) await _load();
    } catch (_) {
      if (mounted) setState(() => _openFailed = true);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.searchTitle),
        actions: [
          IconButton(
            tooltip: l10n.searchRefresh,
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: PlanActSpacing.contentWidth,
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(PlanActSpacing.page),
                  child: TextField(
                    key: const ValueKey('global-search-query'),
                    controller: _query,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: l10n.searchFieldLabel,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _query.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: l10n.searchClear,
                              onPressed: () {
                                _query.clear();
                                _search();
                              },
                              icon: const Icon(Icons.clear),
                            ),
                    ),
                    onChanged: (_) {
                      setState(() {});
                      _debounce?.cancel();
                      _debounce = Timer(
                        const Duration(milliseconds: 180),
                        () => _search(),
                      );
                    },
                    onSubmitted: (_) => _search(),
                  ),
                ),
                Expanded(
                  child: CustomScrollView(
                    controller: _scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: PlanActSpacing.page,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                spacing: PlanActSpacing.sm,
                                runSpacing: PlanActSpacing.xs,
                                children: [
                                  for (final kind in [
                                    null,
                                    ...SearchKind.values,
                                  ])
                                    FilterChip(
                                      key: ValueKey(
                                        'search-filter-${kind?.name ?? 'all'}',
                                      ),
                                      label: Text(
                                        kind == null
                                            ? l10n.searchAll
                                            : searchKindLabel(context, kind),
                                      ),
                                      selected: _kind == kind,
                                      onSelected: (_) {
                                        _kind = kind;
                                        _search();
                                      },
                                    ),
                                ],
                              ),
                              const SizedBox(height: PlanActSpacing.md),
                              if (_loading) const LinearProgressIndicator(),
                              if (_failed)
                                PlanActStateMessage(
                                  message: l10n.searchReadError,
                                  isError: true,
                                  action: TextButton(
                                    onPressed: _load,
                                    child: Text(l10n.commonRetry),
                                  ),
                                ),
                              if (_summaryFailed)
                                PlanActStateMessage(
                                  message: l10n.relatedFinanceLoadError,
                                  isError: true,
                                  action: TextButton(
                                    onPressed: _load,
                                    child: Text(l10n.commonRetry),
                                  ),
                                ),
                              if (_openFailed)
                                PlanActStateMessage(
                                  message: l10n.searchOpenError,
                                  isError: true,
                                  action: TextButton(
                                    onPressed: _load,
                                    child: Text(l10n.commonRetry),
                                  ),
                                ),
                              if (!_failed && !_loading)
                                if (normalizeSearchText(_query.text).isEmpty)
                                  PlanActStateMessage(
                                    message: l10n.searchGuidance,
                                  )
                                else if (_results.isEmpty)
                                  PlanActStateMessage(
                                    message: l10n.searchNoResults,
                                    kind: PlanActMessageKind.empty,
                                  )
                                else
                                  Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      l10n.searchResultCount(
                                        PersianNumbers.format(_results.length),
                                      ),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),
                      SliverList.builder(
                        itemCount: _results.length,
                        itemBuilder: (context, index) {
                          final doc = _results[index];
                          if (doc.target case OccasionSearchTarget(
                            :final value,
                          )) {
                            return PersonalOccasionTile.anchor(
                              key: ValueKey(
                                'search-result-occasion-${value.id.value}',
                              ),
                              occasion: value,
                              onEdit:
                                  !_opening &&
                                      !_loading &&
                                      widget.onOpenOccasion != null
                                  ? () => _open(doc)
                                  : null,
                              onDelete:
                                  !_opening &&
                                      !_loading &&
                                      widget.onDeleteOccasion != null
                                  ? () => _open(doc, deleteOccasion: true)
                                  : null,
                            );
                          }
                          return ListTile(
                            key: ValueKey(
                              'search-result-${doc.target.kind.name}-${doc.target.id}',
                            ),
                            enabled: !_opening && !_loading && !_failed,
                            leading: switch (doc.target) {
                              CommitmentSearchTarget(:final value) =>
                                CommitmentIdentityMarker(commitment: value),
                              TransactionSearchTarget(:final value) =>
                                TransactionDirectionIcon(entry: value),
                              NoteSearchTarget(:final value) => Icon(
                                Icons.note_alt_outlined,
                                color: CommitmentIdentityPalette.foreground(
                                  value.color,
                                  Theme.of(context).brightness,
                                ),
                              ),
                              OccasionSearchTarget(:final value) => Icon(
                                personalOccasionIcon(value.type),
                              ),
                              AccountSearchTarget() => const Icon(
                                Icons.account_balance_wallet_outlined,
                              ),
                            },
                            title: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                switch (doc.target) {
                                  CommitmentSearchTarget(:final value) =>
                                    FinancialRelationshipBadge.commitment(
                                      summary:
                                          _summaries?.commitments[value.id],
                                    ),
                                  TransactionSearchTarget(:final value) =>
                                    FinancialRelationshipBadge.transaction(
                                      summary:
                                          _summaries?.transactions[value.id],
                                    ),
                                  _ => const SizedBox.shrink(),
                                },
                                Text(
                                  doc.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  [
                                    searchKindLabel(context, doc.target.kind),
                                    searchTargetSummary(context, doc.target),
                                    if (doc.description.isNotEmpty)
                                      doc.description,
                                  ].join('\n'),
                                  maxLines: 6,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                            onTap: () => _open(doc),
                          );
                        },
                      ),
                      const SliverToBoxAdapter(
                        child: SizedBox(height: PlanActSpacing.xl),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String searchKindLabel(BuildContext context, SearchKind kind) {
  final l10n = planActL10n(context);
  return switch (kind) {
    SearchKind.commitment => l10n.searchCommitments,
    SearchKind.transaction => l10n.searchTransactions,
    SearchKind.note => l10n.searchNotes,
    SearchKind.account => l10n.searchAccounts,
    SearchKind.occasion => l10n.searchOccasions,
  };
}

String _date(DateTime value) {
  final date = JalaliDate.fromDateTime(value);
  return '${PersianDateFormatter.date(date)} ${PersianNumbers.format(date.year)}';
}

String searchTargetSummary(BuildContext context, SearchTarget target) {
  final l10n = planActL10n(context);
  return switch (target) {
    CommitmentSearchTarget(:final value) => switch (value.status) {
      CommitmentStatus.active => l10n.planactAppCommitmentStatusActive,
      CommitmentStatus.paused => l10n.planactAppCommitmentStatusPaused,
      CommitmentStatus.archived => l10n.planactAppCommitmentStatusArchived,
      CommitmentStatus.completed => l10n.planactAppCommitmentStatusCompleted,
      CommitmentStatus.cancelled => l10n.searchCancelled,
    },
    OccasionSearchTarget(:final value) => [
      personalOccasionTypeLabel(context, value.type),
      personalOccasionDateLabel(context, value),
      value.annual ? l10n.personalOccasionAnnual : l10n.personalOccasionOnce,
    ].join(l10n.commonListSeparator),
    NoteSearchTarget(:final value) => _date(
      DateTime(value.date.year, value.date.month, value.date.day),
    ),
    AccountSearchTarget(:final value) =>
      value.status == FinancialAccountStatus.archived
          ? l10n.planactAppCommitmentStatusArchived
          : l10n.planactAppCommitmentStatusActive,
    TransactionSearchTarget(:final value, :final account) => [
      transactionLabel(value),
      account.name,
      PersianMoneyText.money(
        value.signedAmount,
        unit: MoneyUnitScope.of(context),
      ),
      _date(value.occurredAt.toLocal()),
    ].join(l10n.commonListSeparator),
  };
}

class _FinancialSearchDetails extends StatelessWidget {
  const _FinancialSearchDetails({required this.document});
  final SearchDocument document;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(searchKindLabel(context, document.target.kind))),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: PlanActSpacing.contentWidth,
          ),
          child: ListView(
            padding: const EdgeInsets.all(PlanActSpacing.page),
            children: [
              Text(
                document.title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: PlanActSpacing.md),
              SelectableText(searchTargetSummary(context, document.target)),
              if (document.description.isNotEmpty)
                SelectableText(document.description),
              if (document.target case AccountSearchTarget(
                :final value,
                :final entries,
              ))
                AccountInformationCard(
                  account: value,
                  balance: rebuildBalance(value, entries),
                  operations: const SizedBox.shrink(),
                ),
              if (document.target case TransactionSearchTarget(
                :final value,
              )) ...[
                if (value.referenceId case final reference?)
                  SelectableText(reference),
                const SizedBox(height: PlanActSpacing.md),
                Text(planActL10n(context).searchFinancialReadOnly),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
