import 'package:planact/features/reconciliation/application/financial_relationship_reader.dart';
import 'package:planact/features/reconciliation/application/financial_relationship_summary.dart';
import 'package:planact/features/reconciliation/data/drift_financial_relationship_reader.dart';
import 'package:planact/features/reconciliation/presentation/related_financial_relationships.dart';
import 'package:planact/features/commitments/presentation/commitment_cycles_section.dart';
import 'package:planact/features/commitments/application/commitment_cycles.dart';
import 'package:planact/features/commitments/domain/commitment_cycle.dart';
import 'package:planact/features/inbox/application/sms_detection_notifications.dart';
import 'package:planact/features/inbox/data/drift_sms_detection_notification_store.dart';
import 'package:planact/features/inbox/data/android_sms_detection_notifications.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/calendar/presentation/calendar_visibility_controller.dart';
import 'package:planact/features/calendar/data/drift_calendar_transaction_reader.dart';
import 'package:planact/features/commitments/application/commitment_progress_reader.dart';
import 'package:planact/features/commitments/data/drift_commitment_progress_reader.dart';
import 'package:planact/features/commitments/presentation/commitment_progress_section.dart';
import 'package:planact/features/search/application/search_reader.dart';
import 'package:planact/features/search/data/drift_search_reader.dart';
import 'package:planact/features/search/presentation/search_page.dart';
import 'package:planact/features/notes/application/calendar_note_repository.dart';
import 'package:planact/features/notes/data/drift_calendar_note_repository.dart';
import 'package:planact/features/notes/domain/calendar_note.dart';
import 'package:planact/features/notes/presentation/calendar_note_editor.dart';
import 'package:planact/core/application/undo_token.dart';
import 'package:planact/core/presentation/undo_feedback.dart';
import 'package:planact/features/scheduling/application/schedule_undo.dart';
import 'package:planact/features/scheduling/presentation/schedule_undo_button.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/features/commitments/data/drift_commitment_correction_repository.dart';
import 'package:planact/features/commitments/presentation/commitment_correction_card.dart';
import 'package:planact/features/scheduling/application/extend_recurring_schedules.dart';
import 'package:planact/features/commitments/presentation/commitment_color_picker.dart';
import 'package:planact/features/commitments/presentation/commitment_browse_sheet.dart';
import 'package:planact/features/calendar/application/holiday_package_service.dart';
import 'package:planact/features/calendar/presentation/holiday_package_settings_card.dart';
import 'package:planact/features/backup/presentation/backup_settings_card.dart';
import 'package:planact/features/calendar/domain/holiday_provider.dart';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:planact/app/quick_add_fab.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:planact/core/presentation/holiday_provider_scope.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/classification/data/drift_tag_repository.dart';
import 'package:planact/features/classification/presentation/tag_controls.dart';
import 'package:planact/features/reminders/domain/reminder.dart';
import 'package:planact/features/reports/data/drift_reports_reader.dart';
import 'package:planact/features/reports/application/repository_reports_reader.dart';
import 'package:planact/features/reports/presentation/reports_page.dart';
import 'package:planact/features/reminders/presentation/occurrence_reminders.dart';
import 'package:planact/features/scheduling/application/edit_commitment_schedule.dart';
import 'package:planact/features/scheduling/domain/schedule_definition.dart';
import 'package:planact/features/scheduling/presentation/edit_schedule_dialog.dart';
import 'package:planact/features/actuals/data/drift_actual_repository.dart';
import 'package:planact/core/application/command_gate.dart';
import 'package:planact/features/backup/application/backup_actions.dart';
import 'package:planact/app/app_lock.dart';
import 'package:planact/features/inbox/application/android_sms_source.dart';
import 'package:planact/features/inbox/presentation/sms_sync_controller.dart';
import 'package:planact/app/app_settings.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/core/localization/persian_date_formatter.dart';
import 'package:planact/core/localization/persian_numbers.dart';
import 'package:planact/core/time/jalali_date.dart';
import 'package:planact/core/ids/stable_id.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/app/theme/theme_preset_controller.dart';
import 'package:planact/app/theme/planact_radius.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/app/theme/commitment_identity_palette.dart';
import 'package:planact/features/commitments/application/commitment_repository.dart';
import 'package:planact/features/commitments/application/checklist_repository.dart';
import 'package:planact/features/commitments/data/drift_checklist_repository.dart';
import 'package:planact/features/commitments/presentation/commitment_checklist_section.dart';
import 'package:planact/features/search/domain/search.dart';
import 'package:planact/features/commitments/application/commitment_plan_use_case.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/commitments/data/drift_commitment_plan_repository.dart';
import 'package:planact/features/commitments/application/commitment_use_cases.dart';
import 'package:planact/features/commitments/domain/commitment.dart';
import 'package:planact/features/commitments/domain/commitment_checklist.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/inbox/application/inbox_use_cases.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/presentation/inbox_page.dart';
import 'package:planact/features/finance/application/financial_expectation_use_cases.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/data/drift_financial_expectation_repository.dart';
import 'package:planact/features/finance/presentation/finance_page.dart';
import 'package:planact/features/finance/presentation/financial_expectation_editor.dart';
import 'package:planact/features/help/presentation/help_faq_page.dart';
import 'package:planact/features/settings/presentation/about_page.dart';
import 'package:planact/features/settings/presentation/app_version_info.dart';
import 'package:planact/features/settings/presentation/settings_page.dart';
import 'package:planact/features/scheduling/application/occurrence_actions.dart';
import 'package:planact/features/scheduling/presentation/occurrence_action_row.dart';
import 'package:planact/features/scheduling/domain/occurrence.dart';
import 'package:planact/features/today/application/attention_engine.dart';
import 'package:planact/features/today/presentation/today_page.dart';
import 'package:planact/features/calendar/presentation/calendar_page.dart';
import 'package:planact/features/calendar/presentation/planned_occurrence_widgets.dart';
import 'package:planact/features/scheduling/application/planned_occurrences.dart';
import 'package:planact/features/capture/presentation/quick_capture_sheet.dart';
import 'package:planact/features/commitments/application/commitment_draft.dart';
import 'package:planact/features/sessions/data/drift_session_repositories.dart';
import 'package:planact/features/quick_add/presentation/quick_add_sheet.dart';
import 'package:planact/features/reminders/application/reminder_service.dart';
import 'package:planact/features/reminders/application/reminder_platform.dart';
import 'package:planact/features/reminders/data/drift_reminder_repository.dart';
import 'package:planact/core/money/money.dart';
import 'package:planact/features/reconciliation/data/drift_relationship_target_reader.dart';
import 'package:planact/features/reconciliation/data/drift_relationship_page_loader.dart';
import 'package:planact/features/reconciliation/application/contextual_reconciliation.dart';
import 'package:planact/features/reconciliation/application/relationship_review_repository.dart';
import 'package:planact/features/reconciliation/domain/relationship_review.dart';
import 'package:planact/features/reconciliation/application/reconciliation_use_cases.dart';
import 'package:planact/features/reconciliation/data/drift_reconciliation_repository.dart';
import 'package:planact/features/reconciliation/presentation/transaction_relationship_page.dart';
import 'package:planact/features/reconciliation/presentation/related_financial_relationships_page.dart';
import 'package:planact/features/reconciliation/presentation/relationship_queue_page.dart';
import 'package:planact/features/reconciliation/application/bulk_relationship_review.dart';

class PlanActApp extends StatefulWidget {
  const PlanActApp({
    super.key,
    this.repository,
    this.tagRepository,
    this.planRepository,
    this.holidayPackages,
    this.backupActions,
    this.backupMessage,
    this.smsSource,
  });
  final AndroidSmsSource? smsSource;
  final HolidayPackageService? holidayPackages;
  final BackupActions? backupActions;
  final String? backupMessage;

  final CommitmentRepository? repository;
  final TagRepository? tagRepository;
  final CommitmentPlanRepository? planRepository;

  @override
  State<PlanActApp> createState() => _PlanActAppState();
}

class _PlanActAppState extends State<PlanActApp> {
  ThemeMode _themeMode = ThemeMode.system;
  late final ThemePresetController _themePresets;
  AppBackground _background = AppBackground.none;
  bool _showArchivedAccounts = false;
  bool _showTransactionCorrectionHistory = false;
  bool _backgroundLoaded = true;
  bool _backgroundLoadFailed = false;
  AppSettings? _settings;
  late MoneyUnitController _moneyUnits;
  String? _moneyUnitError;
  bool _appLockEnabled = false;
  bool _appLockSettingLoaded = false;
  String? _appLockSettingError;
  late final AppLockController _appLockController = AppLockController(
    authenticator: LocalAppAuthenticator(),
  );

  @override
  void initState() {
    super.initState();
    final repository = widget.repository;
    if (repository is DriftCommitmentRepository) {
      _settings = AppSettings(repository.database);
      _settings!.readThemeMode().then((mode) {
        if (mounted) setState(() => _themeMode = mode);
      });
      _backgroundLoaded = false;
      _loadBackground();
      _loadShowArchivedAccounts();
      _loadShowTransactionCorrectionHistory();
      _loadAppLockSetting();
    }
    _themePresets = ThemePresetController(_settings)
      ..addListener(_refreshTheme)
      ..load();
    _moneyUnits = MoneyUnitController(_settings);
    _loadMoneyUnit();
  }

  void _refreshTheme() {
    if (mounted) setState(() {});
  }

  Future<void> _loadMoneyUnit() async {
    try {
      await _moneyUnits.load();
      if (mounted) setState(() => _moneyUnitError = null);
    } catch (_) {
      if (mounted) {
        setState(
          () => _moneyUnitError = PersianCopy.planactAppLoadMoneyUnitMessage,
        );
      }
    }
  }

  @override
  void dispose() {
    _themePresets.dispose();
    _moneyUnits.dispose();
    super.dispose();
  }

  Future<void> _loadAppLockSetting() async {
    try {
      final enabled = await _settings!.readAppLockEnabled();
      if (enabled) _appLockController.lock();
      if (mounted) {
        setState(() {
          _appLockEnabled = enabled;
          _appLockSettingLoaded = true;
          _appLockSettingError = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _appLockSettingError =
              PersianCopy.planactAppLoadAppLockSettingMessage,
        );
      }
    }
  }

  Future<void> _loadBackground() async {
    if (_backgroundLoadFailed && mounted) {
      setState(() {
        _backgroundLoaded = false;
        _backgroundLoadFailed = false;
      });
    }
    try {
      final background = await _settings!.readBackground();
      if (mounted) {
        setState(() {
          _background = background;
          _backgroundLoaded = true;
          _backgroundLoadFailed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _backgroundLoaded = true;
          _backgroundLoadFailed = true;
        });
      }
    }
  }

  Future<void> _setBackground(AppBackground background) async {
    final settings = _settings;
    if (settings == null) throw StateError('Persistent settings unavailable');
    await settings.writeBackground(background);
    if (mounted) setState(() => _background = background);
  }

  Future<void> _loadShowTransactionCorrectionHistory() async {
    try {
      final value = await _settings!.readShowTransactionCorrectionHistory();
      if (mounted) setState(() => _showTransactionCorrectionHistory = value);
    } catch (_) {
      // Preserve the effective preference on read failure.
    }
  }

  Future<void> _setShowTransactionCorrectionHistory(bool enabled) async {
    final settings = _settings;
    if (settings == null) throw StateError('Persistent settings unavailable');
    await settings.writeShowTransactionCorrectionHistory(enabled);
    if (mounted) setState(() => _showTransactionCorrectionHistory = enabled);
  }

  Future<void> _loadShowArchivedAccounts() async {
    try {
      final value = await _settings!.readShowArchivedAccounts();
      if (mounted) setState(() => _showArchivedAccounts = value);
    } catch (_) {
      if (mounted) setState(() => _showArchivedAccounts = false);
    }
  }

  Future<void> _setShowArchivedAccounts(bool enabled) async {
    final settings = _settings;
    if (settings == null) throw StateError('Persistent settings unavailable');
    await settings.writeShowArchivedAccounts(enabled);
    if (mounted) setState(() => _showArchivedAccounts = enabled);
  }

  bool _changingAppLock = false;

  Future<void> _setAppLock(bool enabled) async {
    if (_changingAppLock) throw StateError('App lock change already running');
    if (enabled == _appLockEnabled) return;
    _changingAppLock = true;
    try {
      final settings = _settings;
      if (settings == null) throw StateError('Persistent settings unavailable');
      await _appLockController.changeSetting(
        enabled: enabled,
        persist: settings.writeAppLockEnabled,
      );
      if (!mounted) return;
      setState(() => _appLockEnabled = enabled);
    } finally {
      _changingAppLock = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => planActL10n(context).appName,
      locale: const Locale('fa'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      debugShowCheckedModeBanner: false,
      theme: _themeWithBackground(
        PlanActTheme.light(preset: _themePresets.preset),
        _background,
      ),
      darkTheme: _themeWithBackground(
        PlanActTheme.dark(preset: _themePresets.preset),
        _background,
      ),
      themeMode: _themeMode,
      builder: (context, child) => ThemePresetScope(
        controller: _themePresets,
        child: HolidayProviderScope(
          readProvider: () =>
              widget.holidayPackages?.provider ??
              const IranianHolidayProvider(),
          child: MoneyUnitScope(
            controller: _moneyUnits,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_background.assetPath case final assetPath?)
                    ExcludeSemantics(
                      child: IgnorePointer(
                        child: Image.asset(
                          assetPath,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        ),
                      ),
                    ),
                  if (_background.assetPath != null)
                    IgnorePointer(
                      child: ColoredBox(
                        color: Theme.of(context).colorScheme.surface
                            .withValues(alpha: 0.52),
                      ),
                    ),
                  AppLockGate(
                    enabled: _appLockEnabled,
                    controller: _appLockController,
                    child: !_moneyUnits.ready
                        ? Scaffold(
                            body: Center(
                              child: _moneyUnitError == null
                                  ? const CircularProgressIndicator()
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(_moneyUnitError!),
                                        TextButton(
                                          onPressed: _loadMoneyUnit,
                                          child: Text(
                                            planActL10n(context).commonRetry,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          )
                        : child ?? const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      home: _settings != null && !_backgroundLoaded
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _backgroundLoadFailed
          ? Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(planActL10n(context).settingsBackgroundLoadError),
                    TextButton(
                      onPressed: _loadBackground,
                      child: Text(planActL10n(context).commonRetry),
                    ),
                  ],
                ),
              ),
            )
          : !_appLockSettingLoaded && _settings != null
          ? Scaffold(
              body: Center(
                child: _appLockSettingError == null
                    ? const CircularProgressIndicator()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_appLockSettingError!),
                          TextButton(
                            onPressed: _loadAppLockSetting,
                            child: Text(planActL10n(context).commonRetry),
                          ),
                        ],
                      ),
              ),
            )
          : HomeShell(
              smsSource: widget.smsSource,
              holidayPackages: widget.holidayPackages,
              backupActions: widget.backupActions,
              backupMessage: widget.backupMessage,
              repository: widget.repository,
              tagRepository: widget.tagRepository,
              planRepository: widget.planRepository,
              settings: _settings,
              showTransactionCorrectionHistory:
                  _showTransactionCorrectionHistory,
              onShowTransactionCorrectionHistoryChanged:
                  _setShowTransactionCorrectionHistory,
              showArchivedAccounts: _showArchivedAccounts,
              onShowArchivedAccountsChanged: _setShowArchivedAccounts,
              themeMode: _themeMode,
              appLockEnabled: _appLockEnabled,
              appLockController: _appLockController,
              onAppLockChanged: _setAppLock,
              onThemeModeChanged: (mode) async {
                setState(() => _themeMode = mode);
                await _settings?.writeThemeMode(mode);
              },
              background: _background,
              onBackgroundChanged: _settings == null ? null : _setBackground,
            ),
    );
  }
}

ThemeData _themeWithBackground(ThemeData theme, AppBackground background) =>
    theme.copyWith(
      scaffoldBackgroundColor: background.assetPath == null
          ? theme.colorScheme.surface
          : Colors.transparent,
      appBarTheme: theme.appBarTheme.copyWith(
        backgroundColor: background.assetPath == null
            ? theme.appBarTheme.backgroundColor
            : theme.colorScheme.surface.withValues(alpha: 0.72),
      ),
      cardTheme: theme.cardTheme.copyWith(
        color: background.assetPath == null
            ? theme.cardTheme.color
            : theme.colorScheme.surfaceContainer.withValues(alpha: 0.62),
      ),
      navigationBarTheme: theme.navigationBarTheme.copyWith(
        backgroundColor: background.assetPath == null
            ? theme.navigationBarTheme.backgroundColor
            : theme.colorScheme.surface.withValues(alpha: 0.72),
      ),
      bottomSheetTheme: theme.bottomSheetTheme.copyWith(
        backgroundColor: background.assetPath == null
            ? theme.bottomSheetTheme.backgroundColor
            : theme.colorScheme.surfaceContainer.withValues(alpha: 0.84),
      ),
      dialogTheme: theme.dialogTheme.copyWith(
        backgroundColor: background.assetPath == null
            ? theme.dialogTheme.backgroundColor
            : theme.colorScheme.surfaceContainer.withValues(alpha: 0.84),
      ),
      popupMenuTheme: theme.popupMenuTheme.copyWith(
        color: background.assetPath == null
            ? theme.popupMenuTheme.color
            : theme.colorScheme.surfaceContainer.withValues(alpha: 0.84),
      ),
    );

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    this.repository,
    this.tagRepository,
    this.planRepository,
    this.settings,
    this.holidayPackages,
    this.backupActions,
    this.backupMessage,
    this.smsSource,
    this.themeMode = ThemeMode.system,
    this.showTransactionCorrectionHistory = false,
    this.onShowTransactionCorrectionHistoryChanged,
    this.showArchivedAccounts = false,
    this.onShowArchivedAccountsChanged,
    this.background = AppBackground.none,
    this.onBackgroundChanged,
    this.appLockEnabled = false,
    this.appLockController,
    this.onAppLockChanged = _ignoreAppLockChange,
    this.onThemeModeChanged = _ignoreThemeChange,
  });

  static void _ignoreThemeChange(ThemeMode _) {}
  static Future<void> _ignoreAppLockChange(bool _) async {}

  final CommitmentRepository? repository;
  final AndroidSmsSource? smsSource;
  final TagRepository? tagRepository;
  final CommitmentPlanRepository? planRepository;
  final AppSettings? settings;
  final HolidayPackageService? holidayPackages;
  final BackupActions? backupActions;
  final String? backupMessage;
  final ThemeMode themeMode;
  final bool showTransactionCorrectionHistory;
  final Future<void> Function(bool enabled)?
  onShowTransactionCorrectionHistoryChanged;
  final bool showArchivedAccounts;
  final Future<void> Function(bool enabled)? onShowArchivedAccountsChanged;
  final AppBackground background;
  final Future<void> Function(AppBackground background)? onBackgroundChanged;
  final bool appLockEnabled;
  final AppLockController? appLockController;
  final Future<void> Function(bool enabled) onAppLockChanged;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  static const _quickAddSize = 56.0;
  // Reserve the floating footprint plus a clear visual gap inside scroll
  // content, never the viewport.
  static const _quickAddScrollClearance =
      _quickAddSize + kFloatingActionButtonMargin + PlanActSpacing.sm;

  late final CalendarNoteRepository _noteRepository =
      _repository is DriftCommitmentRepository
      ? DriftCalendarNoteRepository(_repository.database)
      : InMemoryCalendarNoteRepository();
  int _notesRevision = 0;
  late final CalendarVisibilityController _calendarVisibility =
      CalendarVisibilityController(widget.settings)
        ..addListener(_calendarVisibilityChanged)
        ..load();

  void _calendarVisibilityChanged() {
    if (mounted) setState(() {});
  }

  late final PageController _pageController = PageController();
  late final CommitmentRepository _repository =
      widget.repository ?? InMemoryCommitmentRepository();
  late final TagRepository _tagRepository =
      widget.tagRepository ??
      (_repository is DriftCommitmentRepository
          ? DriftTagRepository(_repository.database)
          : InMemoryTagRepository());
  late final CommitmentPlanRepository _planRepository =
      widget.planRepository ??
      (_repository is DriftCommitmentRepository
          ? DriftCommitmentPlanRepository(_repository.database)
          : InMemoryCommitmentPlanRepository());
  late final EntitlementPlanRepository? _entitlementRepository =
      _repository is DriftCommitmentRepository
      ? DriftEntitlementPlanRepository(_repository.database)
      : null;
  Future<bool> _enableReminders() async {
    final repository = _repository;
    if (repository is! DriftCommitmentRepository) return false;
    final platform = AndroidReminderPlatformAdapter();
    return CommandGate.runFor(repository, () async {
      if (!await platform.requestPermission()) return false;
      if (!await platform.requestExactAlarmPermission()) return false;
      final rules = await DriftReminderRepository(repository.database)
          .listRules();
      if (rules.any((r) => r.enabled && r.delivery == ReminderDelivery.alarm) &&
          !await platform.requestAlarmChannelPermission()) {
        return false;
      }
      await ReminderService(
        repository: DriftReminderRepository(repository.database),
        platform: platform,
      ).reconcile(now: DateTime.now().toUtc());
      return true;
    });
  }

  late final CreateCommitmentPlan _createCommitmentPlan = CreateCommitmentPlan(
    commitments: _repository,
    plans: _planRepository,
    entitlements: _entitlementRepository,
    financialExpectations: _expectationUseCases,
    checklists: _checklists,
    reminderService: _repository is DriftCommitmentRepository
        ? ReminderService(
            repository: DriftReminderRepository(_repository.database),
            platform: AndroidReminderPlatformAdapter(),
          )
        : null,
  );
  int _selectedIndex = 0;
  final GlobalKey<FinancePageState> _financePageKey =
      GlobalKey<FinancePageState>();
  late final FinanceRepository _financeRepository =
      _repository is DriftCommitmentRepository
      ? DriftFinanceRepository(_repository.database)
      : InMemoryFinanceRepository();
  List<Commitment> _commitments = const [];
  final _commitmentViewsRevision = ValueNotifier<int>(0);
  final Map<String, List<DateTime>> _scheduledDates = {};
  Map<String, List<Occurrence>> _calendarOccurrences = {};
  Map<StableId, CommitmentChecklist> _checklistSnapshots = {};
  List<ReminderRule> _calendarReminderRules = [];
  TodayDashboard? _todayDashboard;
  TodayActionCenter? _todayActionCenter;
  String? _todayError;
  Future<void>? _refreshInFlight;
  bool _refreshAgain = false;
  final AttentionEngine _attentionEngine = const AttentionEngine();
  late final FinancialExpectationRepository _expectationRepository =
      _repository is DriftCommitmentRepository
      ? DriftFinancialExpectationRepository(_repository.database)
      : InMemoryFinancialExpectationRepository();
  late final FinancialExpectationUseCases _expectationUseCases =
      FinancialExpectationUseCases(_expectationRepository);

  late final InboxUseCases _inboxUseCases = InboxUseCases(
    _repository is DriftCommitmentRepository
        ? DriftInboxRepository(_repository.database)
        : InMemoryInboxRepository(),
  );
  late final AndroidSmsSource _smsSource =
      widget.smsSource ?? AndroidSmsSource();
  SmsSyncController? _smsSync;
  SmsDetectionNotifications? _smsNotifications;
  final _smsNotificationPlatform = AndroidSmsDetectionNotifications();
  String? _notificationTarget;
  bool _openingNotification = false;

  Future<void> _checkNotificationTap() async {
    if (_smsNotifications == null || _openingNotification || !mounted) return;
    try {
      _notificationTarget ??= await _smsNotificationPlatform.takeTap();
      if (_notificationTarget == null || !mounted) return;
      if (widget.appLockController?.isLocked == true) return;
      _openingNotification = true;
      final target = _notificationTarget!;
      final item = await _smsNotifications!.resolveTap(target);
      if (!mounted || widget.appLockController?.isLocked == true) return;
      _notificationTarget = null;
      await _openInboxFromNotification(item?.id, pendingOnly: true);
    } catch (_) {
      if (mounted) _showMessage(PersianCopy.smsDetectionFailure);
    } finally {
      _openingNotification = false;
    }
  }

  void _notificationLockChanged() {
    if (widget.appLockController?.isLocked != true) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _checkNotificationTap(),
      );
    }
  }

  void _smsSyncChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshWithSms() async {
    await _smsSync?.refresh();
    await _refresh();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _calendarVisibility;
    if (_repository is DriftCommitmentRepository) {
      _smsNotifications = SmsDetectionNotifications(
        store: DriftSmsDetectionNotificationStore(_repository.database),
        platform: _smsNotificationPlatform,
        suggestions: _inboxUseCases.repository.listSuggestions,
      );
      _smsSync = SmsSyncController(
        notifications: _smsNotifications,
        inbox: _inboxUseCases,
        source: _smsSource,
        onChanged: _refresh,
      )..addListener(_smsSyncChanged);
      _smsSync!.start();
    }
    _smsNotificationPlatform.listenForTaps(_checkNotificationTap);
    widget.appLockController?.addListener(_notificationLockChanged);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _checkNotificationTap(),
    );
    _maintainSchedules();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _maintainSchedules();
      _checkNotificationTap();
    }
  }

  Future<void> _maintainSchedules() async {
    try {
      final plans = _planRepository;
      if (plans is RecurringScheduleMaintenance) {
        await ExtendRecurringSchedules(plans as RecurringScheduleMaintenance)
            .call(DateTime.now());
      }
      await _refresh();
      if (_repository case final DriftCommitmentRepository repository) {
        try {
          final reminderRepository = DriftReminderRepository(
            repository.database,
          );
          final reminderPlatform = AndroidReminderPlatformAdapter();
          await ReminderService(
            repository: reminderRepository,
            platform: reminderPlatform,
          ).reconcile(now: DateTime.now().toUtc());
          final settings = widget.settings;
          if (settings != null) {
            await MorningReminderCoordinator(
              settings: settings,
              store: reminderRepository,
              platform: reminderPlatform,
            ).onDeviceUnlocked();
          }
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(PersianCopy.planactAppMaintainSchedulesContent),
              ),
            );
          }
        }
      }
    } catch (_) {
      await _refresh();
      if (mounted) {
        setState(
          () => _todayError = PersianCopy.planactAppMaintainSchedulesMessage,
        );
      }
    }
  }

  Future<void> _tagsChanged() => _refresh(throwOnFailure: true);

  Future<void> _refresh({bool throwOnFailure = false}) async {
    final inFlight = _refreshInFlight;
    if (inFlight != null) {
      _refreshAgain = true;
      try {
        await inFlight;
      } catch (_) {
        if (throwOnFailure) rethrow;
      }
      return;
    }

    final future = _drainRefreshes();
    _refreshInFlight = future;
    try {
      await future;
    } catch (_) {
      if (throwOnFailure) rethrow;
    } finally {
      if (identical(_refreshInFlight, future)) _refreshInFlight = null;
    }
  }

  Future<void> _drainRefreshes() async {
    do {
      _refreshAgain = false;
      await _performRefresh();
    } while (_refreshAgain);
  }

  Future<void> _performRefresh() async {
    try {
      final persisted = await _repository.list();
      final allTags = await _tagRepository.list();
      final memberships = _tagRepository is BatchTagRepository
          ? await (_tagRepository as BatchTagRepository).tagsForMany(
              persisted.map((item) => item.id.value),
              TaggableType.commitment,
            )
          : null;
      final labelsById = {for (final tag in allTags) tag.id: tag.label};
      final items = <Commitment>[];
      for (final item in persisted) {
        final ids =
            memberships?[item.id.value] ??
            await _tagRepository.tagsFor(
              item.id.value,
              TaggableType.commitment,
            );
        items.add(item.withTags({for (final id in ids) ?labelsById[id]}));
      }
      final schedules = <String, List<DateTime>>{};
      final plans = <StableId, List<Occurrence>>{};
      final checklists = <StableId, CommitmentChecklist>{};
      for (final item in items) {
        final cycles = await _planRepository.listByCommitmentId(item.id);
        final occurrences = [for (final plan in cycles) ...plan.occurrences];
        plans[item.id] = occurrences;
        schedules[item.id.value] = [
          for (final occurrence in occurrences)
            if (occurrence.currentScheduledAt case final DateTime date)
              date.isUtc ? date.toLocal() : date
            else if (occurrence.currentScheduledAt case final LocalDate date)
              DateTime(date.year, date.month, date.day),
        ];
        try {
          final snapshot = await _checklists.load(item.id);
          checklists[item.id] = snapshot.list;
        } catch (_) {
          // A checklist read must not hide the commitment or block Today.
        }
      }
      final reminderRules =
          await _createCommitmentPlan.reminderService?.repository.listRules() ??
          <ReminderRule>[];
      final expectations = await _expectationRepository.listExpectations();
      final matches = await _expectationRepository.listMatches();
      final accounts = await _financeRepository.listAccounts();
      final entries = await _financeRepository.listEntries();
      final inboxSuggestions = await _inboxUseCases.listPendingSuggestions();
      final transactionMemberships = _tagRepository is BatchTagRepository
          ? await (_tagRepository as BatchTagRepository).tagsForMany(
              entries.map((entry) => entry.id.value),
              TaggableType.accountEntry,
            )
          : null;
      final transactionTags = <StableId, List<String>>{};
      for (final entry in entries) {
        final ids =
            transactionMemberships?[entry.id.value] ??
            await _tagRepository.tagsFor(
              entry.id.value,
              TaggableType.accountEntry,
            );
        transactionTags[entry.id] = [for (final id in ids) ?labelsById[id]]
          ..sort();
      }
      final reviewEntries = <RelationshipReviewEntry>[];
      final reviewRepository = _reconciliation.repository;
      if (reviewRepository is RelationshipReviewRepository) {
        for (final entry in entries) {
          reviewEntries.addAll(
            await (reviewRepository as RelationshipReviewRepository)
                .reviewHistory(entry),
          );
        }
      }
      final dashboard = _attentionEngine.build(
        now: DateTime.now(),
        commitments: items,
        plans: plans,
        expectations: expectations,
        matches: matches,
        inboxSuggestions: inboxSuggestions,
        entries: entries,
        accounts: accounts,
        reviewEntries: reviewEntries,
        transactionTags: transactionTags,
      );
      final actionCenter = _attentionEngine.buildActionCenter(
        now: DateTime.now(),
        commitments: items,
        plans: plans,
        expectations: expectations,
        matches: matches,
        inboxSuggestions: inboxSuggestions,
        entries: entries,
        accounts: accounts,
        reviewEntries: reviewEntries,
        transactionTags: transactionTags,
      );
      if (mounted) {
        setState(() {
          _commitments = items;
          _calendarOccurrences = {
            for (final entry in plans.entries) entry.key.value: entry.value,
          };
          _checklistSnapshots = checklists;
          _calendarReminderRules = reminderRules;
          _scheduledDates
            ..clear()
            ..addAll(schedules);
          _todayDashboard = dashboard;
          _todayActionCenter = actionCenter;
          _todayError = null;
        });
        _commitmentViewsRevision.value++;
      }
    } catch (_) {
      if (mounted) {
        setState(() => _todayError = PersianCopy.planactAppRefreshMessage);
        _commitmentViewsRevision.value++;
      }
      rethrow;
    }
  }

  Future<void> _toggleChecklistItem(
    StableId commitmentId,
    StableId itemId,
    bool checked,
  ) async {
    final snapshot = await _checklists.load(commitmentId);
    final item = snapshot.list.items
        .where((candidate) => candidate.id == itemId && !candidate.removed)
        .firstOrNull;
    if (item == null || !snapshot.editable) return;
    await SaveChecklist(_checklists)(
      snapshot.list.change(itemId, checked: checked),
      expectedRevision: snapshot.list.revision,
    );
    await _refresh();
  }

  late final ReconciliationUseCases _reconciliation = ReconciliationUseCases(
    _repository is DriftCommitmentRepository
        ? DriftReconciliationRepository(_repository.database)
        : InMemoryReconciliationRepository(),
  );

  Future<void> _openRelationshipQueue() async {
    final repository = _reconciliation.repository;
    if (repository is! RelationshipReviewRepository) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RelationshipQueuePage(
          queue: RelationshipQueue(
            _financeRepository,
            repository as RelationshipReviewRepository,
            tags: _tagRepository,
          ),
          onOpen: _openRelationship,
          onReview: (id, remaining) async {
            final completed = await Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => TransactionRelationshipPage(
                  transactionId: id,
                  reviewRemaining: remaining,
                  relationshipReader: _financialRelationships,
                  onOpenCommitment: _openCommitmentDetails,
                  onOpenTransaction: _openRelatedTransaction,
                  flow: ContextualReconciliation(
                    finance: _financeRepository,
                    commitments: _repository,
                    plans: _planRepository,
                    reconciliation: _reconciliation,
                    tags: _tagRepository,
                    targetReader: _repository is DriftCommitmentRepository
                        ? DriftRelationshipTargetReader(_repository.database)
                        : null,
                    pageLoader: _repository is DriftCommitmentRepository
                        ? DriftRelationshipPageLoader(_repository.database).load
                        : null,
                  ),
                ),
              ),
            );
            await _refresh();
            await _financePageKey.currentState?.refreshData();
            return completed;
          },
          onDataChanged: () async {
            await _refresh();
            await _financePageKey.currentState?.refreshData();
          },
        ),
      ),
    );
    await _refresh();
    await _financePageKey.currentState?.refreshData();
  }

  late final FinancialRelationshipSummaryReader? _relationshipSummaries =
      _repository is DriftCommitmentRepository
      ? DriftFinancialRelationshipReader(_repository.database)
      : null;

  FinancialRelationshipReader? get _financialRelationships =>
      _repository is DriftCommitmentRepository
      ? DriftFinancialRelationshipReader(_repository.database)
      : null;

  Future<void> _openRelatedTransaction(RelatedFinancialTransaction row) async {
    if (row.account == null) {
      await _openRelationship(row.transaction.id);
      return;
    }
    await _openSearchFinancial(
      TransactionSearchTarget(row.transaction, row.account!),
    );
  }

  Future<void> _openRelatedRelationships({
    StableId? commitmentId,
    StableId? transactionId,
  }) async {
    final reader = _financialRelationships;
    if (reader == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RelatedFinancialRelationshipsPage(
          reader: reader,
          commitmentId: commitmentId,
          transactionId: transactionId,
          onOpenCommitment: _openCommitmentDetails,
          onOpenTransaction: _openRelatedTransaction,
          onReturned: _refresh,
        ),
      ),
    );
    await _refresh();
    await _financePageKey.currentState?.refreshData();
  }

  Future<void> _openRelatedCommitments(StableId transactionId) =>
      _openRelatedRelationships(transactionId: transactionId);

  Future<void> _openRelationship(StableId transactionId) async {
    final reader = _financialRelationships;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TransactionRelationshipPage(
          transactionId: transactionId,
          relationshipReader: reader,
          onOpenCommitment: _openCommitmentDetails,
          onOpenTransaction: _openRelatedTransaction,
          onOpenQueue: _openRelationshipQueue,
          flow: ContextualReconciliation(
            finance: _financeRepository,
            commitments: _repository,
            plans: _planRepository,
            reconciliation: _reconciliation,
            tags: _tagRepository,
            targetReader: _repository is DriftCommitmentRepository
                ? DriftRelationshipTargetReader(_repository.database)
                : null,
            pageLoader: _repository is DriftCommitmentRepository
                ? DriftRelationshipPageLoader(_repository.database).load
                : null,
          ),
        ),
      ),
    );
    // Nested commands can commit even when the outer route returns via Back.
    // Refresh retained lists without replacing routes or their form drafts.
    await _refresh();
    await _financePageKey.currentState?.refreshData();
    if (saved == true) {
      _showMessage(PersianCopy.planactAppOpenRelationshipMessage);
    }
  }

  Future<void> _openInbox() => _openInboxFromNotification(null);

  Future<void> _openInboxFromNotification(
    StableId? target, {
    bool pendingOnly = false,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: const Text(PersianCopy.planactAppOpenInboxTitle),
          ),
          body: InboxPage(
            initialReviewId: target,
            pendingOnly: pendingOnly,
            tagRepository: _tagRepository,
            inbox: _inboxUseCases,
            onDataChanged: () async {
              await _smsSync?.reconcileNotifications();
              await _refresh();
              await _financePageKey.currentState?.refreshData();
            },
            finance: _financeRepository,
            onDetermineRelationship: _openRelationship,
            smsSource: _smsSource,
            smsSync: _smsSync,
          ),
        ),
      ),
    );
    await _refresh();
  }

  Future<void> _showCapture() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      builder: (_) => QuickCaptureSheet(
        onSave: _saveCapturedCommitment,
        tagRepository: _tagRepository,
        financeRepository: _financeRepository,
      ),
    );
  }

  Future<void> _saveCapturedCommitment(CommitmentDraft draft) async {
    final startAt = draft.scheduledDates.first;
    final plan = await _createCommitmentPlan(
      title: draft.title,
      startAt: startAt,
      kind: draft.kind,
      priority: draft.priority,
      color: draft.color,
      description: draft.description,
      tags: draft.tags,
      attachmentIds: draft.attachmentIds,
      frequency: draft.frequency,
      recurrenceCalendar: draft.recurrenceCalendar,
      weekdays: draft.weekdays,
      occurrenceCount: draft.termination == RecurrenceTermination.count
          ? draft.occurrenceCount
          : null,
      endDate: draft.termination == RecurrenceTermination.endDate
          ? draft.endDate
          : null,
      reminderOffsets: draft.reminderOffsets,
      reminderDelivery: draft.reminderDelivery,
      entitlementUnits: draft.entitlement == EntitlementDraft.fixedUnits
          ? draft.entitlementUnits
          : null,
      financialDirection: draft.financialMeaning.expectationDirection,
      financialAmount: draft.financialAmount,
      financialAccountId: draft.financialAccountId,
      checklistTitles: draft.checklistTitles,
    );
    try {
      await _refresh();
    } catch (_) {
      _showMessage(PersianCopy.planactAppSaveCapturedCommitmentMessage);
    }
    if (plan.reminderDeliveryPending) {
      _showMessage(PersianCopy.planactAppSaveCapturedCommitmentMessage2);
    }
  }

  void _showMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _showQuickAdd() async {
    final action = await QuickAddSheet.show(context);
    if (!mounted || action == null) return;
    switch (action) {
      case QuickAddAction.note:
        await _showNote();
      case QuickAddAction.commitment:
        await _showCapture();
      case QuickAddAction.expense:
      case QuickAddAction.income:
        await _showQuickFinancialEntry(income: action == QuickAddAction.income);
      case QuickAddAction.transfer:
        await _showQuickTransfer();
    }
  }

  Future<void> _showNote([CalendarNote? note]) async {
    final result = await CalendarNoteEditor.show(
      context,
      _noteRepository,
      note: note,
    );
    if (!mounted) return;
    setState(() => _notesRevision++);
    if (result != null) _showMessage(planActL10n(context).calendarNoteSaved);
  }

  Future<void> _showQuickFinancialEntry({required bool income}) async {
    final accounts = await _financeRepository.listAccounts();
    if (!mounted) return;
    if (accounts.isEmpty) {
      _showMessage(PersianCopy.planactAppShowQuickFinancialEntryMessage);
      _goToFinance();
      return;
    }
    await showModalBottomSheet<QuickFinancialEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      isDismissible: false,
      enableDrag: true,
      builder: (_) => QuickFinancialEntrySheet(
        accounts: accounts,
        income: income,
        tagRepository: _tagRepository,
        onSave: _saveQuickFinancialEntry,
      ),
    );
  }

  Future<void> _saveQuickFinancialEntry(QuickFinancialEntry result) async {
    await FinanceUseCases(_financeRepository).record(
      account: result.account,
      type: result.income ? AccountEntryType.income : AccountEntryType.expense,
      amount: Money(
        minorUnits: result.amount,
        currency: result.account.currency,
      ),
      occurredAt: result.resolveOccurredAt(DateTime.now()),
      note: result.note,
      tags: result.tags,
      primaryReportTagId: result.primaryReportTagId,
      category: result.income ? 'دریافت' : 'عمومی',
    );
    try {
      await _refresh();
      _showMessage(
        result.income
            ? PersianCopy.planactAppSaveQuickFinancialEntryMessage
            : PersianCopy.planactAppSaveQuickFinancialEntryMessage2,
      );
    } catch (_) {
      _showMessage(PersianCopy.planactAppSaveQuickFinancialEntryMessage3);
    }
  }

  Future<void> _showQuickTransfer() async {
    final accounts = await _financeRepository.listAccounts();
    if (!mounted) return;
    if (accounts.length < 2) {
      _showMessage(PersianCopy.planactAppShowQuickTransferMessage);
      _goToFinance();
      return;
    }
    final result = await showModalBottomSheet<QuickTransfer>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      builder: (_) => QuickTransferSheet(accounts: accounts),
    );
    if (!mounted || result == null) return;
    try {
      await FinanceUseCases(_financeRepository).transfer(
        from: result.from,
        to: result.to,
        amount: Money(
          minorUnits: result.amount,
          currency: result.from.currency,
        ),
        occurredAt: DateTime.now(),
      );
      await _refresh();
      if (mounted) {
        _showMessage(PersianCopy.planactAppShowQuickTransferMessage2);
      }
    } catch (_) {
      if (mounted) {
        _showMessage(PersianCopy.planactAppShowQuickTransferMessage3);
      }
    }
  }

  void _goToFinance() {
    setState(() => _selectedIndex = 2);
    _pageController.animateToPage(
      2,
      duration: PlanActMotion.duration(context),
      curve: PlanActMotion.curve,
    );
  }

  Future<void> _showCommitmentActions(Commitment commitment) async {
    final fresh = await _repository.findById(commitment.id);
    if (fresh == null) throw StateError('Commitment no longer exists');
    commitment = fresh;
    final lifecycle = _repository;
    final undo = lifecycle is CommitmentLifecycleRepository
        ? await (lifecycle as CommitmentLifecycleRepository).statusUndo(
            commitment.id,
          )
        : null;
    if (!mounted) return;
    CommitmentFinancialRelationshipSummary? relationshipSummary;
    bool relationshipSummaryFailed = false;
    try {
      relationshipSummary = (await _relationshipSummaries?.readSummaries(
        commitmentIds: [commitment.id],
      ))?.commitments[commitment.id];
    } catch (_) {
      relationshipSummaryFailed = true;
    }
    if (!mounted) return;
    final action = await showModalBottomSheet<Future<void> Function()>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  leading: const Icon(Icons.task_alt),
                  title: Text(commitment.title),
                  subtitle: Text(_statusLabel(commitment.status)),
                ),
                if (relationshipSummaryFailed)
                  ListTile(
                    leading: const Icon(Icons.refresh),
                    title: Text(
                      planActL10n(sheetContext).relatedFinanceLoadError,
                    ),
                    subtitle: Text(planActL10n(sheetContext).commonRetry),
                    onTap: () => Navigator.pop(
                      sheetContext,
                      () => _showCommitmentActions(commitment),
                    ),
                  ),
                if ((relationshipSummary?.activeTransactionCount ?? 0) > 0 ||
                    relationshipSummary?.hasHistory == true)
                  ListTile(
                    key: const ValueKey('commitment-related-transactions'),
                    leading: const Icon(Icons.link),
                    title: Text(
                      planActL10n(sheetContext).relatedTransactionsTitle,
                    ),
                    onTap: () => Navigator.pop(
                      sheetContext,
                      () => _openRelatedRelationships(
                        commitmentId: commitment.id,
                      ),
                    ),
                  ),
                if (commitment.status == CommitmentStatus.active)
                  ListTile(
                    leading: const Icon(Icons.check_circle_outline),
                    title: const Text(
                      PersianCopy.planactAppShowCommitmentDetailsTitle,
                    ),
                    onTap: () {
                      Navigator.pop(
                        sheetContext,
                        () => _applyStatus(
                          commitment,
                          CommitmentStatus.completed,
                        ),
                      );
                    },
                  ),
                if (commitment.status == CommitmentStatus.active)
                  ListTile(
                    leading: const Icon(Icons.pause_circle_outline),
                    title: const Text(
                      PersianCopy.planactAppShowCommitmentDetailsTitle2,
                    ),
                    onTap: () {
                      Navigator.pop(
                        sheetContext,
                        () => _applyStatus(commitment, CommitmentStatus.paused),
                      );
                    },
                  ),
                if (commitment.status == CommitmentStatus.paused)
                  ListTile(
                    leading: const Icon(Icons.play_circle_outline),
                    title: const Text(
                      PersianCopy.planactAppShowCommitmentDetailsTitle3,
                    ),
                    onTap: () {
                      Navigator.pop(
                        sheetContext,
                        () => _applyStatus(commitment, CommitmentStatus.active),
                      );
                    },
                  ),
                if (commitment.status == CommitmentStatus.active ||
                    commitment.status == CommitmentStatus.paused)
                  ListTile(
                    leading: const Icon(Icons.cancel_outlined),
                    title: const Text(
                      PersianCopy.planactAppShowCommitmentDetailsTitle4,
                    ),
                    onTap: () {
                      Navigator.pop(
                        sheetContext,
                        () => _applyStatus(
                          commitment,
                          CommitmentStatus.cancelled,
                        ),
                      );
                    },
                  ),
                if (commitment.status != CommitmentStatus.archived)
                  ListTile(
                    leading: const Icon(Icons.archive_outlined),
                    title: const Text(
                      PersianCopy.planactAppShowCommitmentDetailsTitle5,
                    ),
                    onTap: () {
                      Navigator.pop(
                        sheetContext,
                        () =>
                            _applyStatus(commitment, CommitmentStatus.archived),
                      );
                    },
                  ),
                if (commitment.status == CommitmentStatus.archived)
                  ListTile(
                    leading: const Icon(Icons.unarchive_outlined),
                    title: const Text(
                      PersianCopy.planactAppShowCommitmentDetailsTitle6,
                    ),
                    onTap: () {
                      Navigator.pop(
                        sheetContext,
                        () => _restoreCommitment(commitment),
                      );
                    },
                  ),
                if (undo != null)
                  ListTile(
                    leading: const Icon(Icons.undo),
                    title: Text(planActL10n(sheetContext).undoStatusAction),
                    onTap: () {
                      Navigator.pop(
                        sheetContext,
                        () => _undoCommitmentStatus(commitment, undo),
                      );
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text(
                    PersianCopy.planactAppShowCommitmentDetailsTitle7,
                  ),
                  onTap: () {
                    Navigator.pop(
                      sheetContext,
                      () => _openCommitmentDetails(commitment),
                    );
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted && action != null) await action();
  }

  late final ChecklistRepository _checklists =
      _repository is DriftCommitmentRepository
      ? DriftChecklistRepository(_repository.database)
      : InMemoryChecklistRepository(_repository);

  Future<void> _applyStatus(
    Commitment commitment,
    CommitmentStatus status,
  ) async {
    try {
      final id = commitment.id;
      switch (status) {
        case CommitmentStatus.active:
          if (commitment.status == CommitmentStatus.archived) {
            await RestoreCommitment(_repository)(id);
          } else {
            await ResumeCommitment(_repository)(id);
          }
        case CommitmentStatus.paused:
          await PauseCommitment(_repository)(id);
        case CommitmentStatus.completed:
          await CompleteCommitment(_repository)(id);
        case CommitmentStatus.cancelled:
          await CancelCommitment(_repository)(id);
        case CommitmentStatus.archived:
          await ArchiveCommitment(_repository)(id);
      }
    } catch (_) {
      if (mounted) {
        showRecordedActionFeedback(context, planActL10n(context).undoConflict);
      }
      return;
    }
    UndoToken? token;
    final lifecycle = _repository;
    if (lifecycle is CommitmentLifecycleRepository) {
      token = await (lifecycle as CommitmentLifecycleRepository).statusUndo(
        commitment.id,
      );
    }
    final pending = await _reconcileStatusReminders();
    try {
      await _refresh(throwOnFailure: true);
    } catch (_) {
      if (mounted) {
        showRecordedActionFeedback(
          context,
          planActL10n(context).undoRefreshPending,
        );
      }
      return;
    }
    if (mounted) {
      showRecordedActionFeedback(
        context,
        pending
            ? planActL10n(context).planactAppBuildContent
            : planActL10n(context).undoStateSaved,
        onUndo: token == null
            ? null
            : () => _undoCommitmentStatus(commitment, token!),
      );
    }
  }

  Future<bool> _reconcileStatusReminders() async {
    try {
      await _createCommitmentPlan.reminderService?.reconcile(
        now: DateTime.now(),
      );
      return false;
    } catch (_) {
      return true;
    }
  }

  Future<void> _restoreCommitment(Commitment commitment) async {
    if (!await confirmRecordedAction(
          context,
          planActL10n(context).legacyArchiveRestoreMessage,
        ) ||
        !mounted) {
      return;
    }
    await _applyStatus(commitment, CommitmentStatus.active);
  }

  Future<void> _undoCommitmentStatus(
    Commitment commitment,
    UndoToken token,
  ) async {
    final lifecycle = _repository;
    if (lifecycle is! CommitmentLifecycleRepository) return;
    if (!await confirmRecordedAction(
          context,
          planActL10n(context).undoConfirmMessage,
        ) ||
        !mounted) {
      return;
    }
    try {
      await (lifecycle as CommitmentLifecycleRepository).undoStatus(
        commitment.id,
        token,
      );
    } catch (_) {
      if (mounted) {
        showRecordedActionFeedback(context, planActL10n(context).undoConflict);
      }
      return;
    }
    final pending = await _reconcileStatusReminders();
    try {
      await _refresh(throwOnFailure: true);
    } catch (_) {
      if (mounted) {
        showRecordedActionFeedback(
          context,
          planActL10n(context).undoRefreshPending,
        );
      }
      return;
    }
    if (mounted) {
      showRecordedActionFeedback(
        context,
        pending
            ? planActL10n(context).planactAppBuildContent
            : planActL10n(context).undoSuccess,
      );
    }
  }

  List<Commitment> _timelineItems(bool includeHistory) {
    final items =
        _commitments
            .where(
              (item) =>
                  includeHistory ||
                  (item.status != CommitmentStatus.completed &&
                      item.status != CommitmentStatus.cancelled &&
                      item.status != CommitmentStatus.archived),
            )
            .toList()
          ..sort((a, b) {
            final first = _firstScheduledDate(a);
            final second = _firstScheduledDate(b);
            if (first == null) {
              return second == null ? a.title.compareTo(b.title) : 1;
            }
            if (second == null) {
              return -1;
            }
            return first.compareTo(second);
          });
    return items;
  }

  Future<void> _showTimeline({bool includeHistory = false}) async {
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AnimationStyle(
        duration: PlanActMotion.duration(context),
        reverseDuration: PlanActMotion.duration(context, PlanActMotion.short),
      ),
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      enableDrag: false,
      builder: (context) => ValueListenableBuilder<int>(
        valueListenable: _commitmentViewsRevision,
        builder: (context, revision, _) => CommitmentBrowseSheet(
          summaryReader: _relationshipSummaries,
          title: includeHistory
              ? planActL10n(context).commitmentHistoryTitle
              : planActL10n(context).planactAppShowTimelineTitle,
          items: _timelineItems(includeHistory),
          subtitle: (item) =>
              planActL10n(context).planactAppShowTimelineSubtitle2(
                _firstScheduledDate(item) == null
                    ? planActL10n(context).planactAppShowTimelineSubtitle
                    : _formatDate(_firstScheduledDate(item)!),
                _statusLabel(item.status),
              ),
          onOpen: _showCommitmentActions,
          error: _todayError,
          onRetry: _refresh,
        ),
      ),
    );
  }

  DateTime? _firstScheduledDate(Commitment commitment) {
    final dates = [...?_scheduledDates[commitment.id.value]]..sort();
    return dates.firstOrNull;
  }

  Future<void> _openReports() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => ReportsPage(
        reader: _repository is DriftCommitmentRepository
            ? DriftReportsReader(_repository.database)
            : RepositoryReportsReader(
                commitments: _repository,
                plans: _planRepository,
                finance: _financeRepository,
                expectations: _expectationRepository,
                tags: _tagRepository,
              ),
        onOpenCommitment: _openCommitmentDetails,
        onOpenTransaction: _openRelationship,
      ),
    ),
  );

  PersistedOccurrenceActionExecutor _occurrenceExecutor() =>
      PersistedOccurrenceActionExecutor(
        plans: _planRepository,
        actuals: _repository is DriftCommitmentRepository
            ? DriftActualRepository(_repository.database)
            : null,
        reminders: _createCommitmentPlan.reminderService,
        replacements: _repository is DriftCommitmentRepository
            ? DriftReplacementRepository(_repository.database)
            : null,
        policyRepository: _repository is DriftCommitmentRepository
            ? DriftSessionPolicyRepository(_repository.database)
            : null,
      );

  Future<void> _showOccurrenceAction(
    Occurrence occurrence, {
    Commitment? commitment,
  }) async {
    var resolvedCommitment = commitment;
    if (resolvedCommitment == null) {
      for (final entry in _calendarOccurrences.entries) {
        if (entry.value.any((item) => item.id == occurrence.id)) {
          resolvedCommitment = _commitments
              .where((item) => item.id.value == entry.key)
              .firstOrNull;
          break;
        }
      }
    }
    if (!mounted) return;
    Future<void> Function()? managementAction;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    PlanActSpacing.md,
                    PlanActSpacing.sm,
                    PlanActSpacing.md,
                    0,
                  ),
                  child: Text(
                    planActL10n(
                      sheetContext,
                    ).attentionEngineAttentionActionDetermineOccurrenceStatus,
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    PlanActSpacing.sm,
                    PlanActSpacing.md,
                    PlanActSpacing.sm,
                    0,
                  ),
                  child: OccurrenceActionRow(
                    occurrence: occurrence,
                    executor: _occurrenceExecutor(),
                    onChanged: () async {
                      await _refresh(throwOnFailure: true);
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                    },
                  ),
                ),
                if (resolvedCommitment != null) ...[
                  const Divider(),
                  ListTile(
                    key: const ValueKey('occurrence-manage-commitment'),
                    leading: const Icon(Icons.manage_search),
                    title: const Text(
                      PersianCopy.planactAppShowCommitmentDetailsTitle7,
                    ),
                    subtitle: Text(resolvedCommitment.title),
                    onTap: () {
                      managementAction = () =>
                          _openCommitmentDetails(resolvedCommitment!);
                      Navigator.pop(sheetContext);
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    if (managementAction != null) await managementAction!();
  }

  CommitmentDetailsPage _detailsPage(Commitment commitment) =>
      CommitmentDetailsPage(
        commitment: commitment,
        repository: _repository,
        tagRepository: _tagRepository,
        planRepository: _planRepository,
        expectationRepository: _expectationRepository,
        occurrenceExecutor: _occurrenceExecutor(),
        onSaved: _tagsChanged,
        checklistRepository: _checklists,
        relationshipReader: _financialRelationships,
        onOpenTransaction: _openRelatedTransaction,
      );

  Future<void> _showTodayOccurrenceAction(TodayActionItem item) async {
    final source = item.sourceReference;
    final commitment = item.commitment;
    if (source == null || commitment == null) return;
    for (final occurrences in _calendarOccurrences.values) {
      for (final occurrence in occurrences) {
        if (occurrence.id.value == source) {
          await _showOccurrenceAction(occurrence, commitment: commitment);
          return;
        }
      }
    }
  }

  Future<void> _openSearch() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SearchPage(
          summaryReader: _relationshipSummaries,
          reader: _repository is DriftCommitmentRepository
              ? DriftSearchReader(_repository.database)
              : RepositorySearchReader(
                  commitments: _repository,
                  finance: _financeRepository,
                  notes: _noteRepository,
                  tags: _tagRepository,
                ),
          onOpenCommitment: _showCommitmentActions,
          onOpenNote: _showNote,
          onOpenFinancial: _openSearchFinancial,
          refreshListenable: _commitmentViewsRevision,
        ),
      ),
    );
    if (!mounted) return;
    await _refresh();
    await _financePageKey.currentState?.refreshData();
  }

  Future<void> _openCommitmentDetails(Commitment commitment) async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => _detailsPage(commitment)));
    if (mounted) await _refresh();
  }

  Future<void> _openSearchFinancial(SearchTarget target) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => FinancePage(
            summaryReader: _relationshipSummaries,
            repository: _financeRepository,
            expectationRepository: _expectationRepository,
            tagRepository: _tagRepository,
            onTagsChanged: _tagsChanged,
            onDataChanged: _refresh,
            onDetermineRelationship: _openRelationship,
            onOpenRelatedCommitments: _openRelatedCommitments,
            focusedRecordId: target.id,
            focusedKind: target is AccountSearchTarget
                ? FinanceRecordKind.account
                : FinanceRecordKind.entry,
          ),
        ),
      );

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    final date = JalaliDate.fromDateTime(local);
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return PersianCopy.planactAppFormatDateMessage(
      (PersianDateFormatter.date(date)).toString(),
      (PersianNumbers.format(date.year)).toString(),
      (PersianNumbers.format(time)).toString(),
    );
  }

  Future<void> _archiveCommitment(Commitment commitment) async {
    if (commitment.status == CommitmentStatus.archived) return;
    await _applyStatus(commitment, CommitmentStatus.archived);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _smsSync?.removeListener(_smsSyncChanged);
    _calendarVisibility.removeListener(_calendarVisibilityChanged);
    _calendarVisibility.dispose();
    _smsNotificationPlatform.listenForTaps(null);
    widget.appLockController?.removeListener(_notificationLockChanged);
    _smsSync?.dispose();
    _pageController.dispose();
    _commitmentViewsRevision.dispose();
    super.dispose();
  }

  SettingsPage _buildSettingsPage() => SettingsPage(
    smsNotifications: _smsNotifications,
    calendarVisibility: _calendarVisibility,
    holidayPackages: widget.holidayPackages,
    onHolidaysChanged: () => setState(() {}),
    enableReminders: _repository is DriftCommitmentRepository
        ? _enableReminders
        : null,
    backupActions: widget.backupActions,
    backupMessage: widget.backupMessage,
    settings: widget.settings,
    showTransactionCorrectionHistory: widget.showTransactionCorrectionHistory,
    showArchivedAccounts: widget.showArchivedAccounts,
    onShowTransactionCorrectionHistoryChanged:
        widget.onShowTransactionCorrectionHistoryChanged,
    onShowArchivedAccountsChanged: widget.onShowArchivedAccountsChanged,
    themeMode: widget.themeMode,
    background: widget.background,
    onBackgroundChanged: widget.onBackgroundChanged,
    appLockEnabled: widget.appLockEnabled,
    appLockController: widget.appLockController,
    onAppLockChanged: widget.onAppLockChanged,
    onThemeModeChanged: widget.onThemeModeChanged,
    onManageTags: () => showTagManager(
      context,
      repository: _tagRepository,
      onChanged: _tagsChanged,
    ),
    onAbout: _openAbout,
  );

  Future<void> _openAccounts() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FinancePage(
          summaryReader: _relationshipSummaries,
          repository: _financeRepository,
          expectationRepository: _expectationRepository,
          tagRepository: _tagRepository,
          onTagsChanged: _tagsChanged,
          onDataChanged: _refresh,
          onDetermineRelationship: _openRelationship,
          onOpenRelatedCommitments: _openRelatedCommitments,
          showTransactionCorrectionHistory:
              widget.showTransactionCorrectionHistory,
          showArchivedAccounts: widget.showArchivedAccounts,
          manageAccounts: true,
        ),
      ),
    );
    if (mounted) await _refresh();
  }

  Future<void> _openAbout() => Navigator.of(context)
      .push<void>(MaterialPageRoute<void>(builder: (_) => const AboutPage()));

  Future<void> _openHelp() => Navigator.of(context)
      .push<void>(MaterialPageRoute<void>(builder: (_) => const HelpFaqPage()));

  Future<void> _openSettings() => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(planActL10n(context).planactAppBuildTitle6)),
        body: _buildSettingsPage(),
      ),
    ),
  );

  Future<void> _openNavigationDrawer() {
    final l10n = planActL10n(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final duration = PlanActMotion.duration(context);
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: l10n.navigationMore,
      barrierColor: Colors.black54,
      transitionDuration: duration,
      pageBuilder: (dialogContext, animation, secondaryAnimation) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: _buildNavigationDrawer(
          dialogContext,
          onAddCommitment: _showCapture,
          onTimeline: _showTimeline,
          onHistory: () => _showTimeline(includeHistory: true),
          onFinance: _goToFinance,
          onAccounts: _openAccounts,
          onReports: _openReports,
          onInbox: _openInbox,
          onHelp: _openHelp,
          onSettings: _openSettings,
          onAbout: _openAbout,
        ),
      ),
      transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
        final begin = isRtl ? const Offset(1, 0) : const Offset(-1, 0);
        final curved = CurvedAnimation(
          parent: animation,
          curve: PlanActMotion.curve,
          reverseCurve: PlanActMotion.curve,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: begin,
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      TodayPage(
        summaryReader: _relationshipSummaries,
        bottomContentPadding: _quickAddScrollClearance,
        onOpenRelationshipQueue:
            _reconciliation.repository is RelationshipReviewRepository
            ? _openRelationshipQueue
            : null,
        commitments: _commitments,
        scheduledDates: _scheduledDates,
        dashboard: _todayDashboard,
        actionCenter: _todayActionCenter,
        error: _todayError,
        smsSyncError: _smsSync?.error,
        onRetry: _refreshWithSms,
        onRefresh: _refreshWithSms,
        onAdd: _showCapture,
        onCommitmentTap: _showCommitmentActions,
        onEditCommitment: _openCommitmentDetails,
        onOccurrenceTap: _showTodayOccurrenceAction,
        onCommitmentArchive: _archiveCommitment,
        checklistRepository: _checklists,
        checklists: _checklistSnapshots,
        onChecklistChanged: _toggleChecklistItem,
        onChecklistUpdated: _refresh,
        onOpenInbox: _openInbox,
        onReview: (item) {
          if (item.attentionAction == AttentionAction.classifyTransaction &&
              item.sourceReference != null) {
            _openRelationship(StableId.parse(item.sourceReference!));
            return;
          }
          if (item.type != TodayActionItemType.financialReview) {
            _openInbox();
            return;
          }
          setState(() => _selectedIndex = 2);
          _pageController.animateToPage(
            2,
            duration: PlanActMotion.duration(context),
            curve: PlanActMotion.curve,
          );
        },
      ),
      CalendarPage(
        progressReader: _planRepository is DriftCommitmentPlanRepository
            ? _planRepository
            : null,
        summaryReader: _relationshipSummaries,
        visibility: _calendarVisibility.value,
        visibilityReady: _calendarVisibility.ready,
        visibilityLoadFailed: _calendarVisibility.loadFailed,
        onRetryVisibility: _calendarVisibility.load,
        transactionLoader: _repository is DriftCommitmentRepository
            ? (start, end) =>
                  DriftCalendarTransactionReader(_repository.database)
                      .loadRange(start, end, _calendarVisibility.value)
            : null,
        onTransactionTap: (item) async {
          await Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => FinancePage(
                summaryReader: _relationshipSummaries,
                repository: _financeRepository,
                expectationRepository: _expectationRepository,
                tagRepository: _tagRepository,
                onTagsChanged: _tagsChanged,
                onDataChanged: _refresh,
                onDetermineRelationship: _openRelationship,
                onOpenRelatedCommitments: _openRelatedCommitments,
                focusedRecordId: item.entry.id.value,
                focusedKind: FinanceRecordKind.entry,
              ),
            ),
          );
          if (mounted) await _refresh();
        },
        bottomContentPadding: _quickAddScrollClearance,
        noteLoader: _noteRepository.loadRange,
        notesRevision: _notesRevision,
        onNoteTap: _showNote,
        holidayProvider:
            widget.holidayPackages?.provider ?? const IranianHolidayProvider(),
        commitments: _commitments,
        occurrences: _calendarOccurrences,
        plannedLoader: _planRepository is PlannedOccurrencesRepository
            ? (start, end) => (_planRepository as PlannedOccurrencesRepository)
                  .loadPlannedRange(
                    start,
                    end,
                    LocalDate.fromDateTime(DateTime.now()),
                  )
            : null,
        weekLoader: _planRepository is DriftCommitmentPlanRepository
            ? _planRepository.loadWeek
            : null,
        monthLoader: _planRepository is DriftCommitmentPlanRepository
            ? _planRepository.loadMonth
            : null,
        reminderRules: _calendarReminderRules,
        checklistRepository: _checklists,
        onChecklistUpdated: _refresh,
        scheduledDates: _scheduledDates,
        onCommitmentTap: _showCommitmentActions,
        onOccurrenceTap: _showOccurrenceAction,
        onAdd: _showCapture,
      ),
      FinancePage(
        summaryReader: _relationshipSummaries,
        key: _financePageKey,
        bottomContentPadding: _quickAddScrollClearance,
        embedded: true,
        repository: _financeRepository,
        showTransactionCorrectionHistory:
            widget.showTransactionCorrectionHistory,
        showArchivedAccounts: widget.showArchivedAccounts,
        onDetermineRelationship: _openRelationship,
        onOpenRelatedCommitments: _openRelatedCommitments,
        tagRepository: _tagRepository,
        onTagsChanged: _tagsChanged,
        onDataChanged: _refresh,
        expectationRepository: _expectationRepository,
      ),
      _MorePage(
        bottomContentPadding: _quickAddScrollClearance,
        onInbox: _openInbox,
        onReports: _openReports,
        holidayPackages: widget.holidayPackages,
        onHolidaysChanged: () => setState(() {}),
        backupActions: widget.backupActions,
        backupMessage: widget.backupMessage,
        settingsBuilder: (_) => _buildSettingsPage(),
      ),
    ];
    final titles = [
      planActL10n(context).commonToday,
      planActL10n(context).navigationCalendar,
      planActL10n(context).planactAppTitlesMessage,
      planActL10n(context).navigationMore,
    ];
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const ValueKey('shell-menu'),
          tooltip: planActL10n(context).planactAppBuildTooltip,
          onPressed: _openNavigationDrawer,
          icon: const Icon(Icons.menu),
        ),
        title: AnimatedSwitcher(
          duration: PlanActMotion.duration(context, PlanActMotion.short),
          switchInCurve: PlanActMotion.curve,
          switchOutCurve: PlanActMotion.curve,
          child: Text(titles[_selectedIndex], key: ValueKey(_selectedIndex)),
        ),
        actions: [
          IconButton(
            key: const ValueKey('shell-search'),
            tooltip: planActL10n(context).searchTitle,
            onPressed: _openSearch,
            icon: const Icon(Icons.search),
          ),
        ],
      ),
      body: SafeArea(
        child: PageView(
          controller: _pageController,
          onPageChanged: (index) {
            setState(() => _selectedIndex = index);
            if (index == 0) _refresh();
          },
          children: pages
              .map(
                (page) => Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: PlanActSpacing.contentWidth,
                    ),
                    child: page,
                  ),
                ),
              )
              .toList(),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: QuickAddFab(
        size: _quickAddSize,
        tooltip: planActL10n(context).commonQuickAdd,
        onPressed: _showQuickAdd,
      ),
      bottomNavigationBar: _buildBottomNavigationBar(context),
    );
  }

  Widget _buildBottomNavigationBar(BuildContext context) {
    final theme = Theme.of(context);
    final hasBackground = widget.background.assetPath != null;
    final surface = theme.colorScheme.surface;

    final navigation = MediaQuery(
      data: MediaQuery.of(context).copyWith(
        // The bottom bar must not inherit the status-bar inset as top spacing.
        // NavigationBar retains ownership of the bottom/side safe areas.
        padding: MediaQuery.of(context).padding.copyWith(top: 0),
        viewPadding: MediaQuery.of(context).viewPadding.copyWith(top: 0),
      ),
      child: NavigationBarTheme(
        data: NavigationBarTheme.of(context).copyWith(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          animationDuration: Duration.zero,
          onDestinationSelected: (index) {
            setState(() => _selectedIndex = index);
            final duration = PlanActMotion.duration(context);
            if (duration == Duration.zero) {
              _pageController.jumpToPage(index);
              return;
            }
            _pageController.animateToPage(
              index,
              duration: duration,
              curve: PlanActMotion.curve,
            );
          },
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today),
              label: planActL10n(context).commonToday,
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: planActL10n(context).navigationCalendar,
            ),
            NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet),
              label: planActL10n(context).navigationFinance,
            ),
            NavigationDestination(
              icon: Icon(Icons.more_horiz),
              label: planActL10n(context).navigationMore,
            ),
          ],
        ),
      ),
    );

    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: surface.withValues(alpha: hasBackground ? 0.68 : 1),
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(
              alpha: hasBackground ? 0.42 : 0.24,
            ),
          ),
        ),
      ),
      child: navigation,
    );

    return ClipRect(
      child: hasBackground
          ? BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: panel,
            )
          : panel,
    );
  }
}

Widget _buildNavigationDrawer(
  BuildContext context, {
  required VoidCallback onAddCommitment,
  required VoidCallback onTimeline,
  required VoidCallback onHistory,
  required VoidCallback onFinance,
  required VoidCallback onAccounts,
  required VoidCallback onReports,
  required VoidCallback onInbox,
  required VoidCallback onHelp,
  required VoidCallback onSettings,
  required VoidCallback onAbout,
}) => Drawer(
  child: SafeArea(
    child: ListView(
      key: const ValueKey('navigation-drawer-scroll'),
      padding: const EdgeInsets.all(PlanActSpacing.md),
      children: [
        Padding(
          padding: const EdgeInsets.all(PlanActSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                key: const ValueKey('navigation-drawer-logo-frame'),
                width: 56,
                height: 56,
                padding: const EdgeInsets.all(PlanActSpacing.xs),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: PlanActRadius.input,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Semantics(
                  label: planActL10n(context).aboutPageBuildSemanticLabel,
                  image: true,
                  child: ClipRRect(
                    borderRadius: PlanActRadius.chip,
                    child: Image.asset(
                      'assets/icons/app_icon.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: PlanActSpacing.md),
              Expanded(
                child: Text(
                  planActL10n(context).appName,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                key: const ValueKey('navigation-close'),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const SizedBox(height: PlanActSpacing.lg),
        FilledButton.icon(
          key: const ValueKey('navigation-add-commitment'),
          icon: const Icon(Icons.add_task),
          label: Text(planActL10n(context).planactAppBuildTitle),
          onPressed: () => _closeDrawerAndRun(context, onAddCommitment),
        ),
        const SizedBox(height: PlanActSpacing.lg),
        _NavigationDrawerItem(
          key: const ValueKey('navigation-timeline'),
          icon: Icons.timeline,
          label: planActL10n(context).planactAppBuildTitle2,
          onTap: () => _closeDrawerAndRun(context, onTimeline),
        ),
        _NavigationDrawerItem(
          key: const ValueKey('navigation-history'),
          icon: Icons.history,
          label: planActL10n(context).commitmentHistoryTitle,
          onTap: () => _closeDrawerAndRun(context, onHistory),
        ),
        const Divider(height: PlanActSpacing.xl),
        _NavigationDrawerItem(
          key: const ValueKey('navigation-finance'),
          icon: Icons.account_balance_wallet_outlined,
          label: planActL10n(context).navigationFinance,
          onTap: () => _closeDrawerAndRun(context, onFinance),
        ),
        _NavigationDrawerItem(
          key: const ValueKey('navigation-accounts'),
          icon: Icons.account_balance_outlined,
          label: planActL10n(context).financeAccountsTitle,
          onTap: () => _closeDrawerAndRun(context, onAccounts),
        ),
        _NavigationDrawerItem(
          key: const ValueKey('navigation-reports'),
          icon: Icons.bar_chart_outlined,
          label: planActL10n(context).planactAppBuildTitle3,
          onTap: () => _closeDrawerAndRun(context, onReports),
        ),
        _NavigationDrawerItem(
          key: const ValueKey('navigation-inbox'),
          icon: Icons.inbox_outlined,
          label: planActL10n(context).planactAppOpenInboxTitle,
          onTap: () => _closeDrawerAndRun(context, onInbox),
        ),
        const Divider(height: PlanActSpacing.xl),
        _NavigationDrawerItem(
          key: const ValueKey('navigation-help'),
          icon: Icons.help_outline,
          label: planActL10n(context).helpFaqPageTitle,
          onTap: () => _closeDrawerAndRun(context, onHelp),
        ),
        _NavigationDrawerItem(
          key: const ValueKey('navigation-settings'),
          icon: Icons.settings_outlined,
          label: planActL10n(context).planactAppBuildTitle6,
          onTap: () => _closeDrawerAndRun(context, onSettings),
        ),
        _NavigationDrawerItem(
          key: const ValueKey('navigation-about'),
          icon: Icons.info_outline,
          label: planActL10n(context).settingsAboutApp,
          onTap: () => _closeDrawerAndRun(context, onAbout),
        ),
        const Divider(height: PlanActSpacing.xl),
        const Padding(
          padding: EdgeInsets.all(PlanActSpacing.lg),
          child: AppVersionInfo(),
        ),
      ],
    ),
  ),
);

class _NavigationDrawerItem extends StatelessWidget {
  const _NavigationDrawerItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: Theme.of(context).colorScheme.onSurfaceVariant),
    title: Text(label),
    minTileHeight: PlanActSpacing.touchTarget,
    onTap: onTap,
  );
}

void _closeDrawerAndRun(BuildContext context, VoidCallback action) {
  Navigator.of(context).pop();
  action();
}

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

class _MorePage extends StatelessWidget {
  const _MorePage({
    required this.onInbox,
    required this.onReports,
    required this.settingsBuilder,
    this.holidayPackages,
    this.onHolidaysChanged,
    this.backupActions,
    this.backupMessage,
    this.bottomContentPadding = 0,
  });

  final VoidCallback onInbox;
  final VoidCallback onReports;
  final WidgetBuilder settingsBuilder;
  final HolidayPackageService? holidayPackages;
  final VoidCallback? onHolidaysChanged;
  final BackupActions? backupActions;
  final String? backupMessage;
  final double bottomContentPadding;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(
      PlanActSpacing.lg,
      PlanActSpacing.lg,
      PlanActSpacing.lg,
      PlanActSpacing.lg + bottomContentPadding,
    ),
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: PlanActSpacing.md),
        child: Card(
          child: ListTile(
            leading: const Icon(Icons.analytics_outlined),
            title: Text(planActL10n(context).planactAppBuildTitle3),
            subtitle: Text(planActL10n(context).planactAppBuildSubtitle2),
            trailing: const Icon(Icons.chevron_left),
            onTap: onReports,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: PlanActSpacing.md),
        child: Card(
          child: ListTile(
            leading: const Icon(Icons.inbox_outlined),
            title: Text(planActL10n(context).planactAppOpenInboxTitle),
            subtitle: Text(planActL10n(context).planactAppBuildSubtitle3),
            trailing: const Icon(Icons.chevron_left),
            onTap: onInbox,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: PlanActSpacing.md),
        child: Card(
          child: ListTile(
            leading: const Icon(Icons.help_outline),
            title: Text(planActL10n(context).helpFaqPageTitle),
            subtitle: Text(planActL10n(context).helpFaqPageSubtitle),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HelpFaqPage()),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: PlanActSpacing.md),
        child: Card(
          child: ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: Text(planActL10n(context).planactAppBuildTitle6),
            subtitle: Text(planActL10n(context).planactAppBuildSubtitle4),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(
                    title: Text(planActL10n(context).planactAppBuildTitle6),
                  ),
                  body: settingsBuilder(context),
                ),
              ),
            ),
          ),
        ),
      ),
      if (holidayPackages != null)
        Padding(
          padding: const EdgeInsets.only(bottom: PlanActSpacing.md),
          child: HolidayPackageSettingsCard(
            service: holidayPackages!,
            onInstalled: onHolidaysChanged ?? () {},
          ),
        ),
      if (backupActions != null)
        BackupSettingsCard(actions: backupActions!, message: backupMessage),
    ],
  );
}
