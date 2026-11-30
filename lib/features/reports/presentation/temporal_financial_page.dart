import 'package:flutter/material.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/presentation/planact_jalali_date_picker.dart';
import 'package:planact/core/presentation/planact_state_message.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/classification/presentation/tag_selection.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/reports/application/reports_reader.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/domain/temporal_financial_analysis.dart';
import 'package:planact/features/reports/presentation/report_bar_chart.dart';

/// Read-only calendar exposure analysis. Filter drafts never alter shown results
/// until a coherent reader response for that exact filter has been accepted.
class TemporalFinancialPage extends StatefulWidget {
  const TemporalFinancialPage({super.key, required this.reader, this.now});
  final TemporalReportsReader reader;
  final DateTime? now;

  @override
  State<TemporalFinancialPage> createState() => _TemporalFinancialPageState();
}

class _TemporalFinancialPageState extends State<TemporalFinancialPage> {
  late DateTime _from, _to;
  final Set<StableId> _accounts = {}, _tags = {}, _excluded = {};
  ReportTagMode _tagMode = ReportTagMode.any;
  ReportTagSource _tagSource = ReportTagSource.direct;
  String? _currency, _category;
  AccountEntryType? _direction;
  AccountEntrySource? _source;
  final _query = TextEditingController();
  TemporalDimension _dimension = TemporalDimension.weekday;
  ReportSnapshot? _snapshot;
  ReportFilter? _acceptedFilter;
  Map<TemporalCashMetric, TemporalFinancialAnalysis>? _results;
  bool _loading = true;
  String? _error;
  int _generation = 0;
  DateTime get _now => widget.now ?? DateTime.now();
  ReportFilter get _filter => ReportFilter(
    from: _from,
    to: _to,
    accountIds: {..._accounts},
    tags: {..._tags},
    excludedTags: {..._excluded},
    tagMode: _tagMode,
    tagSource: _tagSource,
    currency: _currency,
    entryType: _direction,
    source: _source,
    category: _category,
    query: _query.text,
  );

  @override
  void initState() {
    super.initState();
    final today = JalaliDate.fromDateTime(_now);
    final month = JalaliDate(today.year, today.month, 1);
    _from = month.toDateTime();
    _to = month.addMonths(1).addDays(-1).toDateTime();
    _load();
  }

  @override
  void dispose() {
    _generation++;
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final filter = _filter;
    final now = _now;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      TemporalRange(filter, now: now);
      final snapshot = await widget.reader.readTemporal(filter, now: now);
      if (!mounted || generation != _generation) return;
      final results = {
        for (final metric in [
          TemporalCashMetric.expense,
          TemporalCashMetric.income,
        ])
          metric: buildTemporalFinancialAnalysis(
            snapshot,
            filter,
            now: now,
            metric: metric,
          ),
      };
      setState(() {
        _snapshot = snapshot;
        _acceptedFilter = filter;
        _results = results;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = planActL10n(context).reportsPageLoadMessage;
      });
    }
  }

  String _date(DateTime date) {
    final day = JalaliDate.fromDateTime(date);
    return '${PersianDateFormatter.shortDate(day)} ${PersianNumbers.format(day.year)}';
  }

  Future<void> _pick(bool start) async {
    final date = await showDialog<DateTime>(
      context: context,
      builder: (_) => PlanActJalaliDatePicker(initialDate: start ? _from : _to),
    );
    if (date == null || !mounted) return;
    final from = start ? date : _from;
    final to = start ? _to : date;
    try {
      TemporalRange(
        ReportFilter(from: from, to: to),
        now: _now,
      );
    } on ArgumentError {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(planActL10n(context).temporalRangeError)),
      );
      return;
    }
    setState(() {
      _from = from;
      _to = to;
    });
    await _load();
  }

  Widget _select<T>(
    String label,
    T? value,
    Map<T, String> options,
    ValueChanged<T?> change,
  ) => DropdownButtonFormField<T>(
    key: ValueKey('$label:$value'),
    initialValue: value,
    isExpanded: true,
    itemHeight: null,
    decoration: InputDecoration(labelText: label),
    items: [
      DropdownMenuItem<T>(
        value: null,
        child: Text(planActL10n(context).relationshipQueuePageBuildLabel),
      ),
      for (final option in options.entries)
        DropdownMenuItem(value: option.key, child: Text(option.value)),
    ],
    onChanged: (value) => setState(() => change(value)),
  );

  Widget _tagControl(ReportSnapshot data, bool excluded) {
    final selected = excluded ? _excluded : _tags;
    final opposite = excluded ? _tags : _excluded;
    final l = planActL10n(context);
    final title = excluded
        ? l.reportsPageFiltersTitle2
        : l.reportsPageFiltersChildren;
    return CompactTagSelection(
      title: title,
      labels: data.tags
          .where((t) => selected.contains(t.id))
          .map((t) => t.label),
      onOpen: () => showTagSelection(
        context,
        title: title,
        labels: () => data.tags.map((t) => t.label).toList(),
        selected: (label) =>
            selected.contains(data.tags.firstWhere((t) => t.label == label).id),
        onToggle: (label, value) async {
          final id = data.tags.firstWhere((t) => t.label == label).id;
          setState(() {
            if (value) {
              selected.add(id);
              opposite.remove(id);
            } else {
              selected.remove(id);
            }
          });
        },
      ),
    );
  }

  Widget _filters(ReportSnapshot data) {
    final l = planActL10n(context);
    return ExpansionTile(
      key: const PageStorageKey('temporal-filters'),
      title: Text(l.reportsPageFiltersTitle),
      leading: const Icon(Icons.tune),
      childrenPadding: const EdgeInsets.all(PlanActSpacing.lg),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: PlanActSpacing.lg,
          children: [
            Text(l.quickAddSheetBuildLabelText),
            Wrap(
              spacing: PlanActSpacing.sm,
              runSpacing: PlanActSpacing.sm,
              children: [
                for (final account in data.accounts)
                  FilterChip(
                    label: Text(account.name),
                    selected: _accounts.contains(account.id),
                    onSelected: (v) => setState(() {
                      if (v) {
                        _accounts.add(account.id);
                      } else {
                        _accounts.remove(account.id);
                      }
                    }),
                  ),
              ],
            ),
            _select(l.reportsPageFiltersChildren10, _currency, {
              for (final a in data.accounts) a.currency: a.currency,
            }, (v) => _currency = v),
            _select(l.reportsPageFiltersChildren11, _direction, {
              AccountEntryType.income: l.financePageResultCategory,
              AccountEntryType.expense: l.reportsPageFiltersChildren12,
              AccountEntryType.refund:
                  l.transactionDirectionAccountEntryTypeRefund,
            }, (v) => _direction = v),
            _select(l.reportsPageFiltersChildren13, _source, {
              AccountEntrySource.manual: l.reportsPageFiltersChildren14,
              AccountEntrySource.sms: l.reportsPageFiltersChildren15,
              AccountEntrySource.import: l.reportsPageFiltersChildren16,
            }, (v) => _source = v),
            _select(l.financePageBuildFiltersHint2, _category, {
              for (final e in data.entries)
                if (e.category != null) e.category!: e.category!,
            }, (v) => _category = v),
            TextField(
              key: const PageStorageKey('temporal-search'),
              controller: _query,
              decoration: InputDecoration(
                labelText: l.reportsPageFiltersLabelText,
              ),
            ),
            _select(l.reportsPageFiltersChildren, _tagMode, {
              ReportTagMode.any: l.reportsPageFiltersChildren2,
              ReportTagMode.all: l.reportsPageFiltersChildren3,
              ReportTagMode.untagged: l.reportsPageFiltersChildren4,
            }, (v) => _tagMode = v ?? ReportTagMode.any),
            if (_tagMode != ReportTagMode.untagged) _tagControl(data, false),
            _tagControl(data, true),
            _select(l.reportsPageFiltersChildren17, _tagSource, {
              ReportTagSource.direct: l.reportsPageFiltersChildren18,
              ReportTagSource.relatedAllocation: l.reportsPageFiltersChildren19,
            }, (v) => _tagSource = v ?? ReportTagSource.direct),
            TextButton(
              onPressed: () => setState(() {
                _accounts.clear();
                _tags.clear();
                _excluded.clear();
                _currency = null;
                _category = null;
                _direction = null;
                _source = null;
                _tagMode = ReportTagMode.any;
                _tagSource = ReportTagSource.direct;
                _query.clear();
              }),
              child: Text(l.reportsPageFiltersChildren21),
            ),
            FilledButton(
              key: const ValueKey('temporal-apply'),
              onPressed: _load,
              child: Text(l.temporalApply),
            ),
          ],
        ),
      ],
    );
  }

  String _dimensionLabel(TemporalDimension dimension) {
    final l = planActL10n(context);
    return switch (dimension) {
      TemporalDimension.weekday => l.temporalWeekday,
      TemporalDimension.weekOfMonth => l.temporalWeekOfMonth,
      TemporalDimension.dayOfMonth => l.temporalDayOfMonth,
      TemporalDimension.month => l.temporalMonth,
      TemporalDimension.season => l.temporalSeason,
    };
  }

  String _bucketLabel(TemporalBucket bucket) {
    final l = planActL10n(context);
    return switch (_dimension) {
      TemporalDimension.weekday =>
        PersianDateFormatter.weekdayNames[bucket.key - 1],
      TemporalDimension.weekOfMonth => l.temporalMonthPosition(
        PersianNumbers.format((bucket.key - 1) * 7 + 1),
        bucket.key == 4
            ? l.temporalMonthEnd
            : PersianNumbers.format(bucket.key * 7),
      ),
      TemporalDimension.month =>
        PersianDateFormatter.monthNames[bucket.key - 1],
      TemporalDimension.season => [
        l.temporalSpring,
        l.temporalSummer,
        l.temporalAutumn,
        l.temporalWinter,
      ][bucket.key - 1],
      _ => l.temporalNumbered(
        _dimensionLabel(_dimension),
        PersianNumbers.format(bucket.key),
      ),
    };
  }

  String _number(Object n) => PersianNumbers.format(
    n.toString().replaceAllMapped(
      RegExp(r'(?<=\d)(?=(\d{3})+(?!\d))'),
      (_) => ',',
    ),
  );

  String _ratio(TemporalRatio? ratio) {
    if (ratio == null) return planActL10n(context).temporalUnavailable;
    final divisor = ratio.numerator.abs().gcd(ratio.denominator);
    final n = ratio.numerator ~/ divisor, d = ratio.denominator ~/ divisor;
    return d == BigInt.one ? _number(n) : '${_number(n)} / ${_number(d)}';
  }

  String _money(TemporalRatio? ratio, String currency) {
    if (ratio == null) return planActL10n(context).temporalUnavailable;
    final unit = MoneyUnitScope.of(context);
    final iranian = currency.toUpperCase() == 'IRR';
    final display = TemporalRatio(
      ratio.numerator,
      ratio.denominator *
          BigInt.from(iranian && unit == IranianMoneyUnit.toman ? 10 : 1),
    );
    return '\u2066${_ratio(display)}\u2069 ${iranian ? unit.label : currency}';
  }

  Widget _value(String label, String value) =>
      Text(planActL10n(context).temporalValue(label, value));

  List<Widget> _content() {
    final l = planActL10n(context);
    final results = _results!;
    final range = results.values.first.range;
    final filter = _acceptedFilter!;
    final movements =
        buildPersonalReport(
              _snapshot!,
              filter,
              kind: PersonalReportKind.cashFlow,
              now: _now,
            ).movements
            .where(
              (m) =>
                  !range.isEmpty &&
                  !reportDate(m.entry.occurredAt).isBefore(range.from) &&
                  !reportDate(m.entry.occurredAt).isAfter(range.to),
            )
            .toList();
    return [
      Text(l.temporalRangeHelp),
      if (range.truncated) Text(l.temporalTruncated),
      if (range.isEmpty)
        Text(l.temporalZeroDays)
      else
        Text('${_date(range.from)} — ${_date(range.to)}'),
      Text(l.temporalExactHelp),
      Wrap(
        spacing: PlanActSpacing.sm,
        runSpacing: PlanActSpacing.sm,
        children: [
          for (final d in TemporalDimension.values)
            ChoiceChip(
              label: Text(_dimensionLabel(d)),
              selected: d == _dimension,
              onSelected: (_) => setState(() => _dimension = d),
            ),
        ],
      ),
      if (results.values.first.byCurrency.isEmpty) Text(l.temporalNoCurrency),
      for (final entry in results.entries)
        for (final currency in entry.value.byCurrency.entries)
          _currencySection(
            entry.key,
            currency.key,
            currency.value[_dimension]!,
            movements,
          ),
    ];
  }

  Widget _currencySection(
    TemporalCashMetric metric,
    String currency,
    List<TemporalBucket> buckets,
    List<ReportMovement> movements,
  ) {
    final l = planActL10n(context);
    final title =
        '${metric == TemporalCashMetric.expense ? l.reportsPageFiltersChildren12 : l.financePageResultCategory} — $currency';
    final total = buckets.fold(
      BigInt.zero,
      (sum, b) => sum + b.total.value(metric),
    );
    final days = buckets.fold(0, (sum, b) => sum + b.days);
    final periods = buckets.fold(0, (sum, b) => sum + b.periodCount);
    final rows = movements
        .where(
          (m) =>
              m.entry.amount.currency == currency &&
              (metric == TemporalCashMetric.expense
                  ? m.cashType == AccountEntryType.expense
                  : m.cashType == AccountEntryType.income ||
                        m.cashType == AccountEntryType.refund),
        )
        .toList();
    final max = buckets
        .map((b) => b.average)
        .whereType<TemporalRatio>()
        .map((value) => TemporalRatio(value.numerator.abs(), value.denominator))
        .fold<TemporalRatio?>(
          null,
          (max, v) => max == null || v.compareTo(max) > 0 ? v : max,
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(PlanActSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: PlanActSpacing.md,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            _value(
              l.temporalTotal,
              _money(TemporalRatio(total, BigInt.one), currency),
            ),
            _value(
              l.temporalDaily,
              _money(
                days == 0 ? null : TemporalRatio(total, BigInt.from(days)),
                currency,
              ),
            ),
            _value(
              l.temporalPeriodAverage,
              _money(
                periods == 0
                    ? null
                    : TemporalRatio(total, BigInt.from(periods)),
                currency,
              ),
            ),
            _value(l.temporalTransactions, _number(rows.length)),
            _value(
              l.temporalReversals,
              _number(
                rows
                    .where((m) => m.entry.type == AccountEntryType.reversal)
                    .length,
              ),
            ),
            for (final source in AccountEntrySource.values)
              _value(switch (source) {
                AccountEntrySource.manual => l.reportsPageFiltersChildren14,
                AccountEntrySource.sms => l.reportsPageFiltersChildren15,
                AccountEntrySource.import => l.reportsPageFiltersChildren16,
              }, _number(rows.where((m) => m.entry.source == source).length)),
            if (_dimension == TemporalDimension.weekOfMonth)
              Text(l.temporalWeekHelp),
            ReportBarChart(
              title: l.temporalChart,
              vertical:
                  _dimension == TemporalDimension.weekday ||
                  _dimension == TemporalDimension.weekOfMonth ||
                  _dimension == TemporalDimension.season,
              data: [
                for (final b in buckets)
                  ReportBarDatum(
                    _bucketLabel(b),
                    b.average == null ||
                            max == null ||
                            max.numerator == BigInt.zero
                        ? 0
                        : ((b.average!.numerator *
                                      max.denominator *
                                      BigInt.from(1000000)) ~/
                                  (b.average!.denominator *
                                      max.numerator.abs()))
                              .toInt(),
                    _money(b.average, currency),
                  ),
              ],
            ),
            ExpansionTile(
              key: PageStorageKey(
                'temporal-table:$metric:$currency:$_dimension',
              ),
              title: Text(l.temporalTable),
              children: [
                for (final b in buckets)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: PlanActSpacing.md,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _bucketLabel(b),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        _value(
                          l.temporalTotal,
                          _money(
                            TemporalRatio(b.total.value(metric), BigInt.one),
                            currency,
                          ),
                        ),
                        _value(l.temporalDaily, _money(b.average, currency)),
                        _value(
                          l.temporalPeriodAverage,
                          _money(
                            b.periodCount == 0
                                ? null
                                : TemporalRatio(
                                    b.total.value(metric),
                                    BigInt.from(b.periodCount),
                                  ),
                            currency,
                          ),
                        ),
                        _value(
                          l.temporalRank,
                          b.rank == null
                              ? l.temporalUnavailable
                              : _number(b.rank!),
                        ),
                        _value(
                          l.temporalBaseline,
                          _money(b.otherAverage, currency),
                        ),
                        _value(l.temporalRatio, _ratio(b.relativeToOther)),
                        _value(l.temporalDays, _number(b.days)),
                        _value(l.temporalPeriods, _number(b.periodCount)),
                        _value(
                          l.temporalPartial,
                          _number(b.partialPeriodCount),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = planActL10n(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.temporalTitle),
        actions: [
          IconButton(
            key: const ValueKey('temporal-refresh'),
            tooltip: l.reportsPageBuildTooltip,
            onPressed: _load,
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
              key: const PageStorageKey('temporal-list'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(PlanActSpacing.page),
              children: [
                Wrap(
                  spacing: PlanActSpacing.sm,
                  runSpacing: PlanActSpacing.sm,
                  children: [
                    OutlinedButton(
                      onPressed: () => _pick(true),
                      child: Text(l.reportsPageBuildChildren2(_date(_from))),
                    ),
                    OutlinedButton(
                      onPressed: () => _pick(false),
                      child: Text(l.reportsPageBuildChildren3(_date(_to))),
                    ),
                  ],
                ),
                const SizedBox(height: PlanActSpacing.lg),
                if (_snapshot != null) _filters(_snapshot!),
                const SizedBox(height: PlanActSpacing.lg),
                if (_loading) const LinearProgressIndicator(),
                if (_error != null)
                  PlanActStateMessage(
                    message: _error!,
                    isError: true,
                    action: TextButton(
                      onPressed: _load,
                      child: Text(l.commonRetry),
                    ),
                  ),
                if (!_loading && _error == null && _results != null)
                  ..._content().expand(
                    (w) => [const SizedBox(height: PlanActSpacing.lg), w],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
