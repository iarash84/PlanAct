import 'package:drift/drift.dart';
import 'package:planact/features/classification/data/drift_primary_report_tag_repository.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/reconciliation/domain/reconciliation.dart';
import 'package:planact/features/reports/domain/temporal_financial_analysis.dart';
import 'package:planact/core/application/command_gate.dart';
import 'package:planact/core/database/app_database.dart' as db;
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/reconciliation/data/drift_commitment_association_repository.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/actuals/data/drift_actual_repository.dart';
import 'package:planact/features/classification/data/drift_tag_repository.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/commitments/data/drift_commitment_plan_repository.dart';
import 'package:planact/features/commitments/domain/commitment_cycle.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/data/drift_financial_expectation_repository.dart';
import 'package:planact/features/reconciliation/domain/relationship_review.dart';
import 'package:planact/features/reports/application/reports_reader.dart';
import 'package:planact/features/reports/domain/personal_reports.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/sessions/domain/entitlement.dart';

class DriftReportsReader
    implements ReportsReader, TemporalReportsReader, CommandGateProvider {
  DriftReportsReader(this.database);
  final db.AppDatabase database;
  @override
  CommandGate? get commandGate => CommandGate.forOwner(database);

  @override
  Future<ReportSnapshot> read(
    ReportFilter filter, {
    required DateTime now,
    bool includePreviews = false,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      if (filter.dayCount > 366) {
        throw ArgumentError('Report range exceeds 366 days');
      }
      final commitments = await DriftCommitmentRepository(database).list();
      final finance = DriftFinanceRepository(database);
      final expectations = DriftFinancialExpectationRepository(database);
      final entries = await finance.listEntries();
      final primaryTags = await DriftPrimaryReportTagRepository(database)
          .loadMany(entries.map((entry) => entry.id.value));
      final cycleRows = await database.select(database.commitmentCycles).get();
      final occurrenceRows = await database.select(database.occurrences).get();
      final planRows = await database.select(database.entitlementPlans).get();
      final ledgerRows = await database
          .select(database.entitlementLedgerEntries)
          .get();
      final reviewRows = await database
          .select(database.relationshipReviews)
          .get();
      final commitmentLinks = await database
          .select(database.commitmentTags)
          .get();
      final entryLinks = await database.select(database.accountEntryTags).get();
      final commitmentTags = <StableId, Set<StableId>>{};
      for (final link in commitmentLinks) {
        (commitmentTags[StableId.parse(link.commitmentId)] ??= {}).add(
          StableId.parse(link.tagId),
        );
      }
      final entryTags = <StableId, Set<StableId>>{};
      for (final link in entryLinks) {
        (entryTags[StableId.parse(link.accountEntryId)] ??= {}).add(
          StableId.parse(link.tagId),
        );
      }
      final previews = <ReportPreview>[];
      final today = LocalDate.fromDateTime(now.toLocal());
      var start = LocalDate.fromDateTime(filter.from);
      final end = LocalDate.fromDateTime(filter.endExclusive);
      if (start.compareTo(today) < 0) start = today;
      final plans = DriftCommitmentPlanRepository(database);
      while (includePreviews && start.compareTo(end) < 0) {
        final chunkEnd = start.addDays(31).compareTo(end) > 0
            ? end
            : start.addDays(31);
        final range = await plans.loadPlannedRange(start, chunkEnd, today);
        for (final entry in range.preview.entries) {
          previews.addAll(
            entry.value.map(
              (slot) => ReportPreview(StableId.parse(entry.key), slot),
            ),
          );
        }
        start = chunkEnd;
      }
      return ReportSnapshot(
        associations: await DriftCommitmentAssociationRepository(database)
            .listAssociations(),
        commitments: commitments,
        cycles: cycleRows
            .map(
              (r) => CommitmentCycle(
                id: StableId.parse(r.id),
                commitmentId: StableId.parse(r.commitmentId),
                cycleType: CommitmentCycleType.values[r.cycleType],
                startDate: r.startDate,
                plannedEndDate: r.plannedEndDate,
                actualEndDate: r.actualEndDate,
                targetUnits: r.targetUnits,
                consumedUnits: r.consumedUnits,
                completionRule: CompletionRule.values[r.completionRule],
                status: CommitmentCycleStatus.values[r.status],
              ),
            )
            .toList(),
        occurrences: occurrenceRows
            .map(
              (r) => Occurrence(
                id: StableId.parse(r.id),
                cycleId: StableId.parse(r.cycleId),
                scheduleDefinitionId: StableId.parse(r.scheduleDefinitionId),
                occurrenceKey: r.occurrenceKey,
                originalScheduledAt: _value(r.originalScheduledValue),
                currentScheduledAt: _value(r.currentScheduledValue),
                status: OccurrenceStatus.values[r.status],
                isManualOverride: r.isManualOverride,
              ),
            )
            .toList(),
        actuals: await DriftActualRepository(database).list(),
        accounts: await finance.listAccounts(),
        entries: entries,
        primaryReportTagIds: {
          for (final state in primaryTags.values)
            state.transactionId: state.tagId,
        },
        expectations: await expectations.listExpectations(),
        matches: await expectations.listMatches(),
        reviews: reviewRows
            .map(
              (r) => RelationshipReviewEntry(
                id: StableId.parse(r.id),
                transactionId: StableId.parse(r.transactionId),
                revision: r.revision,
                decision: RelationshipReviewDecision.values[r.decision],
                transactionAmount: Money(
                  minorUnits: r.minorUnits,
                  currency: r.currency,
                ),
                allocationFingerprint: r.allocationFingerprint,
                allocationHistoryFingerprint: r.allocationHistoryFingerprint,
                remainderMinorUnits: r.remainderMinorUnits,
                recordedAt: r.recordedAt,
              ),
            )
            .toList(),
        entitlements: planRows
            .map(
              (r) => EntitlementPlan(
                id: StableId.parse(r.id),
                cycleId: StableId.parse(r.cycleId),
                totalUnits: r.totalUnits,
                unitType: EntitlementUnitType.values[r.unitType],
                validFrom: r.validFrom,
                plannedExpiry: r.plannedExpiry,
                autoExtend: r.autoExtend,
              ),
            )
            .toList(),
        ledger: ledgerRows
            .map(
              (r) => EntitlementLedgerEntry(
                id: StableId.parse(r.id),
                planId: StableId.parse(r.planId),
                type: EntitlementEntryType.values[r.type],
                units: r.units,
                occurredAt: r.occurredAt,
                referenceId: r.referenceId == null
                    ? null
                    : StableId.parse(r.referenceId!),
                note: r.note,
              ),
            )
            .toList(),
        tags: await DriftTagRepository(database).list(),
        commitmentTags: commitmentTags,
        entryTags: entryTags,
        previews: previews,
      );
    }),
  );

  @override
  Future<ReportSnapshot> readTemporal(
    ReportFilter filter, {
    required DateTime now,
  }) => CommandGate.runFor(
    this,
    () => database.transaction(() async {
      final range = TemporalRange(filter, now: now);
      final accountRows =
          await (database.select(database.financialAccounts)..where(
                (t) =>
                    (filter.accountId == null
                        ? const Constant(true)
                        : t.id.equals(filter.accountId!.value)) &
                    (filter.accountIds.isEmpty
                        ? const Constant(true)
                        : t.id.isIn(filter.accountIds.map((id) => id.value))) &
                    (filter.currency == null
                        ? const Constant(true)
                        : t.currency.equals(filter.currency!)),
              ))
              .get();
      final accounts = accountRows
          .map(
            (r) => FinancialAccount(
              id: StableId.parse(r.id),
              name: r.name,
              currency: r.currency,
              type: FinancialAccountType.values[r.type],
              status: FinancialAccountStatus.values[r.status],
            ),
          )
          .toList();
      if (range.isEmpty || accounts.isEmpty) {
        return ReportSnapshot(accounts: accounts);
      }
      final rows =
          await (database.select(database.accountEntries)..where(
                (t) =>
                    t.occurredAt.isBiggerOrEqualValue(range.from.toUtc()) &
                    t.occurredAt.isSmallerThanValue(
                      range.endExclusive.toUtc(),
                    ) &
                    t.accountId.isIn(accountRows.map((r) => r.id)) &
                    t.type.isIn([
                      AccountEntryType.income.index,
                      AccountEntryType.expense.index,
                      AccountEntryType.refund.index,
                      AccountEntryType.reversal.index,
                    ]) &
                    (filter.currency == null
                        ? const Constant(true)
                        : t.currency.equals(filter.currency!)),
              ))
              .get();
      final entries = {for (final r in rows) r.id: r};
      final originalIds = rows
          .where((r) => r.type == AccountEntryType.reversal.index)
          .map((r) => r.referenceId)
          .whereType<String>()
          .toSet();
      for (final batch in _batches(originalIds)) {
        for (final row in await (database.select(
          database.accountEntries,
        )..where((t) => t.id.isIn(batch))).get()) {
          entries[row.id] = row;
        }
      }
      final related =
          filter.tagSource == ReportTagSource.relatedAllocation ||
          filter.commitmentId != null ||
          filter.cycleId != null ||
          filter.commitmentKind != null ||
          filter.occurrenceStatus != null;
      // Outside-range reversals suppress allocations, but never contribute cash
      // outside their own date. Direct cash does not require this extra read.
      if (related) {
        for (final batch in _batches(rows.map((r) => r.id))) {
          for (final row
              in await (database.select(database.accountEntries)..where(
                    (t) =>
                        t.type.equals(AccountEntryType.reversal.index) &
                        t.referenceId.isIn(batch),
                  ))
                  .get()) {
            entries[row.id] = row;
          }
        }
      }
      final primaryTags = await DriftPrimaryReportTagRepository(database)
          .loadMany(entries.keys);
      final entryTags = <StableId, Set<StableId>>{};
      if (filter.tagSource == ReportTagSource.direct) {
        for (final batch in _batches(entries.keys)) {
          for (final r in await (database.select(
            database.accountEntryTags,
          )..where((t) => t.accountEntryId.isIn(batch))).get()) {
            (entryTags[StableId.parse(r.accountEntryId)] ??= {}).add(
              StableId.parse(r.tagId),
            );
          }
        }
      }
      final matches = <TransactionMatch>[];
      final occurrences = <Occurrence>[];
      final cycles = <CommitmentCycle>[];
      final owners = <Commitment>[];
      final ownerTags = <StableId, Set<StableId>>{};
      if (related) {
        final matchRows = <db.TransactionMatche>[];
        for (final batch in _batches(rows.map((r) => r.id))) {
          matchRows.addAll(
            await (database.select(
              database.transactionMatches,
            )..where((t) => t.transactionId.isIn(batch))).get(),
          );
        }
        final allocations = <String, List<MatchAllocation>>{};
        for (final batch in _batches(matchRows.map((r) => r.id))) {
          for (final r in await (database.select(
            database.matchAllocations,
          )..where((t) => t.matchId.isIn(batch))).get()) {
            (allocations[r.matchId] ??= []).add(
              MatchAllocation(
                id: StableId.parse(r.id),
                matchId: StableId.parse(r.matchId),
                occurrenceId: StableId.parse(r.occurrenceId),
                amount: Money(minorUnits: r.minorUnits, currency: r.currency),
                type: AllocationType.values[r.type],
              ),
            );
          }
        }
        for (final r in matchRows) {
          matches.add(
            TransactionMatch(
              id: StableId.parse(r.id),
              transactionId: StableId.parse(r.transactionId),
              transactionAmount: Money(
                minorUnits: r.minorUnits,
                currency: r.currency,
              ),
              createdAt: r.createdAt.toUtc(),
              status: MatchStatus.values[r.status],
              correctedMatchId: r.correctedMatchId == null
                  ? null
                  : StableId.parse(r.correctedMatchId!),
              allocations: allocations[r.id] ?? const [],
            ),
          );
        }
        for (final batch in _batches(
          allocations.values
              .expand((a) => a)
              .map((a) => a.occurrenceId.value)
              .toSet(),
        )) {
          for (final r in await (database.select(
            database.occurrences,
          )..where((t) => t.id.isIn(batch))).get()) {
            occurrences.add(
              Occurrence(
                id: StableId.parse(r.id),
                cycleId: StableId.parse(r.cycleId),
                scheduleDefinitionId: StableId.parse(r.scheduleDefinitionId),
                occurrenceKey: r.occurrenceKey,
                originalScheduledAt: _value(r.originalScheduledValue),
                currentScheduledAt: _value(r.currentScheduledValue),
                status: OccurrenceStatus.values[r.status],
                isManualOverride: r.isManualOverride,
              ),
            );
          }
        }
        for (final batch in _batches(
          occurrences.map((r) => r.cycleId.value).toSet(),
        )) {
          for (final r in await (database.select(
            database.commitmentCycles,
          )..where((t) => t.id.isIn(batch))).get()) {
            cycles.add(
              CommitmentCycle(
                id: StableId.parse(r.id),
                commitmentId: StableId.parse(r.commitmentId),
                cycleType: CommitmentCycleType.values[r.cycleType],
                startDate: r.startDate,
                plannedEndDate: r.plannedEndDate,
                actualEndDate: r.actualEndDate,
                targetUnits: r.targetUnits,
                consumedUnits: r.consumedUnits,
                completionRule: CompletionRule.values[r.completionRule],
                status: CommitmentCycleStatus.values[r.status],
              ),
            );
          }
        }
        for (final batch in _batches(
          cycles.map((r) => r.commitmentId.value).toSet(),
        )) {
          for (final r in await (database.select(
            database.commitments,
          )..where((t) => t.id.isIn(batch))).get()) {
            owners.add(
              Commitment(
                id: StableId.parse(r.id),
                title: r.title,
                createdAt: r.createdAt.toUtc(),
                description: r.description,
                kind: CommitmentKind.values[r.kind],
                status: CommitmentStatus.values[r.status],
                priority: CommitmentPriority.values[r.priority],
              ),
            );
          }
          for (final r in await (database.select(
            database.commitmentTags,
          )..where((t) => t.commitmentId.isIn(batch))).get()) {
            (ownerTags[StableId.parse(r.commitmentId)] ??= {}).add(
              StableId.parse(r.tagId),
            );
          }
        }
      }
      return ReportSnapshot(
        accounts: accounts,
        entries: entries.values
            .map(
              (r) => AccountEntry(
                id: StableId.parse(r.id),
                accountId: StableId.parse(r.accountId),
                type: AccountEntryType.values[r.type],
                amount: Money(minorUnits: r.minorUnits, currency: r.currency),
                occurredAt: r.occurredAt.toUtc(),
                referenceId: r.referenceId,
                note: r.note,
                category: r.category,
                source: AccountEntrySource.values[r.source],
                transferGroupId: r.transferGroupId == null
                    ? null
                    : StableId.parse(r.transferGroupId!),
              ),
            )
            .toList(),
        entryTags: entryTags,
        commitmentTags: ownerTags,
        primaryReportTagIds: {
          for (final state in primaryTags.values)
            state.transactionId: state.tagId,
        },
        commitments: owners,
        cycles: cycles,
        occurrences: occurrences,
        matches: matches,
      );
    }),
  );

  static Iterable<List<String>> _batches(Iterable<String> ids) sync* {
    final all = ids.toSet().toList();
    for (var i = 0; i < all.length; i += 400) {
      yield all.sublist(i, (i + 400).clamp(0, all.length));
    }
  }

  static Object _value(String value) {
    if (value.startsWith('date:')) {
      final p = value.substring(5).split('-').map(int.parse).toList();
      return LocalDate(p[0], p[1], p[2]);
    }
    if (value.startsWith('instant:')) {
      return DateTime.parse(value.substring(8)).toUtc();
    }
    if (value.startsWith('local:')) {
      final p = value.substring(6).split('T');
      final d = p[0].split('-').map(int.parse).toList();
      final t = p[1].split(':');
      final s = t[2].split('.');
      return DateTime(
        d[0],
        d[1],
        d[2],
        int.parse(t[0]),
        int.parse(t[1]),
        int.parse(s[0]),
        int.parse(s[1]),
      );
    }
    throw const FormatException('Unknown schedule date semantics');
  }
}
