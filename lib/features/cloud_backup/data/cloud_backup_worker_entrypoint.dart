import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:planact/core/database/database_admission.dart';

import '../application/cloud_backup_contracts.dart';
import '../application/cloud_backup_worker.dart';
import '../application/cloud_retention_coordinator.dart';
import 'android_cloud_key_vault.dart';
import 'android_cloud_work_scheduler.dart';
import 'android_google_drive_provider.dart';
import 'cloud_envelope_codec.dart';
import 'private_cloud_staged_files.dart';
import 'sqlite_cloud_operational_state.dart';

@pragma('vm:entry-point')
Future<void> cloudBackupWorkerMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  await runCloudBackupWorker();
}

/// Composition root of one WorkManager run. No secrets, tokens or private
/// paths cross any channel; every durable decision is made by the shared
/// application/domain code against the operational SQLite state. Returns the
/// WorkManager retry flag for deferrals only.
Future<bool> runCloudBackupWorker({
  MethodChannel worker = const MethodChannel('planact/cloud-worker'),
  MethodChannel drive = const MethodChannel('planact/cloud-worker-drive'),
  MethodChannel keys = const MethodChannel('planact/cloud-key-vault'),
  MethodChannel work = const MethodChannel('planact/cloud-work'),
  Future<Directory> Function()? stagingDirectory,
  DateTime Function()? clock,
  bool Function()? cancelled,
}) async {
  var stopped = false;
  worker.setMethodCallHandler((call) async {
    if (call.method == 'stop') stopped = true;
  });
  bool isCancelled() => stopped || (cancelled?.call() ?? false);
  var retry = true;
  _OperationalStore? store;
  try {
    final options = await worker.invokeMapMethod<String, dynamic>('ready');
    stopped = stopped || options?['cancelled'] == true;
    if (isCancelled()) {
      retry = false;
      return false;
    }
    final directory = await getApplicationDocumentsDirectory();
    final personal = File('${directory.path}/planact.sqlite');
    store = await _openStore(personal);
    final state = store.state;
    final configuration = state.readConfiguration();
    final scheduled = options?['generation'];
    if (scheduled is int &&
        scheduled >= 0 &&
        scheduled != configuration.generation) {
      // Stale scheduled work never runs against a newer configuration.
      retry = false;
      return false;
    }
    if (!configuration.enabled || isCancelled()) {
      retry = false;
      return false;
    }
    final files = PrivateCloudStagedFiles(
      await (stagingDirectory?.call() ?? _stagingDirectory()),
    );
    final reference = await cloudWorkerReferenceSchema(
      await getTemporaryDirectory(),
    );
    final provider = AndroidGoogleDriveProvider(
      channel: drive,
      attestPersonalAccount: () async => false,
    );
    retry = await CloudBackupWorkerRun(
      state: state,
      boundary: WorkerCloudBoundary(
        admission: DatabaseAdmission.production!,
        path: store.personal.path,
        cancelled: isCancelled,
      ),
      files: files,
      provider: provider,
      secrets: AndroidCloudKeyVault(channel: keys),
      encryption: CloudEnvelopeCodec(
        validatorMaxPayloadBytes: _validatorMaxBytes,
        registry: state,
      ),
      retries: state,
      retryScheduler: AndroidCloudRetryEnqueuer(channel: work),
      clock: clock ?? () => DateTime.now().toUtc(),
      random: SecureCloudRandom(),
      schemaVersion: reference.$1,
      appVersion: await _appVersion(),
      maxPayloadBytes: _validatorMaxBytes,
      createSnapshot: () => cloudWorkerSnapshotBytes(store!.personal),
      isCancelled: isCancelled,
      retention: CloudRetentionCoordinator(
        state: state,
        completions: state,
        provider: provider,
      ),
    ).run();
    return retry;
  } on CloudBackupFailure catch (failure) {
    // Failures after durable intent stay governed by recorded state; only
    // unresolved deferrals ask WorkManager for another attempt.
    retry =
        failure.kind == CloudFailure.temporary ||
        failure.kind == CloudFailure.rateLimited;
    return retry;
  } catch (_) {
    // No secrets or personal values ever enter runtime logs.
    return true;
  } finally {
    store?.close();
    worker.setMethodCallHandler(null);
    try {
      await worker.invokeMethod<void>('complete', {'retry': retry});
    } on PlatformException {
      // The worker already applies its own bounded fallback.
    }
  }
}

const _validatorMaxBytes = 50 * 1024 * 1024;

class _OperationalStore {
  _OperationalStore(this.state, this.personal);
  final SqliteCloudOperationalState state;
  final File personal;
  void close() => state.close();
}

Future<_OperationalStore> _openStore(File personal) async {
  final operationsPath = await DatabaseAdmission.production!.privateCloudPath();
  final state = SqliteCloudOperationalState.open(
    file: File(operationsPath),
    personalDatabase: personal,
  );
  return _OperationalStore(state, personal);
}

Future<Directory> _stagingDirectory() async {
  final operationsPath = await DatabaseAdmission.production!.privateCloudPath();
  final staging = Directory('${File(operationsPath).parent.path}/staging');
  await staging.create(recursive: true);
  return staging;
}

Future<String> _appVersion() async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version}+${info.buildNumber}';
}
