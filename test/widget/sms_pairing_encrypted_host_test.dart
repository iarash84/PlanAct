import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:planact/app/backup_application_scope.dart';
import 'package:planact/app/planact_app.dart';
import 'package:planact/core/application/command_gate.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/features/backup/data/file_backup_actions.dart';
import 'package:planact/features/backup/domain/backup_package.dart';
import 'package:planact/features/commitments/data/drift_commitment_repository.dart';
import 'package:planact/features/finance/application/finance_use_cases.dart';
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/presentation/finance_page.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:planact/features/inbox/data/sms_background_runtime.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/presentation/inbox_page.dart';
import 'package:planact/features/today/presentation/today_page.dart';

import '../repository/sms_transfer_pair_test.dart' show stagePair;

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
      name: 'host.planact',
      size: await file.length(),
      path: file.path,
    ),
  ]);
}

class _Runtime extends SmsBackgroundRuntime {
  final events = <String>[];
  Future<void> Function()? onSuspend;
  @override
  Future<void> configure(String path) async => events.add('configure');
  @override
  Future<void> suspend() async {
    events.add('suspend');
    await onSuspend?.call();
  }

  @override
  Future<void> resume() async => events.add('resume');
}

Future<void> _until(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 300; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (ready()) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  fail('Host application did not reach expected state');
}

PlanActApp _app(WidgetTester tester) =>
    tester.widget<PlanActApp>(find.byType(PlanActApp));
DriftCommitmentRepository _repository(WidgetTester tester) =>
    _app(tester).repository! as DriftCommitmentRepository;

void main() {
  testWidgets(
    'production host encrypted import drains retires replaces and rebinds paired consumers',
    (tester) async => tester.runAsync(() async {
      final root = await Directory.systemTemp.createTemp('pair-host-');
      final sourceDirectory = await Directory('${root.path}/source').create();
      final targetDirectory = await Directory('${root.path}/target').create();
      final backup = File('${root.path}/host.planact');
      // FilePicker has no default implementation in an isolated widget process.
      FilePicker.platform = _Picker(backup);
      PackageInfo.setMockInitialValues(
        appName: 'PlanAct',
        packageName: 'test',
        version: '1',
        buildNumber: '1',
        buildSignature: '',
      );
      final release = Completer<void>();
      try {
        await tester.pumpWidget(
          BackupApplicationScope(
            key: const ValueKey('source-host'),
            directory: () async => sourceDirectory,
            smsRuntime: _Runtime(),
            synchronizeReminders: (_) async {},
            clearNotifications: () async {},
          ),
        );
        await _until(
          tester,
          () => find.byType(PlanActApp).evaluate().isNotEmpty,
        );
        final source = _repository(tester).database;
        final pair = await stagePair(source, sourcePrefix: 'source-cancelled');
        final dismissed = await stagePair(
          source,
          sourcePrefix: 'source-dismissed',
        );
        final sourceInbox = DriftInboxRepository(source);
        await sourceInbox.dismissTransferPair(
          dismissed.outgoing,
          dismissed.incoming,
        );
        await sourceInbox.dismissTransferPair(pair.outgoing, pair.incoming);
        final legs = await sourceInbox.confirmTransferPair(pair);
        final finance = DriftFinanceRepository(source);
        await FinanceUseCases(finance).voidEntry(
          original: legs.first,
          account: (await finance.listAccounts()).singleWhere(
            (a) => a.id == legs.first.accountId,
          ),
        );
        final sourceEntries = await finance.listEntries();
        final sourceSuggestions = await sourceInbox.listSuggestions();
        final sourceDecision = await source.readMetadata(
          'sms_transfer_pair_v1:${pair.pairKey}',
        );
        late String recoveryKey;
        final exporting = (_app(tester).backupActions! as FileBackupActions)
            .exportRecoveryBackup((key) async {
              recoveryKey = key;
              return true;
            });
        await _until(tester, () => find.byType(PlanActApp).evaluate().isEmpty);
        expect(await exporting, true);
        await _until(
          tester,
          () => find.byType(PlanActApp).evaluate().isNotEmpty,
        );
        expect(
          BackupPackage.decode(await backup.readAsString()).formatVersion,
          2,
        );
        await tester.pumpWidget(const SizedBox());
        await Future<void>.delayed(const Duration(milliseconds: 200));
        // The import cannot read the old live source as a fallback.
        await sourceDirectory.delete(recursive: true);

        final runtime = _Runtime();
        final rebuilds = <AppDatabase>[];
        var clears = 0;
        await tester.pumpWidget(
          BackupApplicationScope(
            key: const ValueKey('target-host'),
            directory: () async => targetDirectory,
            smsRuntime: runtime,
            synchronizeReminders: (database) async {
              rebuilds.add(database);
              if (await database.readMetadata(
                    'sms_transfer_pair_v1:${pair.pairKey}',
                  ) !=
                  null) {
                expect(
                  await File(
                    '${targetDirectory.path}/planact.sqlite.restore-marker',
                  ).exists(),
                  rebuilds.length == 2,
                  reason:
                      'Restore hook precedes commit; final reopen follows it',
                );
                expect(
                  (await DriftFinanceRepository(
                    database,
                  ).listEntries()).map((e) => e.id).toSet(),
                  sourceEntries.map((e) => e.id).toSet(),
                );
              }
            },
            clearNotifications: () async {
              clears++;
            },
          ),
        );
        await _until(
          tester,
          () => find.byType(PlanActApp).evaluate().isNotEmpty,
        );
        final old = _repository(tester);
        final targetPair = await stagePair(
          old.database,
          sourcePrefix: 'target-only',
        );
        await DriftInboxRepository(old.database)
            .confirmTransferPair(targetPair);
        final oldState = tester.state(find.byType(PlanActApp));
        final actions = _app(tester).backupActions! as FileBackupActions;
        final started = Completer<void>();
        final command = old.commandGate!.run(() async {
          started.complete();
          await release.future;
          await old.database.writeMetadata(
            'drained_host_command',
            'target-only',
          );
          await old.list(); // Nested work stays admitted during retirement.
        });
        await started.future;
        final beforeEvents = List<String>.of(runtime.events);
        runtime.onSuspend = () async {
          expect(oldState.mounted, false);
          expect(
            await old.database.readMetadata('drained_host_command'),
            'target-only',
          );
          expect(
            (await old.database.readMetadata(
              'sms_transfer_pair_v1:${targetPair.pairKey}',
            )),
            isNotNull,
          );
        };
        final importing = actions.importRecoveryBackup(
          requestKey: () async => recoveryKey,
          confirmLegacy: () async =>
              fail('Format 2 must not use legacy import'),
        );
        await _until(tester, () => find.byType(PlanActApp).evaluate().isEmpty);
        expect(oldState.mounted, false);
        expect(
          runtime.events,
          beforeEvents,
          reason: 'No suspension/replacement before admitted command drain',
        );
        await expectLater(old.list(), throwsA(isA<StaleApplicationCommand>()));
        release.complete();
        await command;
        expect(await importing, true);
        await _until(
          tester,
          () => find.byType(PlanActApp).evaluate().isNotEmpty,
        );
        final fresh = _repository(tester);
        expect(identical(fresh.database, old.database), false);
        expect(runtime.events.skip(beforeEvents.length), [
          'suspend',
          'configure',
          'resume',
        ]);
        expect(clears, 1);
        expect(
          rebuilds.length,
          3,
        ); // Startup, restore hook, final fresh generation.
        await expectLater(old.list(), throwsA(isA<StaleApplicationCommand>()));
        expect(
          await fresh.database.readMetadata('drained_host_command'),
          isNull,
        );
        expect(
          await fresh.database.readMetadata(
            'sms_transfer_pair_v1:${targetPair.pairKey}',
          ),
          isNull,
        );
        expect(
          await fresh.database.readMetadata(
            'sms_transfer_pair_v1:${pair.pairKey}',
          ),
          sourceDecision,
        );
        await _until(
          tester,
          () =>
              find.byType(TodayPage).evaluate().isNotEmpty &&
              tester.widget<TodayPage>(find.byType(TodayPage)).dashboard !=
                  null,
        );
        final today = tester.widget<TodayPage>(find.byType(TodayPage));
        expect(today.dashboard!.inbox.map((s) => s.id).toSet(), {
          'inbox:${dismissed.outgoing.id.value}',
          'inbox:${dismissed.incoming.id.value}',
        });
        expect(today.dashboard!.financialSnapshot.unmatchedTransactionCount, 0);
        today.onOpenInbox!();
        await _until(
          tester,
          () => find.byType(InboxPage).evaluate().isNotEmpty,
        );
        final inboxPage = tester.widget<InboxPage>(find.byType(InboxPage));
        final inbox = inboxPage.inbox.repository as DriftInboxRepository;
        expect(
          (await inbox.listSuggestions()).map((s) => s.id).toSet(),
          sourceSuggestions.map((s) => s.id).toSet(),
        );
        final restoredSuggestions = await inbox.listSuggestions();
        for (final original in sourceSuggestions) {
          expect(
            restoredSuggestions
                .singleWhere((s) => s.id == original.id)
                .extractedEvidence!
                .toJson(),
            original.extractedEvidence!.toJson(),
          );
        }
        expect(
          await inbox.dismissedTransferPairs(),
          contains(dismissed.pairKey),
        );
        expect(
          (await inbox.listSuggestions()).where(
            (s) => s.status == SuggestionStatus.confirmed,
          ),
          hasLength(2),
        );
        await inbox.confirmTransferPair(pair);
        expect(
          (await inboxPage.finance.listEntries()).map((e) => e.id).toSet(),
          sourceEntries.map((e) => e.id).toSet(),
        );
        final observations = await BankBalanceStore(fresh.database)
            .observations();
        expect(observations, hasLength(2));
        expect(observations.map((o) => o.irr).toSet(), {9000, 6000});
        expect(observations.map((o) => o.accountId).toSet(), {
          pair.fromAccountId.value,
          pair.toAccountId.value,
        });
        for (final item in [pair.outgoing, pair.incoming]) {
          expect(
            observations
                .singleWhere((o) => o.id == item.id.value)
                .transactionTime!
                .isAtSameMomentAs(item.extractedEvidence!.occurredAt!),
            true,
          );
        }
        Navigator.of(tester.element(find.byType(InboxPage))).pop();
        await tester.pumpAndSettle();
        await tester.tap(
          find.byIcon(Icons.account_balance_wallet_outlined).last,
        );
        await _until(
          tester,
          () => find.byType(FinancePage).evaluate().isNotEmpty,
        );
        final financePage = tester.widget<FinancePage>(
          find.byType(FinancePage).first,
        );
        expect(identical(financePage.repository, inboxPage.finance), true);
        final restoredAccounts = await financePage.repository.listAccounts();
        expect(
          restoredAccounts.map((a) => a.id),
          isNot(contains(targetPair.fromAccountId)),
        );
        for (final account in restoredAccounts) {
          expect(
            (await FinanceUseCases(financePage.repository).balance(account))
                .minorUnits,
            0,
          );
        }
        expect(
          (await financePage.repository.listEntries()).map((e) => e.id).toSet(),
          sourceEntries.map((e) => e.id).toSet(),
        );
        final safety = AppDatabase(
          NativeDatabase(
            File('${targetDirectory.path}/planact.sqlite.restore-safety'),
          ),
        );
        try {
          expect(
            await safety.readMetadata('drained_host_command'),
            'target-only',
          );
          expect(
            await safety.readMetadata(
              'sms_transfer_pair_v1:${targetPair.pairKey}',
            ),
            isNotNull,
          );
          expect(
            await safety.readMetadata('sms_transfer_pair_v1:${pair.pairKey}'),
            isNull,
          );
        } finally {
          await safety.close();
        }
        expect(
          await File('${targetDirectory.path}/planact.sqlite.restore-marker')
              .exists(),
          false,
        );
      } finally {
        if (!release.isCompleted) release.complete();
        await tester.pumpWidget(const SizedBox());
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await root.delete(recursive: true);
      }
    }),
  );
}
