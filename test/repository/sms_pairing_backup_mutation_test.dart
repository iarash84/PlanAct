import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/features/backup/data/sqlite_backup_storage.dart';
import 'package:planact/features/inbox/data/drift_inbox_repository.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sms_transfer_pair_test.dart' show stagePair;

void main() {
  final mutations = <String, void Function(Map<String, dynamic>)>{
    'unknown version': (data) => data['version'] = 99,
    'unknown action': (data) => data['action'] = 'automatic',
    'reversed source identity': (data) =>
        data['suggestions'] = (data['suggestions'] as List).reversed.toList(),
    'wrong group': (data) => data['groupId'] = data['suggestions'][1],
    'missing leg': (data) => data['entries'] = [data['entries'][0]],
    'swapped legs': (data) =>
        data['entries'] = (data['entries'] as List).reversed.toList(),
    'same account': (data) => data['toAccountId'] = data['fromAccountId'],
    'missing snapshot': (data) => data.remove('incomingSnapshot'),
    'invalid timestamp': (data) => data['at'] = 'not-a-time',
    'foreign dismissal': (data) => data['priorDismissal']['suggestions'] = [],
    'wrong dismissal action': (data) =>
        data['priorDismissal']['action'] = 'confirmed',
  };
  for (final mutation in mutations.entries) {
    test(
      'strict paired backup rejects ${mutation.key} without writes',
      () async {
        final root = await Directory.systemTemp.createTemp('pair-mutation-');
        final file = File('${root.path}/live.sqlite');
        final db = AppDatabase(NativeDatabase(file));
        try {
          final request = await stagePair(db);
          final inbox = DriftInboxRepository(db);
          await inbox.dismissTransferPair(request.outgoing, request.incoming);
          await inbox.confirmTransferPair(request);
          await db.close();
          final raw = sqlite3.open(file.path);
          final schema = SqliteBackupStorage.schema(raw);
          raw.close();
          final storage = SqliteBackupStorage(
            live: file,
            schemaVersion: 22,
            expectedSchema: schema,
            snapshot: file.readAsBytes,
            closeLive: () async {},
          );
          final original = await file.readAsBytes();
          await storage.validatePayload(original);
          final payload = File('${root.path}/malicious.sqlite');
          await payload.writeAsBytes(original);
          final attacker = sqlite3.open(payload.path);
          try {
            final key = 'sms_transfer_pair_v1:${request.pairKey}';
            final data = jsonDecode(
              attacker.select('SELECT value FROM schema_metadata WHERE key=?', [
                    key,
                  ]).single['value']
                  as String,
            ) as Map<String, dynamic>;
            mutation.value(data);
            attacker.execute('UPDATE schema_metadata SET value=? WHERE key=?', [
              jsonEncode(data),
              key,
            ]);
          } finally {
            attacker.close();
          }
          final malicious = await payload.readAsBytes();
          await expectLater(
            storage.validatePayload(malicious),
            throwsA(anything),
          );
          expect(await payload.readAsBytes(), malicious);
          expect(await file.readAsBytes(), original);
          expect(await File('${file.path}.restore-validation').exists(), false);
        } finally {
          await db.close();
          await root.delete(recursive: true);
        }
      },
    );
  }
}
