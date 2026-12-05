import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/core/database/app_database_lifecycle.dart';
import 'package:planact/core/database/database_admission.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/database-admission');
  final calls = <MethodCall>[];
  late Directory directory;
  late File file;

  setUp(() async {
    calls.clear();
    directory = await Directory.systemTemp.createTemp('admission-');
    file = File('${directory.path}/planact.sqlite');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'acquire':
              return {'token': 'lease-${calls.length}', 'generation': 7};
            case 'beginReplacement':
              return 8;
            case 'release':
              // Prove the executor closed, not merely that release was called.
              final db = sqlite3.open(file.path);
              try {
                db.execute('BEGIN EXCLUSIVE');
                db.execute('ROLLBACK');
              } finally {
                db.close();
              }
              return null;
            default:
              return null;
          }
        });
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await directory.delete(recursive: true);
  });

  test(
    'native lease precedes executor creation and covers its lifetime',
    () async {
      final owner = await AppDatabaseLifecycle.openAdmitted(file.path, () {
        expect(calls.map((c) => c.method), ['acquire']);
        return NativeDatabase(file);
      }, boundary: DatabaseAdmission(channel: channel));
      expect(owner.admission!.generation, 7);
      await owner.database.customSelect('SELECT 1').get();
      expect(calls.length, 1);
      await owner.close();
      await owner.close();
      expect(calls.map((c) => c.method), ['acquire', 'release']);
    },
  );

  test('native admission failure never constructs an executor', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
          throw PlatformException(code: 'database_admission');
        });
    var constructed = false;
    await expectLater(
      AppDatabaseLifecycle.openAdmitted(file.path, () {
        constructed = true;
        return NativeDatabase(file);
      }, boundary: DatabaseAdmission(channel: channel)),
      throwsA(isA<PlatformException>()),
    );
    expect(constructed, false);
  });

  test('exclusive parent capability is scoped and never leaks', () async {
    final admission = DatabaseAdmission(channel: channel);
    final parent = await admission.acquire(file.path, exclusive: true);
    expect(DatabaseAdmission.parentToken, isNull);
    await parent.run(() async {
      final child = await admission.acquire(file.path);
      expect((calls.last.arguments as Map)['parent'], parent.token);
      expect(await parent.beginReplacement(), 8);
      await child.release();
    });
    expect(DatabaseAdmission.parentToken, isNull);
    await parent.release();
    expect(() => parent.run(() async {}), throwsStateError);
  });
}
