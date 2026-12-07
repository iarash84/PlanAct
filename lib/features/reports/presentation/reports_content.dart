import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/classification/presentation/tag_controls.dart';
import 'package:planact/features/finance/presentation/transaction_direction.dart';
import 'package:planact/features/finance/presentation/transaction_card.dart';
import 'package:planact/features/reports/presentation/report_movement_list.dart';
import 'package:planact/features/reports/presentation/report_outcome_chart.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/core/money/money_input_formatter.dart';
import 'package:flutter/material.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/presentation/persian_money_text.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/actuals/domain/actual.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/domain/financial_expectation.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/reports/presentation/report_bar_chart.dart';
import 'package:planact/features/reports/presentation/financial_report_chart.dart';
import 'package:planact/features/reports/domain/financial_chart_projections.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';
import 'package:planact/features/scheduling/presentation/occurrence_status_label.dart';
import 'package:planact/features/sessions/domain/entitlement.dart';

/// Read-only rendering; loading, filter drafts and navigation belong to the page.
@immutable
class ReportsContent {
  const ReportsContent({
    required this.report,
    required this.data,
    required this.kind,
    required this.filter,
    required this.grouping,
    required this.now,
    required this.generation,
    required this.onGroupingChanged,
    this.onOpenCommitment,
    this.onOpenTransaction,
  });
  final PersonalReport report;
  final ReportSnapshot data;
  final PersonalReportKind kind;
  final ReportFilter filter;
  final ReportGrouping grouping;
  final DateTime now;
  final int generation;
  final ValueChanged<ReportGrouping> onGroupingChanged;
  final Future<void> Function(Commitment)? onOpenCommitment;
  final Future<void> Function(StableId)? onOpenTransaction;
  bool get _combined => const [
    PersonalReportKind.overview,
    PersonalReportKind.topic,
    PersonalReportKind.attention,
  ].contains(kind);
  String _date(Object value) {
    final date = JalaliDate.fromDateTime(reportDate(value));
    return '${PersianDateFormatter.shortDate(date)} ${PersianNumbers.format(date.year)}';
  }

  String _money(BuildContext context, int amount, String? currency) =>
      currency == null
      ? PersianCopy.inboxPageAmountMessage(
          (PersianNumbers.format(
            MoneyInputFormatter.groupText(amount.toString()),
          )).toString(),
        )
      : PersianMoneyText.amount(
          amount,
          currency,
          unit: MoneyUnitScope.of(context),
        );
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
    onChanged: changed,
  );

  List<Widget> build(BuildContext context) {
    final widgets = <Widget>[];
    if (kind == PersonalReportKind.overview ||
        kind == PersonalReportKind.cashFlow) {
      widgets.addAll(_cashCharts(context, report, data));
    }
    if (_combined ||
        [
          PersonalReportKind.performance,
          PersonalReportKind.upcoming,
          PersonalReportKind.changes,
        ].contains(kind)) {
      widgets.add(const Text(PersianCopy.reportsPageContentMessage));
      final resolved = report.occurrences.where((r) => r.resolved).length;
      widgets.add(ReportOutcomeChart(rows: report.occurrences));
      widgets.add(
        Text(
          PersianCopy.reportsPageContentMessage2(
            (PersianNumbers.format(report.occurrences.length)).toString(),
            (PersianNumbers.format(resolved)).toString(),
          ),
        ),
      );
      for (final status in OccurrenceStatus.values) {
        final rows = report.occurrences
            .where((r) => r.occurrence.status == status)
            .toList();
        if (rows.isNotEmpty) {
          widgets.add(
            _section(
              '${occurrenceStatusLabel(status)}: ${PersianNumbers.format(rows.length)}',
              rows.map((row) => _occurrenceTile(context, row)).toList(),
            ),
          );
        }
      }
      if (report.occurrences.isEmpty) {
        widgets.add(const Text(PersianCopy.reportsPageContentMessage3));
      }
    }
    if (_combined || kind == PersonalReportKind.cashFlow) {
      widgets.add(const Text(PersianCopy.reportsPageContentMessage4));
      if (filter.tagSource == ReportTagSource.relatedAllocation ||
          filter.commitmentId != null ||
          filter.cycleId != null) {
        widgets.add(const Text(PersianCopy.reportsPageContentMessage5));
      }
      for (final total in report.cashTotals.entries) {
        final rows = report.movements
            .where(
              (m) =>
                  m.entry.amount.currency == total.key &&
                  [
                    AccountEntryType.income,
                    AccountEntryType.expense,
                    AccountEntryType.refund,
                  ].contains(m.cashType),
            )
            .toList();
        widgets.add(
          _section(
            PersianCopy.reportsPageContentMessage6((total.key).toString()),
            [
              Text(
                PersianCopy.financePageBuildSummaryChildren2(
                  (_money(context, total.value.incoming, total.key)).toString(),
                ),
              ),
              Text(
                PersianCopy.financePageBuildSummaryChildren3(
                  (_money(context, total.value.outgoing, total.key)).toString(),
                ),
              ),
              Text(
                PersianCopy.financePageBuildSummaryChildren4(
                  (_money(context, total.value.net, total.key)).toString(),
                ),
              ),
              _movementList(context, 'cash:${total.key}', rows, data),
            ],
            expanded: true,
          ),
        );
      }
      if (report.cashTotals.isEmpty) {
        widgets.add(const Text(PersianCopy.reportsPageContentMessage9));
      }
      widgets.add(
        _select<ReportGrouping>(
          PersianCopy.reportsPageContentMessage10,
          grouping,
          const {
            ReportGrouping.day: PersianCopy.reportsPageContentMessage11,
            ReportGrouping.month: PersianCopy.reportsPageContentMessage12,
            ReportGrouping.category: PersianCopy.financePageBuildFiltersHint2,
            ReportGrouping.account: PersianCopy.quickAddSheetBuildLabelText,
          },
          (v) => onGroupingChanged(v ?? ReportGrouping.month),
        ),
      );
      final groups = <String, List<ReportMovement>>{};
      for (final m in report.movements) {
        if (![
          AccountEntryType.income,
          AccountEntryType.expense,
          AccountEntryType.refund,
        ].contains(m.cashType)) {
          continue;
        }
        final jalali = JalaliDate.fromDateTime(m.entry.occurredAt.toLocal());
        final label = switch (grouping) {
          ReportGrouping.day => _date(m.entry.occurredAt),
          ReportGrouping.month => PersianDateFormatter.month(jalali),
          ReportGrouping.category =>
            m.category ?? PersianCopy.financeReportsKeyMessage,
          ReportGrouping.account =>
            data.accounts
                    .where((a) => a.id == m.entry.accountId)
                    .firstOrNull
                    ?.name ??
                PersianCopy.quickAddSheetBuildLabelText,
        };
        (groups['$label — ${m.entry.amount.currency}'] ??= []).add(m);
      }
      for (final currency in report.cashTotals.keys) {
        final values = <String, int>{};
        for (final group in groups.entries) {
          if (group.value.first.entry.amount.currency != currency) continue;
          final total = ReportCashTotal();
          for (final movement in group.value) {
            total.add(movement);
          }
          values[group.key] = total.net;
        }
        widgets.add(
          _moneyChart(
            context,
            PersianCopy.reportsPageContentMessage13((currency).toString()),
            currency,
            values,
          ),
        );
      }
      for (final group in groups.entries) {
        final total = ReportCashTotal();
        for (final m in group.value) {
          total.add(m);
        }
        widgets.add(
          _section(
            PersianCopy.reportsPageContentMessage14(
              (group.key).toString(),
              (_money(
                context,
                total.net,
                group.value.first.entry.amount.currency,
              )).toString(),
            ),
            [
              _moneyChart(
                context,
                PersianCopy.reportsPageContentMessage15,
                group.value.first.entry.amount.currency,
                {
                  PersianCopy.financePageBuildFiltersItems2: total.incoming,
                  PersianCopy.financePageBuildFiltersItems3: total.outgoing,
                  PersianCopy.reportsPageContentMessage8: total.net,
                },
              ),
              _movementList(
                context,
                'group:$grouping:${group.key}',
                group.value,
                data,
              ),
            ],
          ),
        );
      }
    }
    if (_combined ||
        [
          PersonalReportKind.settlement,
          PersonalReportKind.recurringFinance,
          PersonalReportKind.upcoming,
        ].contains(kind)) {
      widgets.add(const Text(PersianCopy.reportsPageContentMessage16));
      final groups = <String, List<ReportSettlement>>{};
      for (final s in report.settlements) {
        if (kind == PersonalReportKind.recurringFinance &&
            !isRecurringExpense(s)) {
          continue;
        }
        final key = PersianCopy.reportsPageFiltersChildren7(
          (s.expectation.direction == FinancialExpectationDirection.incoming
                  ? PersianCopy.financePageResultCategory
                  : PersianCopy.reportsPageFiltersChildren12)
              .toString(),
          (s.expectation.currency ?? PersianCopy.smsReviewEditorBuildChildren3)
              .toString(),
        );
        (groups[key] ??= []).add(s);
      }
      for (final group in groups.entries) {
        final expected = group.value.fold(
          0,
          (sum, s) => sum + s.expectation.amount,
        );
        final remaining = group.value.fold(0, (sum, s) => sum + s.remaining);
        final allocated = group.value.fold(0, (sum, s) => sum + s.allocated);
        final currency = group.value.first.expectation.currency;
        widgets.add(
          _section(group.key, [
            FinancialReportChart(
              title: PersianCopy.reportsPageContentTitle2,
              labels: const [PersianCopy.reportsPageContentLabels],
              style: FinancialChartStyle.stacked,
              format: (v) => _money(context, v, currency),
              series: [
                for (final state in FinancialDueState.values)
                  FinancialChartSeries(
                    switch (state) {
                      FinancialDueState.settled =>
                        PersianCopy.reportsPageFinancialDueStateSettled,
                      FinancialDueState.partial =>
                        PersianCopy.reportsPageFinancialDueStatePartial,
                      FinancialDueState.pending =>
                        PersianCopy.reportsPageFinancialDueStatePending,
                      FinancialDueState.overdue =>
                        PersianCopy.reportsPageFinancialDueStateOverdue,
                    },
                    [
                      group.value
                          .where((s) => financialDueState(s, now) == state)
                          .fold<int>(
                            0,
                            (sum, s) =>
                                sum +
                                (state == FinancialDueState.settled
                                    ? s.expectation.amount
                                    : s.remaining),
                          ),
                    ],
                  ),
              ],
            ),
            if (kind == PersonalReportKind.recurringFinance)
              ..._recurringCharts(context, group.value, currency),
            for (final state in FinancialDueState.values)
              Text(
                PersianCopy.reportsPageContentMessage17(
                  (switch (state) {
                    FinancialDueState.settled =>
                      PersianCopy.reportsPageFinancialDueStateSettled,
                    FinancialDueState.partial =>
                      PersianCopy.reportsPageFinancialDueStatePartial2,
                    FinancialDueState.pending =>
                      PersianCopy.reportsPageFinancialDueStatePending,
                    FinancialDueState.overdue =>
                      PersianCopy.reportsPageFinancialDueStateOverdue,
                  }).toString(),
                  (PersianNumbers.format(
                    group.value
                        .where((s) => financialDueState(s, now) == state)
                        .length,
                  )).toString(),
                ),
              ),
            _moneyChart(
              context,
              PersianCopy.reportsPageContentMessage18,
              currency,
              {
                PersianCopy.reportsPageContentMessage19: expected,
                PersianCopy.reportsPageContentMessage20: allocated,
                PersianCopy.reportsPageContentMessage21: remaining,
              },
            ),
            Text(
              PersianCopy.reportsPageContentMessage22(
                (_money(context, expected, currency)).toString(),
                (_money(context, allocated, currency)).toString(),
                (_money(context, remaining, currency)).toString(),
              ),
            ),
            for (final s in group.value)
              ListTile(
                title: Text(s.row.commitment.title),
                subtitle: Text(
                  PersianCopy.reportsPageContentSubtitle2(
                    (_date(s.row.occurrence.currentScheduledAt)).toString(),
                    (_settlementLabel(s.state)).toString(),
                    (_money(
                      context,
                      s.expectation.amount,
                      currency,
                    )).toString(),
                    (_money(context, s.remaining, currency)).toString(),
                    (s.excess > 0
                            ? PersianCopy.reportsPageContentSubtitle(
                                (_money(
                                  context,
                                  s.excess,
                                  currency,
                                )).toString(),
                              )
                            : '')
                        .toString(),
                  ),
                ),
                onTap: onOpenCommitment == null
                    ? null
                    : () => onOpenCommitment!(s.row.commitment),
              ),
          ], expanded: true),
        );
      }
      if (groups.isEmpty) {
        widgets.add(const Text(PersianCopy.reportsPageContentMessage23));
      }
    }
    if (kind == PersonalReportKind.packages ||
        kind == PersonalReportKind.topic) {
      widgets.add(
        Text(
          PersianCopy.reportsPageContentMessage24(
            (_date(filter.to)).toString(),
          ),
        ),
      );
      for (final p in report.packages) {
        widgets.add(
          _section(
            PersianCopy.reportsPageContentMessage25(
              (p.commitment.title).toString(),
              (_date(p.plan.validFrom)).toString(),
            ),
            [
              if (p.hasRecordedGrant)
                ReportBarChart(
                  title: PersianCopy.reportsPageContentTitle3,
                  data: [
                    for (final e in {
                      PersianCopy.reportsPageContentData: p.balance.granted,
                      PersianCopy.reportsPageContentData2: p.balance.consumed,
                      PersianCopy.reportsPageContentMessage21:
                          p.balance.remaining,
                    }.entries)
                      ReportBarDatum(
                        e.key,
                        e.value,
                        '${PersianNumbers.format(e.value)} ${_unit(p.plan.unitType)}',
                      ),
                  ],
                ),
              Text(
                PersianCopy.reportsPageContentMessage26(
                  (PersianNumbers.format(p.plan.totalUnits)).toString(),
                  (_unit(p.plan.unitType)).toString(),
                ),
              ),
              if (p.hasRecordedGrant)
                Text(
                  PersianCopy.reportsPageContentMessage27(
                    (PersianNumbers.format(p.balance.granted)).toString(),
                    (PersianNumbers.format(p.balance.consumed)).toString(),
                    (PersianNumbers.format(p.balance.remaining)).toString(),
                    (_unit(p.plan.unitType)).toString(),
                  ),
                ),
              if (!p.hasRecordedGrant)
                const Text(PersianCopy.reportsPageContentMessage28),
              Text(
                PersianCopy.reportsPageContentMessage30(
                  (p.plan.plannedExpiry == null
                          ? PersianCopy.reportsPageContentMessage29
                          : _date(p.plan.plannedExpiry!))
                      .toString(),
                ),
              ),
              if (p.plan.plannedExpiry != null &&
                  reportDate(p.plan.plannedExpiry!).isBefore(filter.to))
                const Text(PersianCopy.reportsPageContentMessage31),
              Text(
                PersianCopy.reportsPageContentMessage34(
                  (p.cycle.plannedEndDate == null
                          ? PersianCopy.reportsPageContentMessage32
                          : _date(p.cycle.plannedEndDate!))
                      .toString(),
                  (p.cycle.actualEndDate == null
                          ? PersianCopy.reportsPageContentMessage33
                          : _date(p.cycle.actualEndDate!))
                      .toString(),
                ),
              ),
              if (p.movements.isEmpty)
                const Text(PersianCopy.reportsPageContentMessage35),
              for (final e in p.movements)
                ListTile(
                  title: Text(
                    '${_ledgerLabel(e.type)}: ${PersianNumbers.format(e.units)} ${_unit(p.plan.unitType)}',
                  ),
                  subtitle: Text(
                    PersianCopy.weekTimelineViewAgendaDelegate2(
                      (_date(e.occurredAt)).toString(),
                      (e.note == null
                              ? ''
                              : PersianCopy.reportsPageContentSubtitle3(
                                  (e.note).toString(),
                                ))
                          .toString(),
                    ),
                  ),
                ),
            ],
            expanded: true,
          ),
        );
      }
      if (report.packages.isEmpty) {
        widgets.add(const Text(PersianCopy.reportsPageContentMessage36));
      }
    }
    if (kind == PersonalReportKind.upcoming) {
      widgets.add(
        ReportBarChart(
          title: PersianCopy.reportsPageContentTitle4,
          data: [
            ReportBarDatum(
              PersianCopy.reportsPageContentData3,
              report.occurrences.length,
              PersianNumbers.format(report.occurrences.length),
            ),
            ReportBarDatum(
              PersianCopy.reportsPageContentData4,
              report.previews.length,
              PersianNumbers.format(report.previews.length),
            ),
          ],
        ),
      );
      widgets.add(
        _section(
          PersianCopy.reportsPageContentMessage37(
            (PersianNumbers.format(report.previews.length)).toString(),
          ),
          [
            const Text(PersianCopy.reportsPageContentMessage38),
            for (final p in report.previews)
              ListTile(
                title: Text(
                  data.commitments
                      .where((c) => c.id == p.commitmentId)
                      .first
                      .title,
                ),
                subtitle: Text(
                  PersianCopy.reportsPageContentSubtitle4(
                    (_date(p.slot.date)).toString(),
                  ),
                ),
              ),
          ],
          expanded: true,
        ),
      );
      if (report.previews.isNotEmpty) {
        widgets.add(const Text(PersianCopy.reportsPageContentMessage39));
      }
    }
    if (kind == PersonalReportKind.attention) {
      widgets.add(
        ReportBarChart(
          title: PersianCopy.reportsPageContentTitle5,
          data: [
            ReportBarDatum(
              PersianCopy.reportsPageContentData5,
              report.occurrences.length,
              PersianNumbers.format(report.occurrences.length),
            ),
            ReportBarDatum(
              PersianCopy.reportsPageContentData6,
              report.unreviewed.length,
              PersianNumbers.format(report.unreviewed.length),
            ),
          ],
        ),
      );
      widgets.add(
        _section(
          PersianCopy.reportsPageContentMessage40(
            (PersianNumbers.format(report.unreviewed.length)).toString(),
          ),
          [
            _movementList(
              context,
              'unreviewed',
              report.movements
                  .where((m) => report.unreviewed.containsKey(m.entry.id))
                  .toList(),
              data,
              detail: (m) => PersianCopy.reportsPageContentSubtitle5(
                _money(
                  context,
                  report.unreviewed[m.entry.id]!.remainderMinorUnits,
                  m.entry.amount.currency,
                ),
                _date(m.entry.occurredAt),
              ),
            ),
          ],
          expanded: true,
        ),
      );
    }
    if (kind == PersonalReportKind.accounts) {
      widgets.add(const Text(PersianCopy.reportsPageContentMessage41));
      for (final a in report.accounts) {
        widgets.add(
          _section(a.account.name, [
            _moneyChart(
              context,
              PersianCopy.reportsPageContentMessage42,
              a.account.currency,
              {
                PersianCopy.reportsPageContentMessage43: a.opening,
                PersianCopy.reportsPageContentMessage44: a.movement,
                PersianCopy.reportsPageContentMessage45: a.closing,
              },
            ),
            FinancialReportChart(
              title: PersianCopy.reportsPageContentTitle7,
              style: FinancialChartStyle.line,
              labels: accountBalanceSeries(
                data,
                a.account.id,
                filter,
              ).map((p) => _date(p.date)).toList(),
              series: [
                FinancialChartSeries(
                  PersianCopy.reportsPageContentSeries,
                  accountBalanceSeries(
                    data,
                    a.account.id,
                    filter,
                  ).map((p) => p.amount).toList(),
                ),
              ],
              format: (v) => _money(context, v, a.account.currency),
            ),
            Text(
              PersianCopy.reportsPageContentMessage46(
                (_money(context, a.opening, a.account.currency)).toString(),
              ),
            ),
            Text(
              PersianCopy.reportsPageContentMessage47(
                (_money(context, a.movement, a.account.currency)).toString(),
              ),
            ),
            Text(
              PersianCopy.reportsPageContentMessage48(
                (_money(context, a.closing, a.account.currency)).toString(),
              ),
            ),
            const Text(PersianCopy.reportsPageContentMessage49),
            _movementList(
              context,
              'account:${a.account.id}',
              report.movements
                  .where((m) => m.entry.accountId == a.account.id)
                  .toList(),
              data,
            ),
          ], expanded: true),
        );
      }
      if (report.accounts.isEmpty) {
        widgets.add(const Text(PersianCopy.reportsPageContentMessage50));
      }
    }
    return widgets;
  }

  List<Widget> _cashCharts(
    BuildContext context,
    PersonalReport report,
    ReportSnapshot data,
  ) {
    final previousFilter = precedingPeriod(filter);
    final previous = buildPersonalReport(
      data,
      previousFilter,
      kind: PersonalReportKind.cashFlow,
      now: now,
    );
    final result = <Widget>[];
    if (report.cashTotals.isEmpty && previous.cashTotals.isEmpty) {
      result.add(
        FinancialReportChart(
          title: PersianCopy.reportsPageCashChartsTitle2(
            filter.currency ?? 'IRR',
          ),
          style: FinancialChartStyle.grouped,
          horizontalGrouped: true,
          labels: const [],
          series: const [
            FinancialChartSeries(PersianCopy.financePageBuildFiltersItems2, []),
            FinancialChartSeries(PersianCopy.financePageBuildFiltersItems3, []),
          ],
          format: (value) => _money(context, value, filter.currency ?? 'IRR'),
        ),
      );
    }
    for (final currency in {
      ...report.cashTotals.keys,
      ...previous.cashTotals.keys,
    }) {
      final months = monthlyCashTotals(report.movements, currency, filter);
      final keys = months.keys.toList()..sort();
      result.add(
        FinancialReportChart(
          title: PersianCopy.reportsPageCashChartsTitle2((currency).toString()),
          style: FinancialChartStyle.grouped,
          horizontalGrouped: true,
          labels: keys.map((key) {
            final parts = key.split('-').map(int.parse).toList();
            return PersianDateFormatter.month(
              JalaliDate(parts[0], parts[1], 1),
            );
          }).toList(),
          series: [
            FinancialChartSeries(
              PersianCopy.financePageBuildFiltersItems2,
              keys.map((k) => months[k]!.incoming).toList(),
            ),
            FinancialChartSeries(
              PersianCopy.financePageBuildFiltersItems3,
              keys.map((k) => months[k]!.outgoing).toList(),
            ),
          ],
          format: (v) => _money(context, v, currency),
        ),
      );
      for (final type in [AccountEntryType.expense, AccountEntryType.income]) {
        final distribution = directReportTagAmounts(
          report.movements,
          data,
          currency,
          type,
        );
        final l10n = planActL10n(context);
        ReportBarChart bars(List<ReportDirectTagAmount> groups, String title) =>
            ReportBarChart(
              title: title,
              maximumMagnitude: distribution.maximumMagnitude,
              signedAxis: distribution.signedAxis,
              data: [
                for (final group in groups)
                  ReportBarDatum(
                    group.label,
                    group.minorUnits,
                    _money(context, group.minorUnits, currency),
                  ),
              ],
            );
        result.add(
          Column(
            key: ValueKey('report-direct-tags:${type.name}:$currency'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${type == AccountEntryType.expense ? l10n.reportsDirectTagExpense : l10n.reportsDirectTagIncome} ($currency)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                '${l10n.reportsDirectTagTotal}: ${_money(context, distribution.total, currency)}',
              ),
              Text(l10n.reportsDirectTagOverlap),
              bars(distribution.leading, ''),
              if (distribution.untagged != null)
                bars([distribution.untagged!], ''),
              if (distribution.remaining.isNotEmpty)
                ExpansionTile(
                  key: PageStorageKey(
                    'report-direct-tag-details:${type.name}:$currency',
                  ),
                  title: Text(
                    '${l10n.reportsDirectTagRemaining} (${PersianNumbers.format(distribution.remaining.length)})',
                  ),
                  children: [bars(distribution.remaining, '')],
                ),
            ],
          ),
        );
      }
    }
    final comparisonHeader = <Widget>[
      Text(
        PersianCopy.reportsPageResultMessage(
          (_date(previousFilter.from)).toString(),
          (_date(previousFilter.to)).toString(),
        ),
      ),
    ];
    result.addAll(comparisonHeader);
    for (final currency in {
      ...report.cashTotals.keys,
      ...previous.cashTotals.keys,
    }) {
      final current = report.cashTotals[currency] ?? ReportCashTotal();
      final old = previous.cashTotals[currency] ?? ReportCashTotal();
      result.add(
        FinancialReportChart(
          title: PersianCopy.reportsPageCashChartsTitle((currency).toString()),
          style: FinancialChartStyle.grouped,
          labels: const [
            PersianCopy.reportsPageCashChartsLabels,
            PersianCopy.reportsPageCashChartsLabels2,
          ],
          series: [
            FinancialChartSeries(PersianCopy.financePageBuildFiltersItems2, [
              old.incoming,
              current.incoming,
            ]),
            FinancialChartSeries(PersianCopy.financePageBuildFiltersItems3, [
              old.outgoing,
              current.outgoing,
            ]),
            FinancialChartSeries(PersianCopy.reportsPageContentMessage8, [
              old.net,
              current.net,
            ]),
          ],
          format: (v) => _money(context, v, currency),
        ),
      );
    }
    return result;
  }

  List<Widget> _recurringCharts(
    BuildContext context,
    List<ReportSettlement> rows,
    String? currency,
  ) {
    final months = recurringSettlementMonths(rows);
    final keys = months.keys.toList()..sort();
    return [
      const Text(PersianCopy.reportsPageRecurringChartsMessage),
      FinancialReportChart(
        title: PersianCopy.reportsPageRecurringChartsTitle,
        style: FinancialChartStyle.line,
        positions: keys.map((key) {
          final parts = key.split('-').map(int.parse).toList();
          return parts[0] * 12 + parts[1];
        }).toList(),
        labels: keys.map(PersianNumbers.format).toList(),
        series: [
          FinancialChartSeries(
            PersianCopy.reportsPageContentMessage19,
            keys
                .map(
                  (k) => months[k]!.fold<int>(
                    0,
                    (a, s) => a + s.expectation.amount,
                  ),
                )
                .toList(),
          ),
          FinancialChartSeries(
            PersianCopy.reportsPageRecurringChartsSeries,
            keys
                .map((k) => months[k]!.fold<int>(0, (a, s) => a + s.allocated))
                .toList(),
          ),
        ],
        format: (v) => _money(context, v, currency),
      ),
    ];
  }

  Widget _moneyChart(
    BuildContext context,
    String title,
    String? currency,
    Map<String, int> values,
  ) => ReportBarChart(
    title: title,
    data: [
      for (final entry in values.entries)
        ReportBarDatum(
          entry.key,
          entry.value,
          _money(context, entry.value, currency),
        ),
    ],
  );

  Widget _section(
    String title,
    List<Widget> children, {
    bool expanded = false,
  }) => ExpansionTile(
    key: PageStorageKey('report-section:$title'),
    title: Text(title),
    initiallyExpanded: expanded,
    childrenPadding: const EdgeInsets.all(PlanActSpacing.md),
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: PlanActSpacing.md,
        children: children,
      ),
    ],
  );
  Widget _occurrenceTile(BuildContext context, ReportOccurrence r) => ListTile(
    title: Text(r.commitment.title),
    subtitle: Text(
      PersianCopy.reportsPageOccurrenceTileSubtitle4(
        (_date(r.occurrence.currentScheduledAt)).toString(),
        (occurrenceStatusLabel(r.occurrence.status)).toString(),
        (r.actual == null || r.actual!.outcome == ActualOutcome.reopened
                ? PersianCopy.reportsPageOccurrenceTileSubtitle
                : '\n${_outcome(r.actual!.outcome)}')
            .toString(),
        (kind == PersonalReportKind.changes
                ? PersianCopy.reportsPageOccurrenceTileSubtitle2(
                    (_date(r.occurrence.originalScheduledAt)).toString(),
                  )
                : '')
            .toString(),
        (r.commitment.status == CommitmentStatus.archived
                ? PersianCopy.reportsPageOccurrenceTileSubtitle3
                : '')
            .toString(),
      ),
    ),
    onTap: onOpenCommitment == null
        ? null
        : () => onOpenCommitment!(r.commitment),
  );
  Widget _movementList(
    BuildContext context,
    String section,
    List<ReportMovement> movements,
    ReportSnapshot data, {
    String Function(ReportMovement)? detail,
  }) => ReportMovementList(
    key: ValueKey('$generation:$kind:$section'),
    movements: movements,
    itemBuilder: (m) =>
        _movementTile(context, m, data, detail: detail?.call(m)),
  );

  Widget _movementTile(
    BuildContext context,
    ReportMovement m,
    ReportSnapshot data, {
    String? detail,
  }) {
    final labels = data.tags
        .where(
          (tag) => (data.entryTags[m.entry.id] ?? const <StableId>{}).contains(
            tag.id,
          ),
        )
        .map((tag) => tag.label)
        .toList();
    final onTap =
        onOpenTransaction == null ||
            ![
              AccountEntryType.income,
              AccountEntryType.expense,
            ].contains(m.entry.type)
        ? null
        : () => onOpenTransaction!(m.entry.id);
    final theme = Theme.of(context);
    final secondaryStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final description = m.entry.note ?? m.entry.category;
    final accountName =
        data.accounts
            .where((a) => a.id == m.entry.accountId)
            .firstOrNull
            ?.name ??
        PersianCopy.quickAddSheetBuildLabelText;
    return TransactionCard(
      key: ValueKey('report-transaction:${m.entry.id}'),
      entry: m.entry,
      label: transactionLabel(m.entry),
      amount: _money(context, m.minorUnits, m.entry.amount.currency),
      onTap: onTap,
      children: [
        if (description != null && description.trim().isNotEmpty)
          Text(description, style: theme.textTheme.bodyLarge),
        DefaultTextStyle.merge(
          style: secondaryStyle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: PlanActSpacing.sm,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: theme.textTheme.bodyLarge?.fontSize,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: PlanActSpacing.sm),
                  Expanded(child: Text(accountName)),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: theme.textTheme.bodyLarge?.fontSize,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: PlanActSpacing.sm),
                  Expanded(child: Text(_date(m.entry.occurredAt))),
                ],
              ),
            ],
          ),
        ),
        if (detail != null) Text(detail, style: theme.textTheme.bodyMedium),
        if (labels.isNotEmpty) TagLabels(labels: labels),
      ],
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
String _unit(EntitlementUnitType unit) => switch (unit) {
  EntitlementUnitType.session =>
    PersianCopy.reportsPageEntitlementUnitTypeSession,
  EntitlementUnitType.hour => PersianCopy.reportsPageEntitlementUnitTypeHour,
  EntitlementUnitType.visit => PersianCopy.reportsPageEntitlementUnitTypeVisit,
  EntitlementUnitType.credit =>
    PersianCopy.reportsPageEntitlementUnitTypeCredit,
};
String _ledgerLabel(EntitlementEntryType type) => switch (type) {
  EntitlementEntryType.grant =>
    PersianCopy.reportsPageEntitlementEntryTypeGrant,
  EntitlementEntryType.consume =>
    PersianCopy.reportsPageEntitlementEntryTypeConsume,
  EntitlementEntryType.restore => PersianCopy.inboxPageRejectLabel,
  EntitlementEntryType.adjustment =>
    PersianCopy.reportsPageEntitlementEntryTypeAdjustment,
  EntitlementEntryType.expire =>
    PersianCopy.reportsPageEntitlementEntryTypeExpire,
  EntitlementEntryType.refund =>
    PersianCopy.reportsPageEntitlementEntryTypeRefund,
};
String _outcome(ActualOutcome outcome) => switch (outcome) {
  ActualOutcome.completed => PersianCopy.occurrenceCompleted,
  ActualOutcome.attended => PersianCopy.reportsPageActualOutcomeAttended,
  ActualOutcome.cancelled => PersianCopy.reportsPageActualOutcomeCancelled,
  ActualOutcome.missed => PersianCopy.reportsPageActualOutcomeMissed,
  ActualOutcome.noShow => PersianCopy.occurrenceSkipped,
  ActualOutcome.partial => PersianCopy.reportsPageActualOutcomePartial,
  ActualOutcome.reopened => PersianCopy.reportsPageActualOutcomeReopened,
};
