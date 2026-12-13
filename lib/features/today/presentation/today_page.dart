import 'package:planact/features/personal_occasions/domain/personal_occasion.dart';
import 'package:planact/features/notes/presentation/calendar_note_tile.dart';
import 'package:planact/features/personal_occasions/presentation/personal_occasion_widgets.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/presentation/financial_relationship_badge.dart';
import 'package:planact/features/commitments/presentation/commitment_card_layout.dart';
import 'package:planact/features/commitments/presentation/commitment_checklist_disclosure.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/classification/presentation/tag_controls.dart';
import 'package:planact/features/commitments/application/checklist_repository.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:flutter/material.dart';
import 'package:planact/features/commitments/presentation/commitment_identity_marker.dart';
import 'package:planact/app/theme/planact_status_colors.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/presentation/persian_money_text.dart';
import 'package:planact/core/presentation/planact_state_message.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/features/commitments/domain/commitment_checklist.dart';
import 'package:planact/features/today/application/attention_engine.dart';
import 'package:planact/features/today/presentation/today_transaction_preview.dart';
import 'package:planact/core/localization/persian_numbers.dart';

class TodayPage extends StatefulWidget {
  const TodayPage({
    super.key,
    required this.commitments,
    required this.scheduledDates,
    this.summaryReader,
    this.dashboard,
    this.actionCenter,
    this.error,
    this.smsSyncError,
    this.onRetry,
    this.onRefresh,
    required this.onAdd,
    required this.onCommitmentTap,
    required this.onCommitmentArchive,
    required this.onReview,
    this.onOccurrenceTap,
    this.onDeleteOccasion,
    this.onOpenOccurrenceRelationships,
    this.checklists = const {},
    this.checklistRepository,
    this.onChecklistChanged,
    this.onChecklistUpdated,
    this.onEditCommitment,
    this.onOpenRelationshipQueue,
    this.onOpenInbox,
    this.bottomContentPadding = 0,
    this.attentionFocusRequest = 0,
  });

  final FinancialRelationshipSummaryReader? summaryReader;
  final List<Commitment> commitments;
  final Map<String, List<DateTime>> scheduledDates;
  final TodayDashboard? dashboard;
  final TodayActionCenter? actionCenter;
  final String? error;
  final String? smsSyncError;
  final VoidCallback? onRetry;
  final Future<void> Function()? onRefresh;
  final VoidCallback onAdd;
  final ValueChanged<Commitment> onCommitmentTap;
  final ValueChanged<Commitment> onCommitmentArchive;
  final ValueChanged<TodayActionItem> onReview;
  final Future<void> Function(StableId)? onOpenOccurrenceRelationships;
  final ValueChanged<TodayActionItem>? onOccurrenceTap;
  final ValueChanged<PersonalOccasion>? onDeleteOccasion;
  final Map<StableId, CommitmentChecklist> checklists;
  final ChecklistRepository? checklistRepository;
  final Future<void> Function()? onChecklistUpdated;
  final ValueChanged<Commitment>? onEditCommitment;
  final Future<void> Function(
    StableId commitmentId,
    StableId itemId,
    bool checked,
  )?
  onChecklistChanged;
  final VoidCallback? onOpenRelationshipQueue;
  final VoidCallback? onOpenInbox;
  final double bottomContentPadding;
  final int attentionFocusRequest;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  FinancialRelationshipSummaries? _summaries;
  int _revision = 0;
  bool _summaryError = false;
  final _scrollController = ScrollController();
  final _attentionKey = GlobalKey();

  void _focusAttention() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(0);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final target = _attentionKey.currentContext;
      if (target != null && target.mounted) {
        await Scrollable.ensureVisible(target);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadSummaries();
    if (widget.attentionFocusRequest > 0) _focusAttention();
  }

  @override
  void didUpdateWidget(covariant TodayPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attentionFocusRequest != widget.attentionFocusRequest ||
        (widget.attentionFocusRequest > 0 &&
            oldWidget.actionCenter == null &&
            widget.actionCenter != null)) {
      _focusAttention();
    }
    if (oldWidget.actionCenter != widget.actionCenter ||
        oldWidget.summaryReader != widget.summaryReader) {
      _loadSummaries();
    }
  }

  Future<void> _loadSummaries() async {
    final revision = ++_revision;
    _summaries = null;
    _summaryError = false;
    final reader = widget.summaryReader;
    final center = widget.actionCenter;
    if (reader == null || center == null) return;
    final items = [...center.attention, ...center.today, ...center.upcoming];
    try {
      final summaries = await reader.readScopedSummaries(
        occurrenceIds: {
          for (final item in items)
            if (item.type == TodayActionItemType.occurrence &&
                item.sourceReference != null)
              StableId.parse(item.sourceReference!),
        },
        commitmentIds: {
          for (final item in items)
            if (item.type != TodayActionItemType.occurrence &&
                item.commitment != null)
              item.commitment!.id,
        },
        transactionIds: {
          for (final item in items)
            if (item.attentionAction == AttentionAction.classifyTransaction &&
                item.sourceReference != null)
              StableId.parse(item.sourceReference!),
        },
      );
      if (!mounted || revision != _revision) return;
      setState(() => _summaries = summaries);
    } catch (_) {
      if (!mounted || revision != _revision) return;
      setState(() => _summaryError = true);
    }
  }

  Future<void> _refresh() async {
    final revision = ++_revision;
    setState(() {
      _summaries = null;
      _summaryError = false;
    });
    await widget.onRefresh?.call();
    if (mounted && revision == _revision) await _loadSummaries();
  }

  @override
  Widget build(BuildContext context) {
    final actionCenter = widget.actionCenter;
    final error = widget.error;
    final smsSyncError = widget.smsSyncError;
    final onRetry = widget.onRetry;
    final onRefresh = widget.onRefresh == null ? null : _refresh;
    final onAdd = widget.onAdd;
    final onCommitmentTap = widget.onCommitmentTap;
    final onReview = widget.onReview;
    final onOccurrenceTap = widget.onOccurrenceTap;
    final checklists = widget.checklists;
    final checklistRepository = widget.checklistRepository;
    final onChecklistChanged = widget.onChecklistChanged;
    final onChecklistUpdated = widget.onChecklistUpdated;
    final onEditCommitment = widget.onEditCommitment;
    final onOpenRelationshipQueue = widget.onOpenRelationshipQueue;
    final onOpenInbox = widget.onOpenInbox;
    final bottomContentPadding = widget.bottomContentPadding;
    final today = JalaliDate.now();
    final center = actionCenter;
    final content = ListView(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        PlanActSpacing.page,
        PlanActSpacing.md,
        PlanActSpacing.page,
        PlanActSpacing.lg + bottomContentPadding,
      ),
      children: [
        Text(
          PersianDateFormatter.date(today),
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: PlanActSpacing.xs),
        Text(
          planActL10n(context).todayPageContentChildren,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: PlanActSpacing.lg),
        if (_summaryError)
          PlanActStateMessage(
            message: planActL10n(context).relatedFinanceLoadError,
            isError: true,
            action: TextButton(
              onPressed: () {
                _loadSummaries();
                setState(() {});
              },
              child: Text(planActL10n(context).commonRetry),
            ),
          ),
        if (smsSyncError != null) ...[
          PlanActStateMessage(
            message: smsSyncError,
            isError: true,
            action: TextButton(
              onPressed: onRefresh,
              child: Text(planActL10n(context).commonRetry),
            ),
          ),
          const SizedBox(height: PlanActSpacing.lg),
        ],
        if (onOpenRelationshipQueue != null) ...[
          OutlinedButton.icon(
            onPressed: onOpenRelationshipQueue,
            icon: const Icon(Icons.playlist_add_check),
            label: Text(planActL10n(context).relationshipQueuePageBuildTitle),
          ),
          const SizedBox(height: PlanActSpacing.lg),
        ],
        if (error != null)
          PlanActStateMessage(
            message: error,
            isError: true,
            action: TextButton(
              onPressed: onRetry,
              child: Text(planActL10n(context).commonRetry),
            ),
          )
        else if (center == null)
          const Center(child: CircularProgressIndicator())
        else if (center.isEmpty)
          _EmptyState(onAdd: onAdd)
        else ...[
          if (center.attention.isNotEmpty) ...[
            KeyedSubtree(
              key: _attentionKey,
              child: _AttentionSummary(items: center.attention),
            ),
            const SizedBox(height: PlanActSpacing.sm),
            _AttentionGroups(
              items: center.attention,
              summaries: _summaries,
              onOpen: onCommitmentTap,
              onOpenOccurrenceRelationships:
                  widget.onOpenOccurrenceRelationships == null
                  ? null
                  : (id) async {
                      await widget.onOpenOccurrenceRelationships!(id);
                      if (mounted) await _loadSummaries();
                    },
              onOccurrenceTap: onOccurrenceTap,
              onReview: onReview,
              onOpenInbox: onOpenInbox,
              onOpenRelationshipQueue: onOpenRelationshipQueue,
              checklists: checklists,
              checklistRepository: checklistRepository,
              onEditCommitment: onEditCommitment,
              onChecklistChanged: onChecklistChanged,
              onChecklistUpdated: onChecklistUpdated,
            ),
            const SizedBox(height: PlanActSpacing.xl),
          ],
          if (center.today.isNotEmpty) ...[
            _SectionHeader(
              title: planActL10n(context).commonToday,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: PlanActSpacing.sm),
            ...center.today.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: PlanActSpacing.md),
                child: _ActionItemCard(
                  item: item,
                  summaries: _summaries,
                  onOpen: onCommitmentTap,
                  onOpenOccurrenceRelationships:
                      widget.onOpenOccurrenceRelationships == null
                      ? null
                      : (id) async {
                          await widget.onOpenOccurrenceRelationships!(id);
                          if (mounted) await _loadSummaries();
                        },
                  onOccurrenceTap: onOccurrenceTap == null
                      ? null
                      : () => onOccurrenceTap(item),
                  onReview: () => onReview(item),
                  onDeleteOccasion: widget.onDeleteOccasion,
                  checklist: item.commitment == null
                      ? null
                      : checklists[item.commitment!.id],
                  checklistRepository: checklistRepository,
                  onEditCommitment: onEditCommitment,
                  onChecklistChanged: onChecklistChanged,
                  onChecklistUpdated: onChecklistUpdated,
                ),
              ),
            ),
            const SizedBox(height: PlanActSpacing.xl),
          ],
          if (center.upcoming.isNotEmpty) ...[
            _SectionHeader(
              title: planActL10n(context).todayPageContentTitle,
              color: PlanActStatusColors.of(context).info,
            ),
            const SizedBox(height: PlanActSpacing.sm),
            ...center.upcoming.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: PlanActSpacing.md),
                child: _ActionItemCard(
                  item: item,
                  summaries: _summaries,
                  onOpen: onCommitmentTap,
                  onOpenOccurrenceRelationships:
                      widget.onOpenOccurrenceRelationships == null
                      ? null
                      : (id) async {
                          await widget.onOpenOccurrenceRelationships!(id);
                          if (mounted) await _loadSummaries();
                        },
                  onOccurrenceTap: onOccurrenceTap == null
                      ? null
                      : () => onOccurrenceTap(item),
                  onReview: () => onReview(item),
                  checklist: item.commitment == null
                      ? null
                      : checklists[item.commitment!.id],
                  checklistRepository: checklistRepository,
                  onEditCommitment: onEditCommitment,
                  onChecklistChanged: onChecklistChanged,
                  onChecklistUpdated: onChecklistUpdated,
                ),
              ),
            ),
          ],
        ],
      ],
    );
    return onRefresh == null
        ? content
        : RefreshIndicator(onRefresh: onRefresh, child: content);
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.color});

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: PlanActSpacing.xs,
        height: 22,
        decoration: BoxDecoration(
          color: color,
          borderRadius: PlanActRadius.chip,
        ),
      ),
      const SizedBox(width: PlanActSpacing.sm),
      Expanded(
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
    ],
  );
}

class _AttentionSummary extends StatelessWidget {
  const _AttentionSummary({required this.items});

  final List<TodayActionItem> items;

  @override
  Widget build(BuildContext context) {
    final urgentCount = items.where((item) => item.urgency >= 90).length;
    return Text(
      urgentCount == 0
          ? planActL10n(context)
                .todayPageBuildMessage((items.length).toString())
          : planActL10n(context).todayPageBuildMessage2(
              (items.length).toString(),
              (urgentCount).toString(),
            ),
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

bool _boundedPreview(TodayActionItem item) =>
    item.type == TodayActionItemType.inboxReview ||
    item.attentionAction == AttentionAction.classifyTransaction;

class _AttentionGroups extends StatelessWidget {
  const _AttentionGroups({
    required this.items,
    this.summaries,
    this.onOpenInbox,
    this.onOpenRelationshipQueue,
    required this.onOpen,
    this.onOccurrenceTap,
    this.onOpenOccurrenceRelationships,
    required this.onReview,
    required this.checklists,
    this.checklistRepository,
    required this.onChecklistChanged,
    this.onChecklistUpdated,
    this.onEditCommitment,
  });

  final FinancialRelationshipSummaries? summaries;
  final List<TodayActionItem> items;
  final ValueChanged<Commitment> onOpen;
  final VoidCallback? onOpenInbox;
  final VoidCallback? onOpenRelationshipQueue;
  final Future<void> Function(StableId)? onOpenOccurrenceRelationships;
  final ValueChanged<TodayActionItem>? onOccurrenceTap;
  final ValueChanged<TodayActionItem> onReview;
  final Map<StableId, CommitmentChecklist> checklists;
  final ChecklistRepository? checklistRepository;
  final Future<void> Function()? onChecklistUpdated;
  final ValueChanged<Commitment>? onEditCommitment;
  final Future<void> Function(StableId, StableId, bool)? onChecklistChanged;

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<TodayActionItem>>{};
    for (final item in items) {
      groups.putIfAbsent(item.actionLabel, () => []).add(item);
    }
    final entries = groups.entries.toList();
    return Column(
      children: [
        for (var index = 0; index < entries.length; index++)
          _AttentionGroupSurface(
            independentItems: _boundedPreview(entries[index].value.first),
            child: ExpansionTile(
              key: PageStorageKey('today-attention:${entries[index].key}'),
              initiallyExpanded:
                  index == 0 && !_boundedPreview(entries[index].value.first),
              title: Text(entries[index].key),
              subtitle: Text(
                planActL10n(context).todayPageBuildSubtitle(
                  PersianNumbers.format(entries[index].value.length),
                ),
              ),
              children: [
                for (final item in entries[index].value.take(
                  _boundedPreview(entries[index].value.first)
                      ? 3
                      : entries[index].value.length,
                ))
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: _boundedPreview(item) ? PlanActSpacing.sm : 0,
                    ),
                    child: _ActionItemCard(
                      item: item,
                      summaries: summaries,
                      grouped: !_boundedPreview(item),
                      onOpen: onOpen,
                      onOpenOccurrenceRelationships:
                          onOpenOccurrenceRelationships,
                      onOccurrenceTap: onOccurrenceTap == null
                          ? null
                          : () => onOccurrenceTap!(item),
                      onReview: () => onReview(item),
                      checklist: item.commitment == null
                          ? null
                          : checklists[item.commitment!.id],
                      checklistRepository: checklistRepository,
                      onEditCommitment: onEditCommitment,
                      onChecklistChanged: onChecklistChanged,
                      onChecklistUpdated: onChecklistUpdated,
                    ),
                  ),
                if (_boundedPreview(entries[index].value.first) &&
                    entries[index].value.length > 3)
                  TextButton(
                    key: ValueKey(
                      entries[index].value.first.type ==
                              TodayActionItemType.inboxReview
                          ? 'today-inbox-view-all'
                          : 'today-relationship-view-all',
                    ),
                    onPressed:
                        entries[index].value.first.type ==
                            TodayActionItemType.inboxReview
                        ? onOpenInbox ??
                              () => onReview(entries[index].value.first)
                        : onOpenRelationshipQueue,
                    child: Text(
                      entries[index].value.first.type ==
                              TodayActionItemType.inboxReview
                          ? planActL10n(context).todayInboxViewAll
                          : planActL10n(context).todayRelationshipViewAll,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _AttentionGroupSurface extends StatelessWidget {
  const _AttentionGroupSurface({
    required this.independentItems,
    required this.child,
  });

  final bool independentItems;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: PlanActSpacing.xs),
    child: independentItems
        ? child
        : Card(margin: EdgeInsets.zero, child: child),
  );
}

class _ActionItemCard extends StatefulWidget {
  const _ActionItemCard({
    required this.item,
    this.summaries,
    required this.onOpen,
    this.onOccurrenceTap,
    this.onOpenOccurrenceRelationships,
    required this.onReview,
    this.grouped = false,
    this.onDeleteOccasion,
    this.checklist,
    this.checklistRepository,
    this.onEditCommitment,
    this.onChecklistChanged,
    this.onChecklistUpdated,
  });

  final FinancialRelationshipSummaries? summaries;
  final TodayActionItem item;
  final ValueChanged<Commitment> onOpen;
  final Future<void> Function(StableId)? onOpenOccurrenceRelationships;
  final VoidCallback? onOccurrenceTap;
  final VoidCallback onReview;
  final bool grouped;
  final ValueChanged<PersonalOccasion>? onDeleteOccasion;
  final CommitmentChecklist? checklist;
  final ChecklistRepository? checklistRepository;
  final ValueChanged<Commitment>? onEditCommitment;
  final Future<void> Function(StableId, StableId, bool)? onChecklistChanged;
  final Future<void> Function()? onChecklistUpdated;

  @override
  State<_ActionItemCard> createState() => _ActionItemCardState();
}

class _ActionItemCardState extends State<_ActionItemCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    if (_boundedPreview(item)) {
      return TodayTransactionPreview(
        item: item,
        onReview: widget.onReview,
        summary:
            item.attentionAction != AttentionAction.classifyTransaction ||
                item.sourceReference == null
            ? null
            : widget.summaries?.transactions[StableId.parse(
                item.sourceReference!,
              )],
      );
    }
    if (item.occasion != null) {
      return PersonalOccasionTile(
        occurrence: item.occasion!,
        onEdit: widget.onReview,
        onDelete: widget.onDeleteOccasion == null
            ? null
            : () => widget.onDeleteOccasion!(item.occasion!.occasion),
      );
    }
    if (item.civilDate != null) {
      final date = item.civilDate!;
      return Card(
        key: ValueKey('today-dated-${item.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                PlanActSpacing.md,
                PlanActSpacing.sm,
                PlanActSpacing.md,
                0,
              ),
              child: Text(
                PersianDateFormatter.date(
                  JalaliDate.fromDateTime(
                    DateTime(date.year, date.month, date.day),
                  ),
                ),
              ),
            ),
            if (item.note != null)
              CalendarNoteTile(note: item.note!, onTap: widget.onReview),
          ],
        ),
      );
    }
    final details = item.attentionItem;
    final financial = details == null
        ? const <String>[]
        : <String>[
            if (details.amountMinorUnits != null)
              PersianMoneyText.amount(
                details.amountMinorUnits!,
                details.currency ?? '',
                unit: MoneyUnitScope.of(context),
              ),
            if (details.accountName != null)
              planActL10n(context).transactionRelationshipPageBuildChildren3(
                (details.accountName).toString(),
              ),
            if (details.description != null) details.description!,
          ];
    final commitment = item.commitment;
    final row = CommitmentCardLayout(
      grouped: widget.grouped,
      expanded: _expanded,
      details: _details(context, commitment),
      leading: commitment != null
          ? CommitmentIdentityMarker(
              key: ValueKey('today-identity-${item.id}'),
              commitment: commitment,
              icon: item.type == TodayActionItemType.occurrence
                  ? Icons.event_available
                  : Icons.priority_high,
            )
          : Icon(
              item.type == TodayActionItemType.occurrence
                  ? Icons.event_available
                  : Icons.priority_high,
            ),
      title: item.title,
      preview: commitment == null || widget.checklistRepository == null
          ? null
          : CommitmentChecklistDisclosure(
              repository: widget.checklistRepository!,
              commitmentId: commitment.id,
              onChanged: widget.onChecklistUpdated,
            ),
      tags:
          item.attentionAction == AttentionAction.classifyTransaction &&
              details != null &&
              details.tags.isNotEmpty
          ? TagLabels(labels: details.tags)
          : commitment == null || commitment.tags.isEmpty
          ? null
          : TagLabels(labels: commitment.tags),
      relationshipBadge: item.type == TodayActionItemType.occurrence
          ? FinancialRelationshipBadge.transaction(
              summary: widget
                  .summaries
                  ?.occurrences[item.sourceReference == null
                      ? null
                      : StableId.parse(item.sourceReference!)]
                  ?.badgeSummary,
            )
          : FinancialRelationshipBadge.commitment(
              summary: widget.summaries?.commitments[commitment?.id],
            ),
      metadata: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              item.subtitle,
              if (financial.isNotEmpty) financial.first,
            ].join(' · '),
          ),
        ],
      ),
      actions: [
        if (item.type == TodayActionItemType.occurrence &&
            item.sourceReference != null &&
            widget.onOpenOccurrenceRelationships != null &&
            (widget
                    .summaries
                    ?.occurrences[StableId.parse(item.sourceReference!)]
                    ?.hasRelationships ??
                false))
          TextButton.icon(
            onPressed: () => widget.onOpenOccurrenceRelationships!(
              StableId.parse(item.sourceReference!),
            ),
            icon: const Icon(Icons.link),
            label: Text(planActL10n(context).relatedTransactionsTitle),
          ),
        if (commitment != null)
          IconButton(
            key: ValueKey('today-edit-${commitment.id.value}'),
            tooltip: planActL10n(context).commitmentEdit,
            onPressed: widget.onEditCommitment == null
                ? null
                : () => widget.onEditCommitment!(commitment),
            icon: const Icon(Icons.edit_outlined),
          ),
        if (!_boundedPreview(item))
          IconButton(
            key: ValueKey('today-details-${item.id}'),
            tooltip: _expanded
                ? planActL10n(context).detailsHide
                : planActL10n(context).detailsShow,
            onPressed: () => setState(() => _expanded = !_expanded),
            icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
          ),
        TextButton(
          onPressed:
              item.type == TodayActionItemType.occurrence &&
                  widget.onOccurrenceTap != null
              ? widget.onOccurrenceTap
              : commitment == null
              ? widget.onReview
              : () => widget.onOpen(commitment),
          child: Text(
            item.type == TodayActionItemType.occurrence
                ? planActL10n(context)
                      .attentionEngineAttentionActionDetermineOccurrenceStatus
                : item.actionLabel,
          ),
        ),
      ],
    );
    return row;
  }

  Widget _details(BuildContext context, Commitment? commitment) {
    final description = commitment?.description?.trim();
    if (description == null || description.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        PlanActSpacing.lg,
        0,
        PlanActSpacing.lg,
        PlanActSpacing.md,
      ),
      child: Text(description),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => PlanActStateMessage(
    message: planActL10n(context).todayPageBuildMessage3,
    kind: PlanActMessageKind.empty,
    action: OutlinedButton.icon(
      onPressed: onAdd,
      icon: const Icon(Icons.add),
      label: Text(planActL10n(context).todayPageBuildLabel),
    ),
  );
}
