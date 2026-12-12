import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/finance/domain/financial_expectation.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/reconciliation/domain/reconciliation.dart';
import 'package:planact/features/reconciliation/domain/relationship_review.dart';
import 'package:planact/features/notes/domain/calendar_note.dart';
import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';

enum AttentionReason {
  overdueCommitment,
  overdueUnpaidExpectation,
  upcomingObligation,
  expectedIncomingMissing,
  unmatchedTransaction,
  ambiguousReconciliation,
  inboxReview,
}

enum AttentionAction {
  determineOccurrenceStatus,
  reconcilePayment,
  reviewExpectedIncoming,
  classifyTransaction,
  reviewInbox,
  resolveReconciliation,
}

extension AttentionReasonX on AttentionReason {
  AttentionAction get action => switch (this) {
    AttentionReason.overdueCommitment =>
      AttentionAction.determineOccurrenceStatus,
    AttentionReason.overdueUnpaidExpectation =>
      AttentionAction.reconcilePayment,
    AttentionReason.upcomingObligation => AttentionAction.reconcilePayment,
    AttentionReason.expectedIncomingMissing =>
      AttentionAction.reviewExpectedIncoming,
    AttentionReason.unmatchedTransaction => AttentionAction.classifyTransaction,
    AttentionReason.ambiguousReconciliation =>
      AttentionAction.resolveReconciliation,
    AttentionReason.inboxReview => AttentionAction.reviewInbox,
  };
}

extension AttentionActionX on AttentionAction {
  String get label => switch (this) {
    AttentionAction.determineOccurrenceStatus =>
      PersianCopy.attentionEngineAttentionActionDetermineOccurrenceStatus,
    AttentionAction.reconcilePayment =>
      PersianCopy.attentionEngineAttentionActionReconcilePayment,
    AttentionAction.reviewExpectedIncoming =>
      PersianCopy.attentionEngineAttentionActionReviewExpectedIncoming,
    AttentionAction.classifyTransaction =>
      PersianCopy.financePageEntryOperationsItemBuilder,
    AttentionAction.reviewInbox =>
      PersianCopy.attentionEngineAttentionActionReviewInbox,
    AttentionAction.resolveReconciliation =>
      PersianCopy.attentionEngineAttentionActionResolveReconciliation,
  };
}

class AttentionItem {
  const AttentionItem({
    required this.id,
    required this.reason,
    required this.title,
    required this.explanation,
    required this.urgency,
    this.amountMinorUnits,
    this.currency,
    this.occurredAt,
    this.accountName,
    this.description,
    this.inboxDraft,
    this.bankName,
    this.tags = const [],
    this.transactionType,
    this.transactionTotalMinorUnits,
  });

  final String id;
  final AttentionReason reason;
  final String title;
  final String explanation;
  final int urgency;
  final int? amountMinorUnits;
  final String? currency;
  final DateTime? occurredAt;
  final String? accountName;
  final String? description;
  final TransactionDraft? inboxDraft;
  final String? bankName;
  final List<String> tags;
  final AccountEntryType? transactionType;
  final int? transactionTotalMinorUnits;

  AttentionAction get action => reason.action;

  String get actionLabel => action.label;
}

class FinancialSnapshot {
  const FinancialSnapshot({
    required this.balances,
    required this.upcomingOutgoingMinorUnits,
    required this.expectedIncomingMinorUnits,
    required this.unmatchedTransactionCount,
    this.isEstimated = false,
  });

  final Map<String, int> balances;
  final int upcomingOutgoingMinorUnits;
  final int expectedIncomingMinorUnits;
  final int unmatchedTransactionCount;
  final bool isEstimated;

  bool get hasReliableBalances => !isEstimated && balances.isNotEmpty;
}

class TodayDashboard {
  const TodayDashboard({
    required this.attention,
    required this.today,
    required this.next,
    required this.inbox,
    required this.financialSnapshot,
  });

  final List<AttentionItem> attention;
  final List<Commitment> today;
  final List<Commitment> next;
  final List<AttentionItem> inbox;
  final FinancialSnapshot financialSnapshot;
}

/// Shared section boundary. A civil date uses local midnight only for this
/// comparison, never as an authored or persisted event time.
enum TodayDateSection { today, upcoming }

TodayDateSection? todayDateSection(DateTime date, DateTime now) {
  if (date.year == now.year && date.month == now.month && date.day == now.day) {
    return TodayDateSection.today;
  }
  if (date.isAfter(now) && date.difference(now) <= const Duration(days: 7)) {
    return TodayDateSection.upcoming;
  }
  return null;
}

enum TodayActionItemType {
  occurrence,
  financialReview,
  inboxReview,
  calendarNote,
  personalOccasion,
}

class TodayActionItem {
  const TodayActionItem({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.urgency,
    this.scheduledAt,
    this.sourceReference,
    this.attentionAction,
    this.attentionItem,
    this.commitment,
    this.note,
    this.occasion,
    this.civilDate,
  });

  final String id;
  final TodayActionItemType type;
  final String title;
  final String subtitle;
  final int urgency;
  final DateTime? scheduledAt;
  final String? sourceReference;
  final AttentionAction? attentionAction;
  final AttentionItem? attentionItem;
  final Commitment? commitment;
  final CalendarNote? note;
  final PersonalOccasionOccurrence? occasion;
  final LocalDate? civilDate;

  String get actionLabel =>
      attentionAction?.label ?? PersianCopy.attentionEngineActionLabelMessage;
}

class TodayActionCenter {
  const TodayActionCenter({
    required this.attention,
    required this.today,
    required this.upcoming,
  });

  final List<TodayActionItem> attention;
  final List<TodayActionItem> today;
  final List<TodayActionItem> upcoming;

  bool get isEmpty => attention.isEmpty && today.isEmpty && upcoming.isEmpty;
}

class AttentionEngine {
  const AttentionEngine({this.nextLimit = 5});

  final int nextLimit;

  TodayActionCenter buildActionCenter({
    required DateTime now,
    required Iterable<Commitment> commitments,
    required Map<StableId, List<Occurrence>> plans,
    required Iterable<FinancialExpectation> expectations,
    required Iterable<TransactionMatch> matches,
    required Iterable<InboxSuggestion> inboxSuggestions,
    required Iterable<AccountEntry> entries,
    required Iterable<FinancialAccount> accounts,
    Iterable<RelationshipReviewEntry> reviewEntries = const [],
    Map<StableId, List<String>> transactionTags = const {},
    Iterable<CalendarNote> notes = const [],
    Iterable<PersonalOccasionOccurrence> occasions = const [],
  }) {
    final dashboard = build(
      now: now,
      commitments: commitments,
      plans: plans,
      expectations: expectations,
      matches: matches,
      inboxSuggestions: inboxSuggestions,
      entries: entries,
      accounts: accounts,
      reviewEntries: reviewEntries,
      transactionTags: transactionTags,
    );
    final byCommitment = {for (final item in commitments) item.id: item};
    final occurrenceById = <String, Occurrence>{};
    final commitmentByOccurrence = <String, Commitment>{};
    for (final entry in plans.entries) {
      for (final occurrence in entry.value) {
        occurrenceById[occurrence.id.value] = occurrence;
        final commitment = byCommitment[entry.key];
        if (commitment != null) {
          commitmentByOccurrence[occurrence.id.value] = commitment;
        }
      }
    }

    final attention = <TodayActionItem>[];
    for (final item in dashboard.attention) {
      final source = item.id.split(':').skip(1).join(':');
      final occurrence = occurrenceById[source];
      final commitment = commitmentByOccurrence[source];
      final type = occurrence != null
          ? TodayActionItemType.occurrence
          : item.reason == AttentionReason.inboxReview
          ? TodayActionItemType.inboxReview
          : TodayActionItemType.financialReview;
      attention.add(
        TodayActionItem(
          id: item.id,
          type: type,
          title: commitment?.title ?? item.title,
          subtitle: occurrence == null
              ? item.explanation
              : PersianCopy.attentionEngineBuildActionCenterSubtitle,
          urgency: item.urgency,
          scheduledAt:
              _dateOf(occurrence?.currentScheduledAt) ?? item.occurredAt,
          sourceReference: source,
          attentionItem: item,
          attentionAction: item.action,
          commitment: commitment,
        ),
      );
    }

    final today = <TodayActionItem>[];
    final upcoming = <TodayActionItem>[];
    for (final entry in plans.entries) {
      final commitment = byCommitment[entry.key];
      if (commitment == null ||
          commitment.status == CommitmentStatus.archived) {
        continue;
      }
      for (final occurrence in entry.value) {
        final date = occurrence.currentScheduledAt;
        if (date is! DateTime || !_unresolved(occurrence)) continue;
        if (todayDateSection(date, now) == TodayDateSection.today) {
          today.add(
            TodayActionItem(
              id: 'today:${occurrence.id.value}',
              type: TodayActionItemType.occurrence,
              title: commitment.title,
              subtitle: PersianCopy.attentionEngineBuildActionCenterSubtitle2,
              urgency: 60,
              scheduledAt: date,
              sourceReference: occurrence.id.value,
              commitment: commitment,
            ),
          );
        } else if (todayDateSection(date, now) == TodayDateSection.upcoming) {
          upcoming.add(
            TodayActionItem(
              id: 'upcoming-occurrence:${occurrence.id.value}',
              type: TodayActionItemType.occurrence,
              title: commitment.title,
              subtitle: PersianCopy.attentionEngineBuildActionCenterSubtitle3,
              urgency: 20,
              scheduledAt: date,
              sourceReference: occurrence.id.value,
              commitment: commitment,
            ),
          );
        }
      }
    }

    void addCivil(TodayActionItem item) {
      final date = item.civilDate!;
      switch (todayDateSection(
        DateTime(date.year, date.month, date.day),
        now,
      )) {
        case TodayDateSection.today:
          today.add(item);
        case TodayDateSection.upcoming:
          upcoming.add(item);
        case null:
          break;
      }
    }

    for (final note in notes) {
      addCivil(
        TodayActionItem(
          id: 'note:${note.id.value}',
          type: TodayActionItemType.calendarNote,
          title: note.title,
          subtitle: '',
          urgency: 20,
          civilDate: note.date,
          note: note,
        ),
      );
    }
    for (final occasion in occasions) {
      addCivil(
        TodayActionItem(
          id:
              'occasion:${occasion.occasion.id.value}:'
              '${occasion.date.year}-${occasion.date.month}-${occasion.date.day}',
          type: TodayActionItemType.personalOccasion,
          title: occasion.occasion.title,
          subtitle: '',
          urgency: 20,
          civilDate: occasion.date,
          occasion: occasion,
        ),
      );
    }

    DateTime sortDate(TodayActionItem item) {
      final date = item.civilDate;
      return item.scheduledAt ??
          (date == null
              ? DateTime(9999, 12, 31)
              : DateTime(date.year, date.month, date.day));
    }

    int compare(TodayActionItem a, TodayActionItem b) {
      final urgency = b.urgency.compareTo(a.urgency);
      if (urgency != 0) return urgency;
      final date = sortDate(a).compareTo(sortDate(b));
      return date != 0 ? date : a.id.compareTo(b.id);
    }

    attention.sort(compare);
    today.sort(compare);
    upcoming.sort(compare);
    return TodayActionCenter(
      attention: List.unmodifiable(attention),
      today: List.unmodifiable(today),
      upcoming: List.unmodifiable(upcoming.take(nextLimit)),
    );
  }

  TodayDashboard build({
    required DateTime now,
    required Iterable<Commitment> commitments,
    required Map<StableId, List<Occurrence>> plans,
    required Iterable<FinancialExpectation> expectations,
    required Iterable<TransactionMatch> matches,
    required Iterable<InboxSuggestion> inboxSuggestions,
    required Iterable<AccountEntry> entries,
    required Iterable<FinancialAccount> accounts,
    Iterable<RelationshipReviewEntry> reviewEntries = const [],
    Map<StableId, List<String>> transactionTags = const {},
  }) {
    final activeCommitments = commitments.where(
      (item) => item.status != CommitmentStatus.archived,
    );
    final today = <Commitment>[];
    final future = <_FutureCommitment>[];
    final attention = <AttentionItem>[];
    final expectedDates = <StableId, DateTime>{};

    for (final commitment in activeCommitments) {
      final occurrences = plans[commitment.id] ?? const <Occurrence>[];
      for (final occurrence in occurrences) {
        final date = _dateOf(occurrence.currentScheduledAt);
        if (date == null) continue;
        expectedDates[occurrence.id] = date;
        if (!_unresolved(occurrence)) continue;
        if (_sameDay(date, now)) {
          if (!today.contains(commitment)) today.add(commitment);
        } else if (date.isAfter(now)) {
          future.add(_FutureCommitment(commitment, date));
        } else {
          attention.add(
            AttentionItem(
              id: 'commitment:${occurrence.id.value}',
              reason: AttentionReason.overdueCommitment,
              title: commitment.title,
              explanation: PersianCopy.attentionEngineBuildExplanation,
              urgency: 100,
              occurredAt: date,
            ),
          );
        }
      }
    }

    final reversedIds = entries
        .where((entry) => entry.type == AccountEntryType.reversal)
        .map((entry) => entry.referenceId)
        .toSet();
    // Keep complete histories for review fingerprints, not just active matches.
    final matchesByTransaction = <StableId, List<TransactionMatch>>{};
    final allocatedByOccurrence = <StableId, int>{};
    for (final match in matches) {
      (matchesByTransaction[match.transactionId] ??= []).add(match);
      if (match.status != MatchStatus.active ||
          reversedIds.contains(match.transactionId.value)) {
        continue;
      }
      for (final allocation in match.allocations) {
        allocatedByOccurrence[allocation.occurrenceId] =
            (allocatedByOccurrence[allocation.occurrenceId] ?? 0) +
            allocation.amount.minorUnits;
      }
    }

    var outgoing = 0;
    var incoming = 0;
    for (final expectation in expectations.where(
      (item) => item.status == FinancialExpectationStatus.active,
    )) {
      final date = expectedDates[expectation.occurrenceId];
      if (date == null) continue;
      final remaining =
          expectation.amount -
          (allocatedByOccurrence[expectation.occurrenceId] ?? 0);
      if (remaining <= 0) continue;
      final overdueOrToday = !date.isAfter(now);
      if (expectation.direction == FinancialExpectationDirection.outgoing) {
        if (overdueOrToday) {
          attention.add(
            AttentionItem(
              id: 'expectation:${expectation.id.value}',
              reason: AttentionReason.overdueUnpaidExpectation,
              title: PersianCopy
                  .quickCaptureSheetCommitmentFinancialMeaningPaymentRequired,
              explanation: date.isBefore(now)
                  ? PersianCopy.attentionEngineBuildExplanation2
                  : PersianCopy.attentionEngineBuildExplanation3,
              urgency: date.isBefore(now) ? 95 : 80,
              occurredAt: date,
              amountMinorUnits: remaining,
              currency: expectation.currency,
            ),
          );
        } else if (date.difference(now) <= const Duration(days: 7)) {
          outgoing += remaining;
        }
      } else if (overdueOrToday) {
        attention.add(
          AttentionItem(
            id: 'incoming:${expectation.id.value}',
            reason: AttentionReason.expectedIncomingMissing,
            title: PersianCopy
                .quickCaptureSheetCommitmentFinancialMeaningReceivable,
            explanation: PersianCopy.attentionEngineBuildExplanation4,
            urgency: 75,
            occurredAt: date,
            amountMinorUnits: remaining,
            currency: expectation.currency,
          ),
        );
      } else if (date.difference(now) <= const Duration(days: 7)) {
        incoming += remaining;
      }
    }

    final inbox = inboxSuggestions
        .where(
          (item) =>
              item.status == SuggestionStatus.pending ||
              item.status == SuggestionStatus.edited,
        )
        .map(
          (item) => AttentionItem(
            id: 'inbox:${item.id.value}',
            reason: AttentionReason.inboxReview,
            title: switch (item.draft.direction) {
              TransactionDirection.incoming =>
                PersianCopy.transactionDirectionAccountEntryTypeIncome,
              TransactionDirection.outgoing =>
                PersianCopy.transactionDirectionAccountEntryTypeExpense,
              TransactionDirection.unknown =>
                PersianCopy.inboxPageTransactionDirectionUnknown,
            },
            inboxDraft: item.draft,
            explanation: PersianCopy.attentionEngineInboxExplanation,
            urgency: 70,
            amountMinorUnits: item.draft.amount.minorUnits,
            currency: item.draft.amount.currency,
            occurredAt: item.draft.occurredAt,
            description: item.draft.merchant,
          ),
        )
        .toList();
    attention.addAll(inbox);

    final latestReviews = <StableId, RelationshipReviewEntry>{};
    for (final review in reviewEntries) {
      final previous = latestReviews[review.transactionId];
      if (previous == null || review.revision > previous.revision) {
        latestReviews[review.transactionId] = review;
      }
    }
    final unmatched = <AccountEntry>[];
    final reviews = <StableId, RelationshipReview>{};
    final entriesByAccount = <StableId, List<AccountEntry>>{};
    for (final entry in entries) {
      (entriesByAccount[entry.accountId] ??= []).add(entry);
      if ((entry.type != AccountEntryType.income &&
              entry.type != AccountEntryType.expense) ||
          reversedIds.contains(entry.id.value)) {
        continue;
      }
      final review = RelationshipReview.project(
        transactionId: entry.id,
        transactionAmount: entry.amount,
        matches: matchesByTransaction[entry.id] ?? const [],
        latestDecision: latestReviews[entry.id],
      );
      if (review.remainderMinorUnits <= 0 || review.isIndependent) continue;
      unmatched.add(entry);
      reviews[entry.id] = review;
    }
    final accountsById = {for (final account in accounts) account.id: account};
    for (final entry in unmatched) {
      attention.add(
        AttentionItem(
          id: 'transaction:${entry.id.value}',
          reason: AttentionReason.unmatchedTransaction,
          title: PersianCopy.attentionEngineBuildTitle,
          explanation: PersianCopy.attentionEngineBuildExplanation5,
          urgency: 65,
          amountMinorUnits: reviews[entry.id]!.remainderMinorUnits,
          transactionType: entry.type,
          transactionTotalMinorUnits: entry.amount.minorUnits,
          currency: entry.amount.currency,
          occurredAt: entry.occurredAt,
          accountName: accountsById[entry.accountId]?.name,
          bankName: accountsById[entry.accountId]?.bank?.label,
          tags: List.unmodifiable(transactionTags[entry.id] ?? const []),
          description: entry.note ?? entry.category,
        ),
      );
    }

    attention.sort((a, b) {
      final urgency = b.urgency.compareTo(a.urgency);
      if (urgency != 0) return urgency;
      final date = (a.occurredAt ?? DateTime(9999, 12, 31)).compareTo(
        b.occurredAt ?? DateTime(9999, 12, 31),
      );
      return date != 0 ? date : a.id.compareTo(b.id);
    });
    future
      ..removeWhere((item) => today.contains(item.commitment))
      ..sort((a, b) => a.date.compareTo(b.date));
    final balances = <String, int>{};
    for (final account in accounts.where(
      (a) => a.status == FinancialAccountStatus.active,
    )) {
      balances[account.currency] =
          (balances[account.currency] ?? 0) +
          rebuildBalance(
            account,
            entriesByAccount[account.id] ?? const [],
          ).minorUnits;
    }

    return TodayDashboard(
      attention: List.unmodifiable(attention),
      today: List.unmodifiable(today),
      next: List.unmodifiable(
        future.take(nextLimit).map((item) => item.commitment),
      ),
      inbox: List.unmodifiable(inbox),
      financialSnapshot: FinancialSnapshot(
        balances: Map.unmodifiable(balances),
        upcomingOutgoingMinorUnits: outgoing,
        expectedIncomingMinorUnits: incoming,
        unmatchedTransactionCount: unmatched.length,
      ),
    );
  }

  DateTime? _dateOf(Object? value) {
    if (value is DateTime) return value;
    if (value is LocalDate) {
      return DateTime(value.year, value.month, value.day);
    }
    return null;
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _unresolved(Occurrence occurrence) =>
      occurrence.status != OccurrenceStatus.completed &&
      occurrence.status != OccurrenceStatus.cancelled &&
      occurrence.status != OccurrenceStatus.skipped;
}

class _FutureCommitment {
  const _FutureCommitment(this.commitment, this.date);
  final Commitment commitment;
  final DateTime date;
}
