import 'package:planact/core/presentation/planact_state_message.dart';
import 'package:planact/features/inbox/application/sms_detection_notifications.dart';
import 'package:planact/features/inbox/presentation/sms_notification_settings.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/calendar/presentation/calendar_visibility_controller.dart';
import 'package:planact/features/settings/presentation/calendar_visibility_settings.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/features/reminders/domain/morning_reminder.dart';
import 'package:planact/features/calendar/application/holiday_package_service.dart';
import 'package:flutter/material.dart';
import 'package:planact/features/cloud_backup/application/foreground_cloud_backup.dart';
import 'package:planact/features/cloud_backup/presentation/cloud_backup_page.dart';
import 'package:planact/features/settings/presentation/money_unit_settings_card.dart';
import 'package:planact/features/reminders/presentation/reminder_permissions_card.dart';
import 'package:planact/features/backup/application/backup_actions.dart';
import 'package:planact/app/app_lock.dart';
import 'package:planact/app/app_settings.dart';
import 'package:planact/features/settings/presentation/app_lock_settings_card.dart';
import 'package:planact/features/settings/presentation/background_settings_card.dart';
import 'package:planact/features/settings/presentation/background_settings_page.dart';
import 'package:planact/features/settings/presentation/theme_preset_page.dart';
import 'package:planact/features/settings/presentation/theme_preset_settings.dart';
import 'package:planact/features/seasonal_launcher/presentation/seasonal_icons_controller.dart';
import 'package:planact/features/seasonal_launcher/presentation/seasonal_icons_settings.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.holidayPackages,
    this.onHolidaysChanged,
    this.settings,
    this.calendarVisibility,
    this.backupActions,
    this.cloudBackup,
    this.cloudBackupUnavailable = false,
    this.backupMessage,
    required this.themeMode,
    required this.onThemeModeChanged,
    this.showTransactionCorrectionHistory = false,
    this.onShowTransactionCorrectionHistoryChanged,
    this.showArchivedAccounts = false,
    this.onShowArchivedAccountsChanged,
    this.background = AppBackground.none,
    this.onBackgroundChanged,
    this.appLockEnabled = false,
    this.appLockController,
    this.onAppLockChanged,
    this.onAbout,
    this.onManageTags,
    this.enableReminders,
    this.smsNotifications,
    this.seasonalIcons,
  });
  final HolidayPackageService? holidayPackages;
  final VoidCallback? onHolidaysChanged;
  final AppSettings? settings;
  final CalendarVisibilityController? calendarVisibility;
  final BackupActions? backupActions;
  final ForegroundCloudBackup? cloudBackup;
  final bool cloudBackupUnavailable;
  final String? backupMessage;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final bool showTransactionCorrectionHistory;
  final Future<void> Function(bool enabled)?
  onShowTransactionCorrectionHistoryChanged;
  final bool showArchivedAccounts;
  final Future<void> Function(bool enabled)? onShowArchivedAccountsChanged;
  final AppBackground background;
  final Future<void> Function(AppBackground background)? onBackgroundChanged;
  final bool appLockEnabled;
  final AppLockController? appLockController;
  final Future<void> Function(bool enabled)? onAppLockChanged;
  final VoidCallback? onAbout;
  final VoidCallback? onManageTags;
  final Future<bool> Function()? enableReminders;
  final SmsDetectionNotifications? smsNotifications;
  final SeasonalIconsController? seasonalIcons;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late ThemeMode _themeMode = widget.themeMode;
  late bool _showArchivedAccounts = widget.showArchivedAccounts;
  late bool _showCorrectionHistory = widget.showTransactionCorrectionHistory;
  bool _savingCorrectionHistory = false;
  bool _correctionHistorySaveFailed = false;
  bool _savingAccounts = false;
  bool _accountsSaveFailed = false;
  bool _morningReminderEnabled = false;
  MorningReminderWindow _morningReminderWindow =
      MorningReminderWindow.defaultWindow;
  bool _morningReminderLoaded = false;
  bool _savingMorningReminder = false;
  bool _morningReminderSaveFailed = false;

  @override
  void initState() {
    super.initState();
    _loadMorningReminderSettings();
  }

  Future<void> _loadMorningReminderSettings() async {
    final settings = widget.settings;
    if (settings == null) {
      if (mounted) setState(() => _morningReminderLoaded = true);
      return;
    }
    try {
      final enabled = await settings.readMorningReminderEnabled();
      final window = await settings.readMorningReminderWindow();
      if (!mounted) return;
      setState(() {
        _morningReminderEnabled = enabled;
        _morningReminderWindow = window;
        _morningReminderLoaded = true;
        _morningReminderSaveFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _morningReminderLoaded = true);
    }
  }

  Future<void> _setMorningReminderEnabled(bool enabled) async {
    final settings = widget.settings;
    if (settings == null || _savingMorningReminder) return;
    setState(() {
      _savingMorningReminder = true;
      _morningReminderSaveFailed = false;
    });
    try {
      await settings.writeMorningReminderEnabled(enabled);
      if (mounted) setState(() => _morningReminderEnabled = enabled);
    } catch (_) {
      if (mounted) setState(() => _morningReminderSaveFailed = true);
    } finally {
      if (mounted) setState(() => _savingMorningReminder = false);
    }
  }

  Future<void> _selectMorningTime({required bool start}) async {
    final currentMinutes = start
        ? _morningReminderWindow.startMinutes
        : _morningReminderWindow.endMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: currentMinutes ~/ 60,
        minute: currentMinutes % 60,
      ),
      helpText: start
          ? planActL10n(context).settingsMorningReminderStart
          : planActL10n(context).settingsMorningReminderEnd,
    );
    if (picked == null || widget.settings == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    final nextStart = start ? minutes : _morningReminderWindow.startMinutes;
    final nextEnd = start
        ? _morningReminderWindow.endMinutes
        : minutes == 0
        ? 1440
        : minutes;
    if (nextStart >= nextEnd) return;
    final next = MorningReminderWindow(
      startMinutes: nextStart,
      endMinutes: nextEnd,
    );
    setState(() {
      _savingMorningReminder = true;
      _morningReminderSaveFailed = false;
    });
    try {
      await widget.settings!.writeMorningReminderWindow(next);
      if (mounted) setState(() => _morningReminderWindow = next);
    } catch (_) {
      if (mounted) setState(() => _morningReminderSaveFailed = true);
    } finally {
      if (mounted) setState(() => _savingMorningReminder = false);
    }
  }

  String _formatMorningTime(int minutes) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

  Future<void> _changeCorrectionHistory(bool enabled) async {
    if (_savingCorrectionHistory) return;
    setState(() {
      _savingCorrectionHistory = true;
      _correctionHistorySaveFailed = false;
    });
    try {
      await widget.onShowTransactionCorrectionHistoryChanged!(enabled);
      if (mounted) setState(() => _showCorrectionHistory = enabled);
    } catch (_) {
      if (mounted) setState(() => _correctionHistorySaveFailed = true);
    } finally {
      if (mounted) setState(() => _savingCorrectionHistory = false);
    }
  }

  Future<void> _changeArchivedAccounts(bool enabled) async {
    if (_savingAccounts) return;
    setState(() {
      _savingAccounts = true;
      _accountsSaveFailed = false;
    });
    try {
      await widget.onShowArchivedAccountsChanged!(enabled);
      if (mounted) setState(() => _showArchivedAccounts = enabled);
    } catch (_) {
      if (mounted) setState(() => _accountsSaveFailed = true);
    } finally {
      if (mounted) setState(() => _savingAccounts = false);
    }
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.themeMode != widget.themeMode) _themeMode = widget.themeMode;
    if (oldWidget.showTransactionCorrectionHistory !=
        widget.showTransactionCorrectionHistory) {
      _showCorrectionHistory = widget.showTransactionCorrectionHistory;
    }
    if (oldWidget.showArchivedAccounts != widget.showArchivedAccounts) {
      _showArchivedAccounts = widget.showArchivedAccounts;
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(PlanActSpacing.page),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MoneyUnitSettingsCard(),
        if (widget.cloudBackup != null) ...[
          const SizedBox(height: PlanActSpacing.lg),
          Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_download_outlined),
              title: Text(planActL10n(context).cloudForegroundOpen),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CloudBackupPage(runtime: widget.cloudBackup!),
                ),
              ),
            ),
          ),
        ],
        if (widget.cloudBackupUnavailable)
          PlanActStateMessage(
            message: planActL10n(context).cloudForegroundNotReady,
            isError: true,
          ),
        if (widget.smsNotifications != null) ...[
          const SizedBox(height: PlanActSpacing.lg),
          SmsNotificationSettings(notifications: widget.smsNotifications!),
        ],
        const SizedBox(height: PlanActSpacing.lg),
        if (widget.calendarVisibility != null) ...[
          CalendarVisibilitySettings(controller: widget.calendarVisibility!),
          const SizedBox(height: PlanActSpacing.lg),
        ],
        Text(
          planActL10n(context).commonGeneral,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: PlanActSpacing.md),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.brightness_6_outlined),
                title: Text(planActL10n(context).settingsAppearance),
                subtitle: Text(
                  planActL10n(context).settingsAppearanceDescription,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(PlanActSpacing.lg),
                child: SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text(planActL10n(context).settingsThemeSystem),
                      icon: Icon(Icons.settings_brightness_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text(planActL10n(context).settingsThemeLight),
                      icon: Icon(Icons.light_mode_outlined),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text(planActL10n(context).settingsThemeDark),
                      icon: Icon(Icons.dark_mode_outlined),
                    ),
                  ],
                  selected: {_themeMode},
                  onSelectionChanged: (selection) => _change(selection.first),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                key: const ValueKey('theme-preset-navigation'),
                leading: const Icon(Icons.palette_outlined),
                title: Text(planActL10n(context).settingsPaletteTitle),
                subtitle: Text(themePresetLabel(context)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ThemePresetPage(),
                  ),
                ),
              ),
              if (widget.onBackgroundChanged != null) ...[
                const Divider(height: 1),
                ListTile(
                  key: const ValueKey('background-navigation'),
                  leading: const Icon(Icons.wallpaper_outlined),
                  title: Text(planActL10n(context).settingsBackground),
                  subtitle: Text(backgroundLabel(context, widget.background)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BackgroundSettingsPage(
                        value: widget.background,
                        onChanged: (background) async {
                          await widget.onBackgroundChanged!(background);
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (widget.seasonalIcons case final controller?
            when controller.supported) ...[
          const SizedBox(height: PlanActSpacing.lg),
          SeasonalIconsSettings(controller: controller),
        ],
        if (widget.onManageTags != null) ...[
          const SizedBox(height: PlanActSpacing.lg),
          Card(
            child: ListTile(
              leading: const Icon(Icons.label_outline),
              title: Text(planActL10n(context).tagControlsContentChildren),
              trailing: const Icon(Icons.chevron_right),
              onTap: widget.onManageTags,
            ),
          ),
        ],
        if (widget.onShowTransactionCorrectionHistoryChanged != null) ...[
          const SizedBox(height: PlanActSpacing.lg),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.history),
              title: Text(planActL10n(context).financeShowCorrectionHistory),
              subtitle: Text(
                planActL10n(context).financeShowCorrectionHistoryDescription,
              ),
              value: _showCorrectionHistory,
              onChanged: _savingCorrectionHistory
                  ? null
                  : _changeCorrectionHistory,
            ),
          ),
          if (_savingCorrectionHistory) const LinearProgressIndicator(),
          if (_correctionHistorySaveFailed)
            Semantics(
              liveRegion: true,
              child: PlanActStateMessage(
                message: planActL10n(context).financeCorrectionHistorySaveError,
                kind: PlanActMessageKind.error,
              ),
            ),
        ],
        if (widget.onShowArchivedAccountsChanged != null) ...[
          const SizedBox(height: PlanActSpacing.lg),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.inventory_2_outlined),
              title: Text(planActL10n(context).financeShowArchivedAccounts),
              subtitle: Text(
                planActL10n(context).financeShowArchivedAccountsDescription,
              ),
              value: _showArchivedAccounts,
              onChanged: _savingAccounts ? null : _changeArchivedAccounts,
            ),
          ),
          if (_savingAccounts) const LinearProgressIndicator(),
          if (_accountsSaveFailed)
            PlanActStateMessage(
              message: planActL10n(context).financeArchivedAccountsSaveError,
              kind: PlanActMessageKind.error,
            ),
        ],
        if (widget.settings != null) ...[
          const SizedBox(height: 20),
          Text(
            planActL10n(context).settingsMorningReminderTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: PlanActSpacing.md),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.wb_sunny_outlined),
                  title: Text(
                    planActL10n(context).settingsMorningReminderTitle,
                  ),
                  subtitle: Text(
                    _morningReminderEnabled
                        ? planActL10n(context)
                              .settingsMorningReminderDescription
                        : planActL10n(context).settingsMorningReminderDisabled,
                  ),
                  value: _morningReminderEnabled,
                  onChanged: !_morningReminderLoaded || _savingMorningReminder
                      ? null
                      : _setMorningReminderEnabled,
                ),
                if (!_morningReminderLoaded) const LinearProgressIndicator(),
                if (_morningReminderLoaded) ...[
                  const Divider(height: 1),
                  ListTile(
                    title: Text(
                      planActL10n(context).settingsMorningReminderStart,
                    ),
                    trailing: Text(
                      _formatMorningTime(_morningReminderWindow.startMinutes),
                    ),
                    onTap: _savingMorningReminder
                        ? null
                        : () => _selectMorningTime(start: true),
                  ),
                  ListTile(
                    title: Text(
                      planActL10n(context).settingsMorningReminderEnd,
                    ),
                    trailing: Text(
                      _formatMorningTime(
                        _morningReminderWindow.endMinutes == 1440
                            ? 0
                            : _morningReminderWindow.endMinutes,
                      ),
                    ),
                    onTap: _savingMorningReminder
                        ? null
                        : () => _selectMorningTime(start: false),
                  ),
                ],
              ],
            ),
          ),
          if (_morningReminderSaveFailed)
            PlanActStateMessage(
              message: planActL10n(context).settingsMorningReminderSaveError,
              kind: PlanActMessageKind.error,
            ),
        ],
        const SizedBox(height: 20),
        Text(
          planActL10n(context).settingsSecurity,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: PlanActSpacing.md),
        AppLockSettingsCard(
          enabled: widget.appLockEnabled,
          change: widget.onAppLockChanged,
        ),
        const SizedBox(height: PlanActSpacing.lg),
        if (widget.enableReminders != null) ...[
          ReminderPermissionsCard(enable: widget.enableReminders!),
          const SizedBox(height: PlanActSpacing.lg),
        ],
        Text(
          planActL10n(context).settingsAbout,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: PlanActSpacing.md),
        Card(
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(planActL10n(context).settingsAboutApp),
            subtitle: Text(planActL10n(context).settingsPageBuildSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: widget.onAbout,
          ),
        ),
      ],
    ),
  );

  void _change(ThemeMode? value) {
    if (value == null) return;
    setState(() => _themeMode = value);
    widget.onThemeModeChanged(value);
  }
}
