import 'package:flutter/material.dart';
import 'package:planact/features/calendar/domain/calendar_visibility.dart';
import 'package:planact/features/seasonal_launcher/domain/seasonal_icons_preference.dart';

import 'theme/theme_preset.dart';

import 'package:planact/core/money/iranian_money_unit.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/features/reminders/domain/morning_reminder.dart';

enum AppBackground {
  none,
  botanicalPaper,
  persianWaves,
  nightWaves,
  mistyMountains,
  silkDunes,
  indigoGarden,
  quietDawn,
}

extension AppBackgroundAsset on AppBackground {
  String? get assetPath => switch (this) {
    AppBackground.none => null,
    AppBackground.botanicalPaper => 'assets/backgrounds/botanical-paper.webp',
    AppBackground.persianWaves => 'assets/backgrounds/persian-waves.webp',
    AppBackground.nightWaves => 'assets/backgrounds/night-waves.webp',
    AppBackground.mistyMountains => 'assets/backgrounds/misty-mountains.webp',
    AppBackground.silkDunes => 'assets/backgrounds/silk-dunes.webp',
    AppBackground.indigoGarden => 'assets/backgrounds/indigo-garden.webp',
    AppBackground.quietDawn => 'assets/backgrounds/quiet-dawn.webp',
  };

  String get storageValue => switch (this) {
    AppBackground.none => 'none',
    AppBackground.botanicalPaper => 'botanical_paper',
    AppBackground.persianWaves => 'persian_waves',
    AppBackground.nightWaves => 'night_waves',
    AppBackground.mistyMountains => 'misty_mountains',
    AppBackground.silkDunes => 'silk_dunes',
    AppBackground.indigoGarden => 'indigo_garden',
    AppBackground.quietDawn => 'quiet_dawn',
  };

  static AppBackground fromStorageValue(String? value) => switch (value) {
    'botanical_paper' => AppBackground.botanicalPaper,
    'persian_waves' => AppBackground.persianWaves,
    'night_waves' => AppBackground.nightWaves,
    'misty_mountains' => AppBackground.mistyMountains,
    'silk_dunes' => AppBackground.silkDunes,
    'indigo_garden' => AppBackground.indigoGarden,
    'quiet_dawn' => AppBackground.quietDawn,
    null => AppBackground.persianWaves,
    _ => AppBackground.none,
  };
}

class AppSettings {
  AppSettings(this.database);
  final AppDatabase database;
  static const _themeKey = 'theme_mode';
  static const _appLockKey = 'app_lock_enabled';
  static const _backgroundKey = 'app_background_v1';
  static const _showArchivedAccountsKey = 'finance_show_archived_accounts_v1';
  static const _morningReminderEnabledKey = 'morning_reminder_enabled_v1';
  static const _morningReminderWindowKey = 'morning_reminder_window_v1';
  static const _morningReminderSentDayKey = 'morning_reminder_sent_day_v1';
  static const _lastSeenReleaseNotesBuildKey =
      'last_seen_release_notes_build_v1';

  Future<String?> readLastSeenReleaseNotesBuild() =>
      database.readMetadata(_lastSeenReleaseNotesBuildKey);

  Future<void> writeLastSeenReleaseNotesBuild(String buildIdentity) =>
      database.writeMetadata(_lastSeenReleaseNotesBuildKey, buildIdentity);

  Future<CalendarVisibility> readCalendarVisibility() async =>
      CalendarVisibility.parse(
        await database.readMetadata('calendar_visibility_v1'),
      );

  Future<void> writeCalendarVisibility(CalendarVisibility value) =>
      database.writeMetadata('calendar_visibility_v1', value.storageValue);

  Future<IranianMoneyUnit> readMoneyUnit() async =>
      await database.readMetadata('iranian_money_unit_v1') == 'toman'
      ? IranianMoneyUnit.toman
      : IranianMoneyUnit.rial;

  Future<void> writeMoneyUnit(IranianMoneyUnit unit) =>
      database.writeMetadata('iranian_money_unit_v1', unit.name);

  Future<ThemeMode> readThemeMode() async {
    final value = await database.readMetadata(_themeKey);
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> writeThemeMode(ThemeMode mode) =>
      database.writeMetadata(_themeKey, switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      });

  Future<ThemePreset> readThemePreset() async =>
      ThemePreset.fromStorage(await database.readMetadata('theme_preset_v1'));

  Future<void> writeThemePreset(ThemePreset preset) =>
      database.writeMetadata('theme_preset_v1', preset.storageValue);

  Future<AppBackground> readBackground() async =>
      AppBackgroundAsset.fromStorageValue(
        await database.readMetadata(_backgroundKey),
      );

  Future<void> writeBackground(AppBackground background) =>
      database.writeMetadata(_backgroundKey, background.storageValue);

  Future<bool> readSeasonalIconsEnabled() async =>
      SeasonalIconsPreference.parse(
        await database.readMetadata(SeasonalIconsPreference.metadataKey),
      );

  /// Callers must await durable success before publishing or native reconciliation.
  Future<void> writeSeasonalIconsEnabled(bool enabled) => database
      .writeMetadata(SeasonalIconsPreference.metadataKey, enabled.toString());

  Future<bool> readAppLockEnabled() async =>
      (await database.readMetadata(_appLockKey)) == 'true';

  Future<void> writeAppLockEnabled(bool enabled) =>
      database.writeMetadata(_appLockKey, enabled.toString());

  Future<bool> readShowTransactionCorrectionHistory() async =>
      await database.readMetadata('finance_correction_history_v1') == 'true';

  Future<void> writeShowTransactionCorrectionHistory(bool enabled) => database
      .writeMetadata('finance_correction_history_v1', enabled.toString());

  Future<bool> readShowArchivedAccounts() async =>
      (await database.readMetadata(_showArchivedAccountsKey)) == 'true';

  Future<void> writeShowArchivedAccounts(bool enabled) =>
      database.writeMetadata(_showArchivedAccountsKey, enabled.toString());

  Future<bool> readMorningReminderEnabled() async =>
      (await database.readMetadata(_morningReminderEnabledKey)) == 'true';

  Future<void> writeMorningReminderEnabled(bool enabled) =>
      database.writeMetadata(_morningReminderEnabledKey, enabled.toString());

  Future<MorningReminderWindow> readMorningReminderWindow() async =>
      MorningReminderWindow.parse(
        await database.readMetadata(_morningReminderWindowKey),
      );

  Future<void> writeMorningReminderWindow(MorningReminderWindow window) =>
      database.writeMetadata(_morningReminderWindowKey, window.storageValue);

  Future<String?> readMorningReminderSentDay() =>
      database.readMetadata(_morningReminderSentDayKey);

  Future<void> writeMorningReminderSentDay(String dayKey) =>
      database.writeMetadata(_morningReminderSentDayKey, dayKey);
}
