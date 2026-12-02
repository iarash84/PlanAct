import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:planact/core/application/command_gate.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/features/backup/application/backup_service.dart';
import 'package:planact/features/backup/data/file_backup_actions.dart';
import 'package:planact/features/backup/data/secure_backup_keys.dart';
import 'package:planact/features/backup/data/sqlite_backup_snapshot.dart';
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:planact/features/backup/domain/backup_encryption.dart';
import 'package:planact/features/backup/domain/backup_package.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sms_transfer_pair_test.dart' show stagePair;

class _Picker extends FilePicker {
  _Picker(this.file);
  final File file;
  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Uint8List? bytes,
    bool lockParentWindow = false,
  }) async => file.path;
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => FilePickerResult([
    PlatformFile(
      name: 'pair.planact',
      size: await file.length(),
      path: file.path,
    ),
  ]);
}

class _NoKeys implements BackupKeyStorage {
  @override
  Future<Uint8List> loadKey(String id) async =>
      throw StateError('No installation key');
}

class _Rebind implements BackupRebuildHook {
  _Rebind(this.action);
  final Future<void> Function() action;
  @override
  Future<void> rebuild() => action();
}

List<String> _schema(File file) {
  final raw = sqlite3.open(file.path);
  try {
    return SqliteBackupStorage.schema(raw);
  } finally {
    raw.close();
  }
}

Future<Map<String, List<Map<String, Object?>>>> _logical(AppDatabase db) async {
  final tables = await db
      .customSelect(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
      )
      .get();
  return {
    for (final table in tables)
      table.read<String>('name'): [
        for (final row
            in await db
                .customSelect(
                  'SELECT * FROM "${table.read<String>('name')}" ORDER BY rowid',
                )
                .get())
          Map<String, Object?>.from(row.data),
      ],
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  FilePicker.platform = _Picker(File("unused"));
  test('production file encrypted pairing restore drains commands, rebinds repositories and preserves cancelled replay', () async {
    final root = await Directory.systemTemp.createTemp('pair-encrypted-');
    final sourceFile = File('${root.path}/source.sqlite');
    final targetFile = File('${root.path}/target.sqlite');
    AppDatabase? source = AppDatabase(NativeDatabase(sourceFile));
    AppDatabase? target = AppDatabase(NativeDatabase(targetFile));
    final previousPicker = FilePicker.platform;
    final backupFile = File('${root.path}/pair.planact');
    FilePicker.platform = _Picker(backupFile);
    PackageInfo.setMockInitialValues(
      appName: 'PlanAct',
      packageName: 'test',
      version: '1',
      buildNumber: '1',
      buildSignature: '',
    );
    try {
      final request = await stagePair(source);
      final dismissed = await stagePair(source, sourcePrefix: 'dismissed');
      final inbox = DriftInboxRepository(source);
      await inbox.dismissTransferPair(dismissed.outgoing, dismissed.incoming);
      await inbox.dismissTransferPair(request.outgoing, request.incoming);
      final legs = await inbox.confirmTransferPair(request);
      final finance = DriftFinanceRepository(source);
      await FinanceUseCases(finance).voidEntry(
        original: legs.first,
        account: (await finance.listAccounts()).singleWhere(
          (a) => a.id == legs.first.accountId,
        ),
      );
      await inbox.confirmTransferPair(request);
      expect(await finance.listEntries(), hasLength(4));
      final sourceStorage = SqliteBackupStorage(
        live: sourceFile,
        schemaVersion: source.schemaVersion,
        expectedSchema: _schema(sourceFile),
        snapshot: sourceFile.readAsBytes,
        closeLive: source.close,
      );
      BackupService service(
        SqliteBackupStorage storage,
        BackupRebuildHook rebuild,
      ) => BackupService(
        storage: storage,
        validator: const BackupValidator(currentSchemaVersion: 22),
        rebuildHook: rebuild,
        keyStorage: _NoKeys(),
        encryptor: AesGcmBackupEncryptor(),
        nonceGenerator: SecureBackupNonce(),
      );
      late Uint8List exportedPayload;
      final exporter = FileBackupActions(
        service: service(sourceStorage, _Rebind(() async {})),
        keys: const SecureBackupKeys(),
        exportPayload: () async => exportedPayload = await sqliteBackupSnapshot(
          database: source!,
          target: File('${root.path}/export.sqlite'),
          redact: true,
        ),
        exclusive: (action) => action(),
      );
      late String recoveryKey;
      expect(
        await exporter.exportRecoveryBackup((text) async {
          recoveryKey = text;
          return true;
        }),
        true,
      );
      final package = BackupPackage.decode(await backupFile.readAsString());
      expect(package.formatVersion, 2);
      expect(package.schemaVersion, 22);
      expect(package.encode(), isNot(contains(recoveryKey)));
      // Compare all logical rows against the actual privacy-redacted export.
      await File('${root.path}/export.sqlite').writeAsBytes(exportedPayload);
      final snapshot = AppDatabase(
        NativeDatabase(File('${root.path}/export.sqlite')),
      );
      final expected = await _logical(snapshot);
      await snapshot.close();
      await source.close();
      source = null;
      await sourceFile.delete();
      await target.writeMetadata('target_only', 'before');
      final before = await _logical(target);
      final wrongKeyActions = FileBackupActions(
        service: service(
          SqliteBackupStorage(
            live: targetFile,
            schemaVersion: 22,
            expectedSchema: _schema(targetFile),
            snapshot: targetFile.readAsBytes,
            closeLive: () async =>
                fail('Wrong key must not close live database'),
          ),
          _Rebind(() async => fail('Wrong key must not rebind')),
        ),
        keys: const SecureBackupKeys(),
        exportPayload: targetFile.readAsBytes,
        exclusive: (action) => action(),
      );
      await expectLater(
        wrongKeyActions.importRecoveryBackup(
          requestKey: () async => List.filled(64, '0').join(),
          confirmLegacy: () async => false,
        ),
        throwsA(anything),
      );
      expect(await _logical(target), before);
      var repository = DriftInboxRepository(target);
      final oldRepository = repository;
      final gate = CommandGate();
      CommandGate.bind(target, gate);
      final started = Completer<void>();
      final release = Completer<void>();
      final active = gate.run(() async {
        started.complete();
        await release.future;
        await target!.writeMetadata('drained', 'yes');
      });
      await started.future;
      var closed = false;
      final storage = SqliteBackupStorage(
        live: targetFile,
        schemaVersion: 22,
        expectedSchema: _schema(targetFile),
        snapshot: () => sqliteBackupSnapshot(
          database: target!,
          target: File('${root.path}/safety.sqlite'),
          redact: false,
        ),
        closeLive: () async {
          await target!.close();
          target = null;
          closed = true;
        },
      );
      final rebuild = _Rebind(() async {
        expect(closed, true);
        target = AppDatabase(NativeDatabase(targetFile));
        CommandGate.bind(target!, CommandGate());
        repository = DriftInboxRepository(target!);
        expect(identical(repository, oldRepository), false);
        expect(await _logical(target!), expected);
      });
      final actions = FileBackupActions(
        service: service(storage, rebuild),
        keys: const SecureBackupKeys(),
        exportPayload: targetFile.readAsBytes,
        exclusive: (action) async {
          await gate.retire();
          return action();
        },
      );
      final restoring = actions.importRecoveryBackup(
        requestKey: () async => recoveryKey,
        confirmLegacy: () async => false,
      );
      // Wait for picker/key processing and retirement without timing assumptions.
      while (true) {
        try {
          await gate.run(() async {});
        } on StaleApplicationCommand {
          break;
        }
        await Future<void>.delayed(Duration.zero);
      }
      expect(
        closed,
        false,
        reason: 'An admitted command must finish before replacement',
      );
      await expectLater(
        gate.run(() async {}),
        throwsA(isA<StaleApplicationCommand>()),
      );
      release.complete();
      await active;
      expect(await restoring, true);
      expect(
        await repository.dismissedTransferPairs(),
        contains(dismissed.pairKey),
      );
      expect(await repository.confirmTransferPair(request), hasLength(2));
      expect(await DriftFinanceRepository(target!).listEntries(), hasLength(4));
      final reports = await BankBalanceStore(target!).observations();
      expect(reports.map((r) => r.irr).toSet(), {9000, 6000});
      expect(reports.map((r) => r.accountId).toSet(), {
        request.fromAccountId.value,
        request.toAccountId.value,
      });
      for (final item in [request.outgoing, request.incoming]) {
        expect(
          reports
              .singleWhere((r) => r.id == item.id.value)
              .transactionTime!
              .isAtSameMomentAs(item.extractedEvidence!.occurredAt!),
          true,
        );
      }
      final safety = AppDatabase(NativeDatabase(storage.safety));
      final safetyState = await _logical(safety);
      await safety.close();
      expect(
        safetyState['schema_metadata'],
        containsAll(before['schema_metadata']!),
      );
      expect(
        safetyState['schema_metadata']!.singleWhere(
          (row) => row['key'] == 'drained',
        )['value'],
        'yes',
      );
      expect(await storage.marker.exists(), false);
      await target!.close();
      target = AppDatabase(NativeDatabase(targetFile));
      repository = DriftInboxRepository(target!);
      expect(await _logical(target!), expected);
      await repository.confirmTransferPair(request);
      expect(await DriftFinanceRepository(target!).listEntries(), hasLength(4));
      final metadata = await target!.readMetadata(
        'sms_transfer_pair_v1:${request.pairKey}',
      );
      expect(jsonDecode(metadata!)['priorDismissal']['action'], 'dismissed');
    } finally {
      FilePicker.platform = previousPicker;
      await source?.close();
      await target?.close();
      await root.delete(recursive: true);
    }
  });
}
