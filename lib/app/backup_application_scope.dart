import 'package:planact/features/today/data/android_today_widget.dart';
import 'package:planact/core/localization/planact_localizations.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:flutter/foundation.dart';
import 'package:planact/core/localization/persian_copy.g.dart';

import 'dart:io';

import 'package:planact/core/database/database_admission.dart';

import 'package:planact/features/inbox/data/sms_background_runtime.dart';
import 'package:planact/features/inbox/data/drift_sms_detection_notification_store.dart';
import 'package:planact/features/inbox/application/sms_detection_notifications.dart';

import 'package:planact/features/calendar/application/holiday_package_service.dart';
import 'package:planact/features/calendar/data/sqlite_holiday_package_store.dart';
import 'package:planact/features/calendar/data/file_holiday_package_source.dart';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/app/theme/planact_theme.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/core/database/app_database_lifecycle.dart';
import 'package:planact/features/backup/application/backup_service.dart';
import 'package:planact/features/backup/data/file_backup_actions.dart';
import 'package:planact/features/backup/data/secure_backup_keys.dart';
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:planact/features/backup/data/sqlite_backup_snapshot.dart';
import 'package:planact/features/backup/domain/backup_encryption.dart';
import 'package:planact/features/backup/domain/backup_package.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/reminders/application/reminder_platform.dart';
import 'package:planact/features/reminders/application/reminder_service.dart';
import 'package:planact/features/reminders/domain/reminder.dart';
import 'package:planact/features/reminders/data/drift_reminder_repository.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:planact/features/cloud_backup/application/foreground_cloud_backup.dart';
import 'package:planact/features/cloud_backup/data/android_cloud_key_vault.dart';
import 'package:planact/features/cloud_backup/data/android_cloud_work_scheduler.dart';
import 'package:planact/features/cloud_backup/data/android_google_drive_provider.dart';
import 'package:planact/features/cloud_backup/data/cloud_envelope_codec.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_operational_state.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_snapshot.dart';

class BackupApplicationScope extends StatefulWidget {
  const BackupApplicationScope({
    super.key,
    this.directory,
    this.synchronizeReminders,
    this.clearNotifications,
    this.smsRuntime = const SmsBackgroundRuntime(),
  });

  // Native defaults remain production-owned; isolated tests inject only the
  // filesystem location and platform effects, never an in-memory repository.
  final Future<Directory> Function()? directory;
  final Future<void> Function(AppDatabase database)? synchronizeReminders;
  final Future<void> Function()? clearNotifications;
  final SmsBackgroundRuntime smsRuntime;
  @override
  State<BackupApplicationScope> createState() => _BackupApplicationScopeState();
}

class _BackupApplicationScopeState extends State<BackupApplicationScope>
    with WidgetsBindingObserver
    implements BackupRebuildHook, CloudDatabaseBoundary {
  AppDatabaseLifecycle? _owner;
  late File _live;
  FileBackupActions? _actions;
  SqliteCloudOperationalState? _cloudState;
  ForegroundCloudBackup? _cloud;
  bool _cloudUnavailable = false;
  HolidayPackageService? _holidayPackages;
  String? _message;
  bool _busy = true;
  bool _failed = false;
  int _generation = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _close() async {
    final owner = _owner;
    _owner = null;
    await owner?.close();
  }

  Future<void> _open() async {
    if (_disposed) throw StateError('Application host disposed');
    final owner = await AppDatabaseLifecycle.openAdmitted(
      _live.path,
      () => NativeDatabase.createInBackground(_live),
    );
    _owner = owner;
    await owner.database.customSelect('SELECT 1').get();
    if (_disposed) {
      await owner.close();
      if (identical(_owner, owner)) _owner = null;
      throw StateError('Application host disposed');
    }
  }

  Future<void> _clearNotifications() async {
    if (widget.clearNotifications case final clear?) {
      await clear();
      return;
    }
    await AndroidReminderPlatformAdapter().suspendAlarms();
    await FlutterLocalNotificationsPlugin().cancelAll();
  }

  Future<void> _start() async {
    // Startup recovery is itself a replacement boundary, before any connection.
    DatabaseLease? lease;
    try {
      final directory =
          await (widget.directory?.call() ??
              getApplicationDocumentsDirectory());
      _live = File('${directory.path}/planact.sqlite');
      await widget.smsRuntime.configure(_live.path);
      if (await File('${_live.path}.restore-marker').exists()) {
        await widget.smsRuntime.suspend();
      } else {
        await widget.smsRuntime.suspendForStartup(
          canContinue: () => !_disposed,
        );
      }
      lease = await DatabaseAdmission.production?.acquire(
        _live.path,
        exclusive: true,
        recovery: true,
      );
      if (lease == null) {
        await _startAdmitted();
      } else {
        await lease.run(_startAdmitted);
        await _close();
        await lease.release();
        lease = null;
        if (!_failed && !_disposed) await _open();
      }
      // Do not schedule an SMS worker behind our own exclusive startup lease.
      // Resume only after the production shared connection has reopened.
      if (!_failed && !_disposed) await _resumeSms();
    } catch (_) {
      await _close();
      _failed = true;
      _message = PersianCopy.backupApplicationScopeStartMessage3;
    } finally {
      await lease?.release();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startAdmitted() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      _actions = null;
      final directory =
          await (widget.directory?.call() ??
              getApplicationDocumentsDirectory());
      _live = File('${directory.path}/planact.sqlite');
      if (_disposed) throw StateError('Application host disposed');
      _holidayPackages = HolidayPackageService(
        SqliteHolidayPackageStore(
          File('${directory.path}/holiday-packages.sqlite'),
        ),
        FileHolidayPackageSource(),
      );
      try {
        await _holidayPackages!.load();
      } catch (_) {
        _message = PersianCopy.backupApplicationScopeStartMessage;
      }
      // Build a trusted reference using the real current creation/migration code.
      final reference = File(
        '${directory.path}/planact-schema-reference.sqlite',
      );
      if (await reference.exists()) await reference.delete();
      final expected = AppDatabase(NativeDatabase(reference));
      await expected.customSelect('SELECT 1').get();
      final version = expected.schemaVersion;
      await expected.close();
      final referenceDb = sqlite3.open(reference.path, mode: OpenMode.readOnly);
      final schema = SqliteBackupStorage.schema(referenceDb);
      referenceDb.close();
      await reference.delete();
      final storage = SqliteBackupStorage(
        live: _live,
        schemaVersion: version,
        expectedSchema: schema,
        snapshot: () => _snapshot(redact: false),
        closeLive: _close,
        beforeReplace: () async {
          await _close();
          await DatabaseAdmission.current?.beginReplacement();
        },
        afterCommit: () async {
          await DatabaseAdmission.current?.commitReplacement();
        },
      );
      final recovering = await storage.marker.exists();
      // Keep crash recovery evidence until reopening and platform rebuild both
      // succeed. The storage-only recovery helper clears the marker too early
      // for this application lifecycle.
      if (recovering) await storage.restoreSafetySnapshot();
      await _open();
      if (recovering) {
        await _suppressRestoredSmsNotifications();
        await _clearNotifications();
      }
      try {
        await _synchronizeReminders();
      } on ReminderPermissionUnavailable {
        // Normal startup must remain usable without optional capabilities.
        // Recovery still requires a successful rebuild before committing.
        if (recovering) rethrow;
        _message = PersianCopy.backupApplicationScopeStartMessage2;
      }
      if (recovering) await storage.clearRecoveryMarker();
      // Also resolves a crash after the safety marker was removed but before
      // the admission commit; the reopened database and rebuild succeeded.
      await DatabaseAdmission.current?.commitReplacement();
      const keys = SecureBackupKeys();
      final service = BackupService(
        storage: storage,
        validator: BackupValidator(currentSchemaVersion: version),
        rebuildHook: this,
        keyStorage: keys,
        encryptor: AesGcmBackupEncryptor(),
        nonceGenerator: SecureBackupNonce(),
      );
      _actions = FileBackupActions(
        service: service,
        keys: keys,
        exportPayload: () => _snapshot(redact: true),
        exclusive: _exclusive,
      );
      if (Platform.isAndroid) {
        try {
          final cloudState = _cloudState ??=
              await SqliteCloudOperationalState.openAndroidPrivate(
                personalDatabase: _live,
              );
          final vault = AndroidCloudKeyVault();
          final snapshot = SqliteCloudSnapshot(
            boundary: this,
            validation: storage,
            service: service,
            redactedSnapshot: () => _snapshot(redact: true),
          );
          _cloud = ForegroundCloudBackup(
            state: cloudState,
            provider: (attest) => AndroidGoogleDriveProvider(
              attestPersonalAccount: attest,
              existingAccountRef: () => _cloud?.account?.accountRef,
            ),
            decryption: CloudEnvelopeCodec(
              validatorMaxPayloadBytes: snapshot.maxPayloadBytes,
              registry: cloudState,
            ),
            snapshots: snapshot,
            restore: snapshot,
            boundary: this,
            scheduler: AndroidCloudWorkScheduler(),
            keys: vault,
            security: vault,
            random: SecureCloudRandom(),
          );
          _cloud!.foreground =
              WidgetsBinding.instance.lifecycleState ==
              AppLifecycleState.resumed;
          _cloudUnavailable = false;
        } catch (_) {
          // Cloud unavailability must not block local-first startup/manual backup.
          _cloud = null;
          _cloudUnavailable = true;
        }
      }
      // The startup wrapper releases native exclusivity before publishing UI.
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('PlanAct startup preparation failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      await _close();
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
          _message = PersianCopy.backupApplicationScopeStartMessage3;
        });
      }
    }
  }

  Future<Uint8List> _snapshot({required bool redact}) => sqliteBackupSnapshot(
    database: _owner!.database,
    target: File('${_live.path}.export-snapshot'),
    redact: redact,
  );

  Future<void> _synchronizeReminders() async {
    if (widget.synchronizeReminders case final synchronize?) {
      await synchronize(_owner!.database);
      if (_disposed) throw StateError('Application host disposed');
      return;
    }
    final platform = AndroidReminderPlatformAdapter();
    await platform.configureAlarms(
      databasePath: _live.path,
      schemaVersion: _owner!.database.schemaVersion,
    );
    await platform.initialize();
    await ReminderService(
      repository: DriftReminderRepository(_owner!.database),
      platform: platform,
    ).reconcile(now: DateTime.now().toUtc());
  }

  Future<void> _resumeSms() async {
    if (_disposed || await File('${_live.path}.restore-marker').exists()) {
      throw StateError('SMS rebind requires committed database');
    }
    await widget.smsRuntime.configure(_live.path);
    await widget.smsRuntime.resume();
  }

  Future<void> _suppressRestoredSmsNotifications() async {
    final store = DriftSmsDetectionNotificationStore(_owner!.database);
    final raw = await store.read();
    if (raw == null) return;
    final state = SmsDetectionNotificationState.decode(raw);
    await store.compareAndWrite(
      raw,
      state
          .copy(
            backlog: [],
            delivered: {
              ...state.delivered,
              ...state.eligible,
              ...state.members,
              for (final batch in state.backlog) ...batch.members,
            },
            visible: {},
            attempted: true,
            isDismissed: true,
          )
          .encode(),
    );
  }

  @override
  Future<void> rebuild() async {
    await _close();
    await _open();
    await _suppressRestoredSmsNotifications();
    // Restored platform IDs are not authoritative; cancel the old installation
    // queue before deterministic reconciliation on the replacement state.
    await _clearNotifications();
    await _synchronizeReminders();
    if (_disposed) throw StateError('Application host disposed');
  }

  @override
  Future<T> withSharedAdmission<T>(
    Future<T> Function(int databaseGeneration) action,
  ) async {
    final admission = DatabaseAdmission.production;
    if (admission == null || _busy || _disposed || _failed) {
      throw const CloudBackupFailure(CloudFailure.stale);
    }
    final lease = await admission.acquire(_live.path);
    try {
      return await action(lease.generation);
    } finally {
      await lease.release();
    }
  }

  Future<T> _cloudExclusive<T>(
    Future<T> Function(int databaseGeneration) action,
  ) async {
    if (DatabaseAdmission.production == null) {
      throw const CloudBackupFailure(CloudFailure.incompatible);
    }
    late T result;
    await _exclusive(() async {
      result = await action(DatabaseAdmission.current!.generation);
      return true;
    });
    return result;
  }

  @override
  Future<T> withExclusiveSnapshotBoundary<T>(
    Future<T> Function(int databaseGeneration) action,
  ) => _cloudExclusive(action);

  @override
  Future<T> withForegroundRestoreBoundary<T>(
    Future<T> Function(int databaseGeneration) action,
  ) => _cloudExclusive(action);

  Future<bool> _exclusive(Future<bool> Function() operation) async {
    if (_busy || _disposed) throw StateError('Backup host unavailable');
    setState(() {
      _busy = true;
      _message = null;
    });
    // Admission closes before yielding. Disposal is not command completion:
    // admitted commands must finish all writes and platform effects first.
    final drained = _owner!.commands.retire();
    var smsSuspended = false;
    DatabaseLease? lease;
    try {
      // Retire publication before snapshot/replacement work. Failure blocks the
      // boundary rather than retaining pre-restore titles in a native cache.
      final frameEnded = WidgetsBinding.instance.endOfFrame;
      await TodayWidgetRuntime.publisher.retire();
      await frameEnded;
      await drained;
      await widget.smsRuntime.suspend();
      smsSuspended = true;
      if (widget.synchronizeReminders == null) {
        await AndroidReminderPlatformAdapter().suspendAlarms();
      }
      await _close();
      lease = await DatabaseAdmission.production?.acquire(
        _live.path,
        exclusive: true,
        recovery: true,
      );
      Future<bool> admitted() async {
        await _open();
        return operation();
      }

      final success = lease == null
          ? await admitted()
          : await lease.run(admitted);
      _message = success
          ? PersianCopy.backupApplicationScopeExclusiveMessage
          : null;
      return success;
    } catch (_) {
      _message = PersianCopy.backupApplicationScopeExclusiveMessage2;
      if (await File('${_live.path}.restore-marker').exists()) {
        await _close();
      }
      rethrow;
    } finally {
      await _close();
      await lease?.release();
      // Export/cancel also retired the old generation. Reopen rather than
      // reviving callbacks which still hold that generation's repositories.
      if (!_disposed && !await File('${_live.path}.restore-marker').exists()) {
        try {
          await _close();
          await _open();
          try {
            await _synchronizeReminders();
          } on ReminderPermissionUnavailable {
            _message = PersianCopy.backupApplicationScopeStartMessage2;
          }
          if (smsSuspended) await _resumeSms();
        } catch (_) {
          await _close();
        }
      }
      if (_owner == null) {
        // Do not reopen an uncommitted candidate after failed recovery.
        _failed = true;
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _generation++;
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final cloud = _cloud;
    if (cloud == null) return;
    cloud.foreground = state == AppLifecycleState.resumed;
    if (!cloud.foreground) cloud.foregroundEpoch++;
  }

  @override
  void dispose() {
    // Retire synchronously; close waits for admitted commands even if the host
    // is removed while a restore/rebuild is awaiting a platform operation.
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    final cloud = _cloud;
    final cloudState = _cloudState;
    if (cloud != null && cloudState != null) {
      cloud.dispose(cloudState.close);
    } else {
      cloudState?.close();
    }
    _owner?.commands.retire();
    _close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_busy && !_failed && _owner != null) {
      return PlanActApp(
        key: ValueKey(_generation),
        repository: DriftCommitmentRepository(_owner!.database),
        holidayPackages: _holidayPackages,
        backupActions: _actions,
        cloudBackup: _cloud,
        cloudBackupUnavailable: _cloudUnavailable,
        backupMessage: _message,
      );
    }
    return MaterialApp(
      theme: PlanActTheme.light(),
      darkTheme: PlanActTheme.dark(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: _busy
                ? CircularProgressIndicator(
                    semanticsLabel: planActL10n(context)
                        .backupApplicationScopeBuildSemanticsLabel,
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _message ??
                            planActL10n(context)
                                .backupApplicationScopeBuildChildren,
                      ),
                      TextButton(
                        onPressed: _start,
                        child: Text(planActL10n(context).commonRetry),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
