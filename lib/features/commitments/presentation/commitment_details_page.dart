import 'package:planact/features/reconciliation/application/financial_relationship_reader.dart';
import 'package:planact/features/reconciliation/presentation/related_financial_relationships.dart';
import 'package:planact/features/commitments/presentation/commitment_cycles_section.dart';
import 'package:planact/features/commitments/application/commitment_cycles.dart';
import 'package:planact/features/commitments/domain/commitment_cycle.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/commitments/application/commitment_progress_reader.dart';
import 'package:planact/features/commitments/data/drift_commitment_progress_reader.dart';
import 'package:planact/features/commitments/presentation/commitment_progress_section.dart';
import 'package:planact/features/scheduling/application/schedule_undo.dart';
import 'package:planact/features/scheduling/presentation/schedule_undo_button.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/features/commitments/data/drift_commitment_correction_repository.dart';
import 'package:planact/features/commitments/presentation/commitment_correction_card.dart';
import 'package:planact/features/commitments/presentation/commitment_color_picker.dart';

import 'package:flutter/material.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/presentation/tag_controls.dart';
import 'package:planact/features/reminders/presentation/occurrence_reminders.dart';
import 'package:planact/features/scheduling/application/edit_commitment_schedule.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/scheduling/presentation/edit_schedule_dialog.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/app/theme/commitment_identity_palette.dart';
import 'package:planact/features/commitments/application/commitment_repository.dart';
import 'package:planact/features/commitments/application/checklist_repository.dart';
import 'package:planact/features/commitments/presentation/commitment_checklist_section.dart';
import 'package:planact/features/commitments/application/commitment_plan_use_case.dart';
import 'package:planact/features/commitments/data/drift_commitment_plan_repository.dart';
import 'package:planact/features/commitments/application/commitment_use_cases.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/finance/application/financial_expectation_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/data/drift_financial_expectation_repository.dart';
import 'package:planact/features/finance/presentation/financial_expectation_editor.dart';
import 'package:planact/features/scheduling/application/occurrence_actions.dart';
import 'package:planact/features/scheduling/presentation/occurrence_action_row.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';
import 'package:planact/features/calendar/presentation/planned_occurrence_widgets.dart';

class CommitmentDetailsPage extends StatefulWidget {
  const CommitmentDetailsPage({
    super.key,
    required this.commitment,
    required this.repository,
    required this.planRepository,
    required this.expectationRepository,
    required this.occurrenceExecutor,
    required this.onSaved,
    this.tagRepository,
    this.checklistRepository,
    this.relationshipReader,
    this.onOpenTransaction,
  });
  final FinancialRelationshipReader? relationshipReader;
  final Future<void> Function(RelatedFinancialTransaction)? onOpenTransaction;
  final ChecklistRepository? checklistRepository;
  final TagRepository? tagRepository;
  final Commitment commitment;
  final CommitmentRepository repository;
  final CommitmentPlanRepository planRepository;
  final FinancialExpectationRepository expectationRepository;
  final OccurrenceActionExecutor occurrenceExecutor;
  final Future<void> Function() onSaved;
  @override
  State<CommitmentDetailsPage> createState() => _CommitmentDetailsPageState();
}

class _CommitmentDetailsPageState extends State<CommitmentDetailsPage> {
  CommitmentPlan? _selectedCycle;
  bool get _cycleEnabled =>
      widget.planRepository is! CommitmentCyclesRepository ||
      _selectedCycle?.cycle.status == CommitmentCycleStatus.active;
  int _progressRevision = 0;
  late CommitmentProgressReader _progressReader = _createProgressReader();

  CommitmentProgressReader _createProgressReader() =>
      widget.planRepository is DriftCommitmentPlanRepository &&
          widget.expectationRepository is DriftFinancialExpectationRepository &&
          identical(
            (widget.planRepository as DriftCommitmentPlanRepository).database,
            (widget.expectationRepository
                    as DriftFinancialExpectationRepository)
                .database,
          )
      ? DriftCommitmentProgressReader(
          (widget.planRepository as DriftCommitmentPlanRepository).database,
        )
      : RepositoryCommitmentProgressReader(
          widget.planRepository,
          widget.expectationRepository,
        );

  @override
  void didUpdateWidget(CommitmentDetailsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.planRepository != widget.planRepository ||
        oldWidget.expectationRepository != widget.expectationRepository) {
      _progressReader = _createProgressReader();
    }
  }

  Future<void> _refreshDetails() async {
    try {
      await widget.onSaved();
    } finally {
      if (mounted) setState(() => _progressRevision++);
    }
  }

  late final _title = TextEditingController(text: widget.commitment.title);
  late final _description = TextEditingController(
    text: widget.commitment.description ?? '',
  );
  late CommitmentPriority _priority = widget.commitment.priority;
  late CommitmentColor? _color = widget.commitment.color;
  bool _saving = false;
  bool _editing = false;

  Future<void> _cancelEditing() async {
    if (_saving || !await _confirmLeave() || !mounted) return;
    _title.text = widget.commitment.title;
    _description.text = widget.commitment.description ?? '';
    setState(() {
      _priority = widget.commitment.priority;
      _color = widget.commitment.color;
      _editing = false;
    });
    FocusManager.instance.primaryFocus?.unfocus();
  }

  bool get _dirty =>
      _title.text != widget.commitment.title ||
      _description.text != (widget.commitment.description ?? '') ||
      _priority != widget.commitment.priority ||
      _color != widget.commitment.color;
  @override
  void initState() {
    super.initState();
    _title.addListener(_onDraftChanged);
    _description.addListener(_onDraftChanged);
  }

  void _onDraftChanged() => setState(() {});

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<bool> _confirmLeave() async =>
      !_saving &&
      (!_dirty ||
          (await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text(PersianCopy.planactAppConfirmLeaveTitle),
                  content: const Text(
                    PersianCopy.planactAppConfirmLeaveContent,
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text(
                        PersianCopy.planactAppConfirmLeaveActions,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text(
                        PersianCopy.planactAppConfirmLeaveActions2,
                      ),
                    ),
                  ],
                ),
              ) ??
              false));
  Future<void> _save() async {
    if (_saving || !_editing) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _saving = true);
    try {
      await UpdateCommitmentMetadata(widget.repository)(
        commitmentId: widget.commitment.id,
        title: _title.text,
        description: _description.text.trim().isEmpty
            ? null
            : _description.text.trim(),
        priority: _priority,
        color: _color,
        updateColor: true,
      );
      // The durable write has succeeded. A failed read must not invite resaving
      // this draft or report the committed metadata as a failed write.
      try {
        await widget.onSaved();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(planActL10n(context).undoRefreshPending)),
          );
        }
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(PersianCopy.planactAppSaveContent)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) async {
      if (!didPop && await _confirmLeave() && context.mounted) {
        Navigator.of(context).pop();
      }
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(planActL10n(context).planactAppBuildTitle4),
        actions: [
          if (!_editing)
            IconButton(
              key: const ValueKey('commitment-details-edit'),
              tooltip: planActL10n(context).commitmentEdit,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => setState(() => _editing = true),
            ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: PlanActSpacing.contentWidth,
          ),
          child: ListView(
            padding: const EdgeInsets.all(PlanActSpacing.page),
            children: [
              if (widget.relationshipReader case final reader?) ...[
                RelatedFinancialRelationships(
                  reader: reader,
                  commitmentId: widget.commitment.id,
                  revision: _progressRevision,
                  onOpenTransaction: widget.onOpenTransaction,
                  onReturned: _refreshDetails,
                ),
                const SizedBox(height: PlanActSpacing.lg),
              ],
              if (widget.planRepository
                  case final CommitmentCyclesRepository cycles)
                CommitmentCyclesSection(
                  owner: widget.commitment,
                  repository: cycles,
                  create: CreateCommitmentPlan(
                    commitments: widget.repository,
                    plans: widget.planRepository,
                    financialExpectations: FinancialExpectationUseCases(
                      widget.expectationRepository,
                    ),
                    reminderService:
                        widget.occurrenceExecutor
                            is PersistedOccurrenceActionExecutor
                        ? (widget.occurrenceExecutor
                                  as PersistedOccurrenceActionExecutor)
                              .reminders
                        : null,
                  ),
                  revision: _progressRevision,
                  onSaved: _refreshDetails,
                  onSelected: (plan) {
                    if (mounted) setState(() => _selectedCycle = plan);
                  },
                ),
              if (widget.planRepository is! CommitmentCyclesRepository ||
                  _selectedCycle != null)
                CommitmentProgressSection(
                  key: ValueKey('cycle-progress-${_selectedCycle?.cycle.id}'),
                  readSelectedCycle: _selectedCycle == null
                      ? null
                      : () {
                          final reader = _progressReader;
                          return reader is DriftCommitmentProgressReader
                              ? reader.readCycle(_selectedCycle!.cycle.id)
                              : (reader as RepositoryCommitmentProgressReader)
                                    .readCycle(_selectedCycle!.cycle.id);
                        },
                  reader: _progressReader,
                  commitmentId: widget.commitment.id,
                  revision: _progressRevision,
                ),
              Text(
                planActL10n(context).planactAppBuildChildren(
                  (_statusLabel(widget.commitment.status)).toString(),
                ),
                textAlign: TextAlign.start,
              ),
              const SizedBox(height: PlanActSpacing.lg),
              Text(
                planActL10n(context).planactAppBuildChildren2(
                  (_kindLabel(widget.commitment.kind)).toString(),
                ),
                textAlign: TextAlign.start,
              ),
              const SizedBox(height: PlanActSpacing.page),
              if (!_editing) ...[
                Text(
                  widget.commitment.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (widget.commitment.description case final String description)
                  Padding(
                    padding: const EdgeInsets.only(top: PlanActSpacing.md),
                    child: Text(description),
                  ),
                const SizedBox(height: PlanActSpacing.lg),
                Text(
                  '${planActL10n(context).planactAppBuildLabelText3}: ${_priorityLabel(widget.commitment.priority)}',
                ),
                const SizedBox(height: PlanActSpacing.sm),
                Text(
                  '${planActL10n(context).commitmentColorPickerBuildChildren}: ${widget.commitment.color == null ? planActL10n(context).commitmentColorPickerBuildLabel : CommitmentIdentityPalette.label(widget.commitment.color!)}',
                ),
              ],
              if (_editing) ...[
                TextField(
                  enabled: !_saving,
                  controller: _title,
                  decoration: InputDecoration(
                    labelText: planActL10n(context).planactAppBuildLabelText,
                  ),
                ),
                const SizedBox(height: PlanActSpacing.lg),
                TextField(
                  enabled: !_saving,
                  controller: _description,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: planActL10n(context).planactAppBuildLabelText2,
                  ),
                ),
                const SizedBox(height: PlanActSpacing.lg),
                CommitmentColorPicker(
                  selected: _color,
                  enabled: !_saving,
                  onChanged: (color) => setState(() => _color = color),
                ),
                DropdownButtonFormField<CommitmentPriority>(
                  initialValue: _priority,
                  decoration: InputDecoration(
                    labelText: planActL10n(context).planactAppBuildLabelText3,
                  ),
                  items: CommitmentPriority.values
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(_priorityLabel(value)),
                        ),
                      )
                      .toList(),
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) setState(() => _priority = value);
                        },
                ),
                const SizedBox(height: PlanActSpacing.lg),
                Wrap(
                  spacing: PlanActSpacing.sm,
                  runSpacing: PlanActSpacing.sm,
                  children: [
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const CircularProgressIndicator()
                          : Text(planActL10n(context).commonSave),
                    ),
                    TextButton(
                      key: const ValueKey('commitment-details-cancel-edit'),
                      onPressed: _saving ? null : _cancelEditing,
                      child: Text(planActL10n(context).commonCancel),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: PlanActSpacing.xl),
              if (widget.checklistRepository
                  case final ChecklistRepository repository)
                CommitmentChecklistSection(
                  repository: repository,
                  commitmentId: widget.commitment.id,
                  onChanged: _refreshDetails,
                ),
              if (widget.checklistRepository != null)
                const SizedBox(height: PlanActSpacing.lg),
              if (widget.tagRepository case final TagRepository tags)
                RecordTagEditor(
                  repository: tags,
                  recordId: widget.commitment.id.value,
                  type: TaggableType.commitment,
                  onChanged: () async {
                    // Re-read durable state before any later metadata/status command.
                    await widget.repository.findById(widget.commitment.id);
                    await _refreshDetails();
                  },
                )
              else
                TagLabels(labels: widget.commitment.tags),
              const SizedBox(height: PlanActSpacing.lg),
              if (_cycleEnabled)
                if (widget.planRepository
                    case final ScheduleUndoRepository undo)
                  ScheduleUndoButton(
                    repository: undo,
                    commitmentId: widget.commitment.id,
                    reminders:
                        widget.occurrenceExecutor
                            is PersistedOccurrenceActionExecutor
                        ? (widget.occurrenceExecutor
                                  as PersistedOccurrenceActionExecutor)
                              .reminders
                        : null,
                    onChanged: _refreshDetails,
                  ),
              if (_cycleEnabled)
                if (widget.planRepository
                    case final DriftCommitmentPlanRepository plans)
                  CommitmentCorrectionCard(
                    key: ValueKey(
                      'cycle-correction-${_selectedCycle?.cycle.id}',
                    ),
                    cycleId: _selectedCycle?.cycle.id,
                    repository: DriftCommitmentCorrectionRepository(
                      plans.database,
                    ),
                    commitmentId: widget.commitment.id,
                    reminders:
                        widget.occurrenceExecutor
                            is PersistedOccurrenceActionExecutor
                        ? (widget.occurrenceExecutor
                                  as PersistedOccurrenceActionExecutor)
                              .reminders
                        : null,
                    onSaved: _refreshDetails,
                  ),
              if (widget.planRepository is! CommitmentCyclesRepository ||
                  _selectedCycle != null)
                PlannedDetailsRange(
                  initialDate: !_cycleEnabled
                      ? _selectedCycle?.cycle.startDate.toLocal()
                      : null,
                  cycleId: _selectedCycle?.cycle.id,
                  readOnly: !_cycleEnabled,
                  key: ValueKey(
                    'planned-details-$_progressRevision-${_selectedCycle?.cycle.id}',
                  ),
                  commitment: widget.commitment,
                  repository: widget.planRepository,
                  onSaved: _refreshDetails,
                  synchronizeReminders:
                      widget.occurrenceExecutor
                          is PersistedOccurrenceActionExecutor
                      ? () async =>
                            (widget.occurrenceExecutor
                                    as PersistedOccurrenceActionExecutor)
                                .reminders
                                ?.reconcile(now: DateTime.now())
                      : null,
                  builder: (plan, occurrences) {
                    if (occurrences.isEmpty) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(planActL10n(context).planactAppBuildChildren3),
                        const SizedBox(height: PlanActSpacing.sm),
                        for (final occurrence in occurrences)
                          OccurrenceActionRow(
                            occurrence: occurrence,
                            executor: widget.occurrenceExecutor,
                            useActionsMenu: true,
                            readOnly: !_cycleEnabled,
                            evidenceReadOnly: !_cycleEnabled,
                            key: ValueKey(
                              '${occurrence.id}:${occurrence.currentScheduledAt}:${occurrence.status}:${occurrence.resultRevision}',
                            ),
                            onChanged: _refreshDetails,
                            onEdit:
                                widget.planRepository
                                    is CommitmentPlanTransaction
                                ? (selected) async {
                                    final executor = widget.occurrenceExecutor;
                                    final command = EditCommitmentSchedule(
                                      widget.planRepository,
                                      reminders:
                                          executor
                                              is PersistedOccurrenceActionExecutor
                                          ? executor.reminders
                                          : null,
                                    );
                                    var pending = false;
                                    final selection =
                                        await showDialog<ScheduleEditSelection>(
                                          context: context,
                                          builder: (_) => EditScheduleDialog(
                                            occurrence: selected,
                                            schedule: plan.schedule,
                                            onPreview: (draft) =>
                                                command.preview(
                                                  commitmentId:
                                                      widget.commitment.id,
                                                  expected: selected,
                                                  scheduledAt:
                                                      draft.scheduledAt,
                                                  scope: draft.scope,
                                                  now: DateTime.now(),
                                                  recurrenceEdit:
                                                      draft.recurrenceEdit!,
                                                ),
                                            onConfirm: (draft) async {
                                              pending = await command(
                                                commitmentId:
                                                    widget.commitment.id,
                                                expected: selected,
                                                scheduledAt: draft.scheduledAt,
                                                scope: draft.scope,
                                                now: DateTime.now(),
                                                recurrenceEdit:
                                                    draft.recurrenceEdit,
                                                previewToken:
                                                    draft.previewToken,
                                              );
                                            },
                                            recurring:
                                                plan.schedule.mode !=
                                                ScheduleMode.oneOff,
                                          ),
                                        );
                                    if (selection == null || !mounted) return;
                                    try {
                                      await _refreshDetails();
                                      if (!context.mounted) return;
                                      setState(() {});
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            pending
                                                ? planActL10n(context)
                                                      .planactAppBuildContent
                                                : planActL10n(context)
                                                      .planactAppBuildContent2,
                                          ),
                                        ),
                                      );
                                    } catch (_) {
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                planActL10n(context)
                                                    .planactAppBuildContent3,
                                              ),
                                            ),
                                          );
                                    }
                                  }
                                : null,
                          ),
                        if (_cycleEnabled)
                          if (widget.occurrenceExecutor
                              case final PersistedOccurrenceActionExecutor
                                  executor)
                            if (executor.reminders != null)
                              for (final occurrence in occurrences)
                                OccurrenceReminders(
                                  key: ValueKey(
                                    'reminders:${occurrence.id}:${occurrence.status}:${occurrence.currentScheduledAt}',
                                  ),
                                  occurrence: occurrence,
                                  service: executor.reminders!,
                                  onSaved: widget.onSaved,
                                ),
                        const SizedBox(height: PlanActSpacing.lg),
                        ExpansionTile(
                          title: Text(
                            planActL10n(context).planactAppBuildTitle5,
                          ),
                          children: [
                            Text(planActL10n(context).planactAppBuildChildren4),
                            for (final occurrence in occurrences)
                              _FinancialExpectationOccurrenceRow(
                                occurrence: occurrence,
                                readOnly: !_cycleEnabled,
                                onSaved: () =>
                                    setState(() => _progressRevision++),
                                useCases: FinancialExpectationUseCases(
                                  widget.expectationRepository,
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              const SizedBox(height: PlanActSpacing.xl),
            ],
          ),
        ),
      ),
    ),
  );
}

class _FinancialExpectationOccurrenceRow extends StatefulWidget {
  const _FinancialExpectationOccurrenceRow({
    required this.occurrence,
    this.readOnly = false,
    required this.useCases,
    required this.onSaved,
  });

  final Occurrence occurrence;
  final bool readOnly;
  final FinancialExpectationUseCases useCases;
  final VoidCallback onSaved;

  @override
  State<_FinancialExpectationOccurrenceRow> createState() =>
      _FinancialExpectationOccurrenceRowState();
}

class _FinancialExpectationOccurrenceRowState
    extends State<_FinancialExpectationOccurrenceRow> {
  bool _expanded = false;
  List<FinancialAccount> _accounts = const [];
  bool _loadingAccounts = false;

  Future<void> _expand(bool expanded) async {
    setState(() => _expanded = expanded);
    if (!expanded || _loadingAccounts || _accounts.isNotEmpty) return;
    setState(() => _loadingAccounts = true);
    try {
      final accounts = await widget.useCases.repository.listAccounts();
      if (mounted) setState(() => _accounts = accounts);
    } finally {
      if (mounted) setState(() => _loadingAccounts = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheduled = widget.occurrence.currentScheduledAt;
    final dateLabel = scheduled is DateTime
        ? PersianDateFormatter.date(JalaliDate.fromDateTime(scheduled))
        : planActL10n(context).planactAppDateLabelMessage;
    return Card(
      child: ExpansionTile(
        initiallyExpanded: false,
        onExpansionChanged: _expand,
        title: Text(dateLabel),
        subtitle: Text(planActL10n(context).planactAppBuildSubtitle),
        children: [
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: _loadingAccounts
                  ? const LinearProgressIndicator()
                  : FinancialExpectationEditor(
                      readOnly: widget.readOnly,
                      occurrenceId: widget.occurrence.id,
                      useCases: widget.useCases,
                      accounts: _accounts,
                      onSaved: widget.onSaved,
                    ),
            ),
        ],
      ),
    );
  }
}

String _statusLabel(CommitmentStatus status) => switch (status) {
  CommitmentStatus.active => PersianCopy.planactAppCommitmentStatusActive,
  CommitmentStatus.paused => PersianCopy.planactAppCommitmentStatusPaused,
  CommitmentStatus.completed => PersianCopy.planactAppCommitmentStatusCompleted,
  CommitmentStatus.cancelled => PersianCopy.occurrenceCancelled,
  CommitmentStatus.archived => PersianCopy.planactAppCommitmentStatusArchived,
};

String _kindLabel(CommitmentKind kind) => switch (kind) {
  CommitmentKind.oneOff => PersianCopy.planactAppCommitmentKindOneOff,
  CommitmentKind.recurring => PersianCopy.planactAppCommitmentKindRecurring,
};

String _priorityLabel(CommitmentPriority priority) => switch (priority) {
  CommitmentPriority.low => PersianCopy.planactAppCommitmentPriorityLow,
  CommitmentPriority.normal => PersianCopy.planactAppCommitmentPriorityNormal,
  CommitmentPriority.high => PersianCopy.planactAppCommitmentPriorityHigh,
  CommitmentPriority.urgent => PersianCopy.planactAppCommitmentPriorityUrgent,
};
