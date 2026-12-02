import 'package:planact/features/reports/presentation/reports_content.dart';
import 'package:planact/features/classification/presentation/tag_badge.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/classification/presentation/tag_selection.dart';
import 'package:planact/features/reports/domain/report_activity.dart';
import 'package:planact/features/reports/presentation/report_activity_heatmap.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/presentation/planact_state_message.dart';
import 'package:planact/core/presentation/planact_jalali_date_picker.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/application/reports_reader.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/presentation/temporal_financial_page.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';
import 'package:planact/features/scheduling/presentation/occurrence_status_label.dart';

String personalReportLabel(PersonalReportKind kind) => switch (kind) {
  PersonalReportKind.overview =>
    PersianCopy.reportsPagePersonalReportKindOverview,
  PersonalReportKind.performance =>
    PersianCopy.reportsPagePersonalReportKindPerformance,
  PersonalReportKind.attention =>
    PersianCopy.reportsPagePersonalReportKindAttention,
  PersonalReportKind.cashFlow =>
    PersianCopy.reportsPagePersonalReportKindCashFlow,
  PersonalReportKind.settlement =>
    PersianCopy.reportsPagePersonalReportKindSettlement,
  PersonalReportKind.packages =>
    PersianCopy.reportsPagePersonalReportKindPackages,
  PersonalReportKind.topic => PersianCopy.reportsPagePersonalReportKindTopic,
  PersonalReportKind.upcoming =>
    PersianCopy.reportsPagePersonalReportKindUpcoming,
  PersonalReportKind.changes =>
    PersianCopy.reportsPagePersonalReportKindChanges,
  PersonalReportKind.accounts =>
    PersianCopy.reportsPagePersonalReportKindAccounts,
  PersonalReportKind.recurringFinance =>
    PersianCopy.reportsPagePersonalReportKindRecurringFinance,
};

class ReportsPage extends StatefulWidget {
  const ReportsPage({
    super.key,
    required this.reader,
    this.now,
    this.onOpenCommitment,
    this.onOpenTransaction,
  });
  final ReportsReader reader;
  final DateTime? now;
  final Future<void> Function(Commitment)? onOpenCommitment;
  final Future<void> Function(StableId)? onOpenTransaction;
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  PersonalReportKind _kind = PersonalReportKind.overview;
  ReportSnapshot? _snapshot;
  bool _loading = true;
  String? _error;
  late DateTime _from, _to;
  final Set<StableId> _tags = {}, _excludedTags = {};
  ReportTagMode _tagMode = ReportTagMode.any;
  ReportTagSource _tagSource = ReportTagSource.direct;
  ReportGrouping _grouping = ReportGrouping.month;
  StableId? _commitment, _cycle, _account;
  CommitmentKind? _commitmentKind;
  OccurrenceStatus? _status;
  AccountEntryType? _entryType;
  AccountEntrySource? _source;
  ReportSettlementState? _settlement;
  String? _category, _currency;
  String _query = '';
  final TextEditingController _searchController = TextEditingController();
  bool _originalDate = false;
  int _generation = 0;
  DateTime get _now => widget.now ?? DateTime.now();
  bool get _financial => [
    PersonalReportKind.cashFlow,
    PersonalReportKind.accounts,
  ].contains(_kind);
  ReportFilter get _filter => ReportFilter(
    from: _from,
    to: _to,
    tags: {..._tags},
    excludedTags: {..._excludedTags},
    tagMode: _tagMode,
    tagSource: _tagSource,
    commitmentId: _commitment,
    cycleId: _cycle,
    commitmentKind: _commitmentKind,
    occurrenceStatus: _status,
    accountId: _account,
    category: _category,
    entryType: _entryType,
    currency: _currency,
    source: _source,
    settlementState: _settlement,
    query: _query,
    originalDate: _originalDate,
  );

  @override
  void initState() {
    super.initState();
    final today = JalaliDate.fromDateTime(_now);
    final first = JalaliDate(today.year, 1, 1);
    _from = first.toDateTime();
    _to = first.addMonths(12).addDays(-1).toDateTime();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snapshot = await widget.reader.read(
        _filter,
        now: _now,
        includePreviews: _kind == PersonalReportKind.upcoming,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _snapshot = snapshot;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = PersianCopy.reportsPageLoadMessage;
      });
    }
  }

  void _clearDimensions() {
    _commitment = null;
    _cycle = null;
    _account = null;
    _status = null;
    _commitmentKind = null;
    _entryType = null;
    _category = null;
    _currency = null;
    _source = null;
    _settlement = null;
    _tagSource = ReportTagSource.direct;
    _originalDate = false;
  }

  Future<void> _pickDate(bool start) async {
    final value = await showDialog<DateTime>(
      context: context,
      builder: (_) => PlanActJalaliDatePicker(initialDate: start ? _from : _to),
    );
    if (value == null || !mounted) return;
    final from = start ? value : _from;
    final to = start ? _to : value;
    if (to.isBefore(from) || ReportFilter(from: from, to: to).dayCount > 366) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(PersianCopy.reportsPagePickDateContent)),
      );
      return;
    }
    setState(() {
      _from = from;
      _to = to;
    });
    await _load();
  }

  void _preset(String preset) {
    final today = JalaliDate.fromDateTime(_now);
    final month = JalaliDate(today.year, today.month, 1);
    late JalaliDate start, end;
    switch (preset) {
      case 'current-year':
        start = JalaliDate(today.year, 1, 1);
        end = JalaliDate(today.year + 1, 1, 1).addDays(-1);
      case PersianCopy.commonToday:
        start = today;
        end = today;
      case PersianCopy.reportsPagePresetMessage:
        start = today.addDays(1 - today.weekDay);
        end = start.addDays(6);
      case PersianCopy.reportsPagePresetMessage2:
        start = month.addMonths(-1);
        end = month.addDays(-1);
      case PersianCopy.reportsPagePresetMessage3:
        start = today;
        end = today.addDays(29);
      default:
        start = month;
        end = month.addMonths(1).addDays(-1);
    }
    setState(() {
      _from = start.toDateTime();
      _to = end.toDateTime();
    });
    _load();
  }

  String _date(Object value) {
    final date = JalaliDate.fromDateTime(reportDate(value));
    return '${PersianDateFormatter.shortDate(date)} ${PersianNumbers.format(date.year)}';
  }

  Future<void> _open(Future<void> Function()? action) async {
    if (action == null) return;
    await action();
    if (mounted) await _load();
  }

  Widget _select<T>(
    String label,
    T? value,
    Map<T, String> choices,
    void Function(T?) changed,
  ) => DropdownButtonFormField<T>(
    key: ValueKey('$label:${value.toString()}'),
    initialValue: value,
    isExpanded: true,
    itemHeight: null,
    decoration: InputDecoration(labelText: label),
    items: [
      DropdownMenuItem<T>(
        value: null,
        child: const Text(PersianCopy.relationshipQueuePageBuildLabel),
      ),
      ...choices.entries.map(
        (e) => DropdownMenuItem<T>(value: e.key, child: Text(e.value)),
      ),
    ],
    onChanged: _loading ? null : (v) => setState(() => changed(v)),
  );

  Widget _tagSelection(ReportSnapshot data, {required bool excluded}) {
    final selection = excluded ? _excludedTags : _tags;
    final opposite = excluded ? _tags : _excludedTags;
    final title = excluded
        ? PersianCopy.reportsPageFiltersTitle2
        : PersianCopy.reportsPageFiltersChildren;
    return CompactTagSelection(
      key: ValueKey(excluded ? 'report-excluded-tags' : 'report-included-tags'),
      title: title,
      enabled: !_loading,
      labels: data.tags
          .where((tag) => selection.contains(tag.id))
          .map((tag) => tag.label),
      onOpen: () => showTagSelection(
        context,
        title: title,
        labels: () => data.tags.map((tag) => tag.label).toList(),
        selected: (label) => selection.contains(
          data.tags.firstWhere((tag) => tag.label == label).id,
        ),
        onToggle: (label, value) async {
          final id = data.tags.firstWhere((tag) => tag.label == label).id;
          setState(() {
            if (value) {
              selection.add(id);
              opposite.remove(id);
            } else {
              selection.remove(id);
            }
          });
        },
      ),
    );
  }

  Widget _filters(ReportSnapshot data) => ExpansionTile(
    key: const PageStorageKey('report-filters'),
    leading: const Icon(Icons.tune),
    title: const Text(PersianCopy.reportsPageFiltersTitle),
    subtitle: Text(
      PersianCopy.reportsPageFiltersSubtitle2(
        (PersianNumbers.format(_tags.length)).toString(),
        (_query.isEmpty ? PersianCopy.reportsPageFiltersSubtitle : _query)
            .toString(),
      ),
    ),
    childrenPadding: const EdgeInsets.all(PlanActSpacing.lg),
    children: [
      Column(
        key: const ValueKey('report-filter-controls'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PlanActSpacing.lg,
        children: [
          TextField(
            key: const PageStorageKey('report-search'),
            controller: _searchController,
            decoration: const InputDecoration(
              labelText: PersianCopy.reportsPageFiltersLabelText,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          _select<ReportTagMode>(
            PersianCopy.reportsPageFiltersChildren,
            _tagMode,
            const {
              ReportTagMode.any: PersianCopy.reportsPageFiltersChildren2,
              ReportTagMode.all: PersianCopy.reportsPageFiltersChildren3,
              ReportTagMode.untagged: PersianCopy.reportsPageFiltersChildren4,
            },
            (v) => _tagMode = v ?? ReportTagMode.any,
          ),
          if (data.tags.isEmpty)
            const Text(PersianCopy.reportsPageFiltersChildren5),
          if (_tagMode != ReportTagMode.untagged)
            _tagSelection(data, excluded: false),
          _tagSelection(data, excluded: true),
          if (!_financial) ...[
            _select<StableId>(
              PersianCopy.calendarPageMarkerPainterText,
              _commitment,
              {for (final c in data.commitments) c.id: c.title},
              (v) {
                _commitment = v;
                _cycle = null;
              },
            ),
            _select<StableId>(PersianCopy.reportsPageFiltersChildren6, _cycle, {
              for (final c in data.cycles.where(
                (c) => _commitment == null || c.commitmentId == _commitment,
              ))
                c.id: PersianCopy.reportsPageFiltersChildren7(
                  (data.commitments
                              .where((o) => o.id == c.commitmentId)
                              .firstOrNull
                              ?.title ??
                          PersianCopy.calendarPageMarkerPainterText)
                      .toString(),
                  (_date(c.startDate)).toString(),
                ),
            }, (v) => _cycle = v),
            _select<CommitmentKind>(
              PersianCopy.reportsPageFiltersChildren8,
              _commitmentKind,
              const {
                CommitmentKind.oneOff:
                    PersianCopy.planactAppCommitmentKindOneOff,
                CommitmentKind.recurring:
                    PersianCopy.planactAppCommitmentKindRecurring,
              },
              (v) => _commitmentKind = v,
            ),
            if (_kind != PersonalReportKind.packages)
              _select<OccurrenceStatus>(
                PersianCopy.reportsPageFiltersChildren9,
                _status,
                {
                  for (final s in OccurrenceStatus.values)
                    s: occurrenceStatusLabel(s),
                },
                (v) => _status = v,
              ),
          ],
          if (_financial ||
              _kind == PersonalReportKind.settlement ||
              _kind == PersonalReportKind.recurringFinance) ...[
            _select<StableId>(
              PersianCopy.quickAddSheetBuildLabelText,
              _account,
              {for (final a in data.accounts) a.id: a.name},
              (v) => _account = v,
            ),
            _select<String>(
              PersianCopy.reportsPageFiltersChildren10,
              _currency,
              {
                for (final c in {
                  ...data.accounts.map((a) => a.currency),
                  ...data.entries.map((e) => e.amount.currency),
                })
                  c: c,
              },
              (v) => _currency = v,
            ),
            if (_kind != PersonalReportKind.accounts)
              _select<AccountEntryType>(
                PersianCopy.reportsPageFiltersChildren11,
                _entryType,
                const {
                  AccountEntryType.income:
                      PersianCopy.financePageResultCategory,
                  AccountEntryType.expense:
                      PersianCopy.reportsPageFiltersChildren12,
                  AccountEntryType.refund:
                      PersianCopy.transactionDirectionAccountEntryTypeRefund,
                },
                (v) => _entryType = v,
              ),
          ],
          if (_kind == PersonalReportKind.cashFlow) ...[
            _select<String>(
              PersianCopy.financePageBuildFiltersHint2,
              _category,
              {
                for (final c
                    in data.entries
                        .map((e) => e.category)
                        .whereType<String>()
                        .toSet())
                  c: c,
              },
              (v) => _category = v,
            ),
            _select<AccountEntrySource>(
              PersianCopy.reportsPageFiltersChildren13,
              _source,
              const {
                AccountEntrySource.manual:
                    PersianCopy.reportsPageFiltersChildren14,
                AccountEntrySource.sms:
                    PersianCopy.reportsPageFiltersChildren15,
                AccountEntrySource.import:
                    PersianCopy.reportsPageFiltersChildren16,
              },
              (v) => _source = v,
            ),
          ],
          if (_kind == PersonalReportKind.cashFlow ||
              _kind == PersonalReportKind.topic)
            _select<ReportTagSource>(
              PersianCopy.reportsPageFiltersChildren17,
              _tagSource,
              const {
                ReportTagSource.direct:
                    PersianCopy.reportsPageFiltersChildren18,
                ReportTagSource.relatedAllocation:
                    PersianCopy.reportsPageFiltersChildren19,
              },
              (v) => _tagSource = v ?? ReportTagSource.direct,
            ),
          if (_kind == PersonalReportKind.settlement)
            _select<ReportSettlementState>(
              PersianCopy.reportsPageFiltersChildren20,
              _settlement,
              {
                for (final s in ReportSettlementState.values)
                  s: _settlementLabel(s),
              },
              (v) => _settlement = v,
            ),
          if (_kind == PersonalReportKind.changes)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(PersianCopy.reportsPageFiltersTitle3),
              value: _originalDate,
              onChanged: (v) => setState(() => _originalDate = v),
            ),
          TextButton(
            onPressed: _loading
                ? null
                : () => setState(() {
                    _clearDimensions();
                    _tags.clear();
                    _excludedTags.clear();
                    _tagMode = ReportTagMode.any;
                    _query = '';
                    _searchController.clear();
                  }),
            child: const Text(PersianCopy.reportsPageFiltersChildren21),
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final data = _snapshot;
    final report = data == null
        ? null
        : buildPersonalReport(data, _filter, kind: _kind, now: _now);
    return Scaffold(
      appBar: AppBar(
        title: Text(planActL10n(context).planactAppBuildTitle3),
        actions: [
          IconButton(
            tooltip: planActL10n(context).reportsPageBuildTooltip,
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: PlanActSpacing.contentWidth,
          ),
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              key: const PageStorageKey('reports-list'),
              padding: const EdgeInsets.all(PlanActSpacing.page),
              children: [
                if (!_loading && _error == null && report != null) ...[
                  ReportActivityHeatmap(
                    counts: financialRecordCounts(report.movements, _filter),
                    filter: _filter,
                    now: _now,
                  ),
                  const SizedBox(height: PlanActSpacing.xl),
                ],
                if (widget.reader is TemporalReportsReader) ...[
                  Card.filled(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      key: const ValueKey('open-temporal-report'),
                      contentPadding: const EdgeInsets.all(PlanActSpacing.lg),
                      leading: Icon(
                        Icons.insights_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      title: Text(planActL10n(context).temporalTitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => TemporalFinancialPage(
                            reader: widget.reader as TemporalReportsReader,
                            now: widget.now,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: PlanActSpacing.xl),
                ],
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(PlanActSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<PersonalReportKind>(
                          initialValue: _kind,
                          isExpanded: true,
                          itemHeight: null,
                          decoration: InputDecoration(
                            labelText: planActL10n(context)
                                .reportsPageBuildLabelText,
                          ),
                          items: [
                            for (final k in PersonalReportKind.values)
                              DropdownMenuItem(
                                value: k,
                                child: Text(personalReportLabel(k)),
                              ),
                          ],
                          onChanged: _loading
                              ? null
                              : (v) {
                                  setState(() {
                                    _kind = v ?? _kind;
                                    _clearDimensions();
                                  });
                                  _load();
                                },
                        ),
                        const SizedBox(height: PlanActSpacing.lg),
                        Wrap(
                          spacing: PlanActSpacing.sm,
                          runSpacing: PlanActSpacing.xs,
                          children: [
                            ActionChip(
                              label: Text(
                                planActL10n(context).reportsCurrentYear,
                              ),
                              onPressed: _loading
                                  ? null
                                  : () => _preset('current-year'),
                            ),
                            for (final p in [
                              planActL10n(context).commonToday,
                              planActL10n(context).reportsPagePresetMessage,
                              planActL10n(context).reportsPageBuildChildren,
                              planActL10n(context).reportsPagePresetMessage2,
                              planActL10n(context).reportsPagePresetMessage3,
                            ])
                              ActionChip(
                                label: Text(p),
                                onPressed: _loading ? null : () => _preset(p),
                              ),
                          ],
                        ),
                        const SizedBox(height: PlanActSpacing.sm),
                        Wrap(
                          spacing: PlanActSpacing.sm,
                          runSpacing: PlanActSpacing.sm,
                          children: [
                            OutlinedButton(
                              onPressed: _loading
                                  ? null
                                  : () => _pickDate(true),
                              child: Text(
                                planActL10n(context).reportsPageBuildChildren2(
                                  (_date(_from)).toString(),
                                ),
                              ),
                            ),
                            OutlinedButton(
                              onPressed: _loading
                                  ? null
                                  : () => _pickDate(false),
                              child: Text(
                                planActL10n(context).reportsPageBuildChildren3(
                                  (_date(_to)).toString(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: PlanActSpacing.sm),
                        Text(
                          planActL10n(context).reportsPageBuildChildren4,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: PlanActSpacing.lg),
                SizedBox(
                  height: PlanActSpacing.xs,
                  child: _loading ? const LinearProgressIndicator() : null,
                ),
                if (_error != null) ...[
                  PlanActStateMessage(
                    message: _error!,
                    isError: true,
                    action: TextButton(
                      onPressed: _load,
                      child: Text(planActL10n(context).commonRetry),
                    ),
                  ),
                ],
                if (data != null && _error == null) ...[
                  _filters(data),
                  if (_tags.isNotEmpty || _excludedTags.isNotEmpty)
                    TagSummaryText(
                      labels: data.tags.map((tag) => tag.label),
                      text: planActL10n(context).reportsPageBuildChildren5(
                        (data.tags
                                .where((t) => _tags.contains(t.id))
                                .map((t) => t.displayLabel)
                                .join(planActL10n(context).commonListSeparator))
                            .toString(),
                        (data.tags
                                .where((t) => _excludedTags.contains(t.id))
                                .map((t) => t.displayLabel)
                                .join(planActL10n(context).commonListSeparator))
                            .toString(),
                      ),
                    ),
                  if (!_loading && report != null)
                    ...ReportsContent(
                          report: report,
                          data: data,
                          kind: _kind,
                          filter: _filter,
                          grouping: _grouping,
                          now: _now,
                          generation: _generation,
                          onGroupingChanged: (value) =>
                              setState(() => _grouping = value),
                          onOpenCommitment: widget.onOpenCommitment == null
                              ? null
                              : (owner) => _open(
                                  () => widget.onOpenCommitment!(owner),
                                ),
                          onOpenTransaction: widget.onOpenTransaction == null
                              ? null
                              : (id) =>
                                    _open(() => widget.onOpenTransaction!(id)),
                        )
                        .build(context)
                        .expand(
                          (widget) => [
                            const SizedBox(height: PlanActSpacing.lg),
                            widget,
                          ],
                        ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _settlementLabel(ReportSettlementState state) => switch (state) {
  ReportSettlementState.unpaid =>
    PersianCopy.reportsPageReportSettlementStateUnpaid,
  ReportSettlementState.partial =>
    PersianCopy.reportsPageReportSettlementStatePartial,
  ReportSettlementState.settled =>
    PersianCopy.reportsPageReportSettlementStateSettled,
  ReportSettlementState.overpaid =>
    PersianCopy.reportsPageReportSettlementStateOverpaid,
};
