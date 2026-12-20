import 'package:planact/features/today/data/android_today_widget.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/features/calendar/application/holiday_package_service.dart';
import 'package:planact/features/calendar/domain/holiday_provider.dart';

import 'package:flutter/material.dart';
import 'package:planact/features/cloud_backup/application/foreground_cloud_backup.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:planact/core/presentation/holiday_provider_scope.dart';
import 'package:planact/features/classification/application/tag_repository.dart';
import 'package:planact/features/backup/application/backup_actions.dart';
import 'package:planact/app/app_lock.dart';
import 'package:planact/features/inbox/application/android_sms_source.dart';
import 'package:planact/app/app_settings.dart';
import 'package:planact/app/money_unit_scope.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/app/theme/theme_preset_controller.dart';
import 'package:planact/features/commitments/application/commitment_repository.dart';
import 'package:planact/features/commitments/application/commitment_plan_use_case.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';

import 'home_shell.dart';

import 'package:planact/features/seasonal_launcher/data/android_seasonal_icons.dart';
import 'package:planact/features/seasonal_launcher/presentation/seasonal_icons_controller.dart';

export 'home_shell.dart' show HomeShell;
export '../features/commitments/presentation/commitment_details_page.dart'
    show CommitmentDetailsPage;

class PlanActApp extends StatefulWidget {
  const PlanActApp({
    super.key,
    this.repository,
    this.tagRepository,
    this.planRepository,
    this.holidayPackages,
    this.backupActions,
    this.cloudBackup,
    this.cloudBackupUnavailable = false,
    this.backupMessage,
    this.smsSource,
    this.seasonalIconsAdapter = const AndroidSeasonalIcons(),
  });
  final AndroidSeasonalIcons seasonalIconsAdapter;
  final AndroidSmsSource? smsSource;
  final HolidayPackageService? holidayPackages;
  final BackupActions? backupActions;
  final ForegroundCloudBackup? cloudBackup;
  final bool cloudBackupUnavailable;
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
  SeasonalIconsController? _seasonalIcons;
  late MoneyUnitController _moneyUnits;
  String? _moneyUnitError;
  final _widgetEpoch = TodayWidgetRuntime.publisher.epoch;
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
    final settings = _settings;
    if (settings != null && widget.seasonalIconsAdapter.supported) {
      _seasonalIcons = SeasonalIconsController(
        read: settings.readSeasonalIconsEnabled,
        write: settings.writeSeasonalIconsEnabled,
        adapter: widget.seasonalIconsAdapter,
      )..start();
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
    _seasonalIcons?.dispose();
    _themePresets.dispose();
    _moneyUnits.dispose();
    super.dispose();
  }

  Future<void> _loadAppLockSetting() async {
    try {
      await TodayWidgetRuntime.publisher.setPrivate(true);
      final enabled = await _settings!.readAppLockEnabled();
      if (!mounted || _widgetEpoch != TodayWidgetRuntime.publisher.epoch) {
        return;
      }
      await TodayWidgetRuntime.publisher.setPrivate(enabled);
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
        persist: (value) async {
          if (value) await TodayWidgetRuntime.publisher.setPrivate(true);
          await settings.writeAppLockEnabled(value);
          if (mounted &&
              !value &&
              _widgetEpoch == TodayWidgetRuntime.publisher.epoch) {
            await TodayWidgetRuntime.publisher.setPrivate(false);
          }
        },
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
              cloudBackup: widget.cloudBackup,
              cloudBackupUnavailable: widget.cloudBackupUnavailable,
              backupMessage: widget.backupMessage,
              repository: widget.repository,
              tagRepository: widget.tagRepository,
              planRepository: widget.planRepository,
              settings: _settings,
              seasonalIcons: _seasonalIcons,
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
