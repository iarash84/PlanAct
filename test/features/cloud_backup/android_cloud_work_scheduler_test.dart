import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/application/cloud_retry_coordinator.dart';
import 'package:planact/features/cloud_backup/data/android_cloud_work_scheduler.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('planact/cloud-work');
  final calls = <MethodCall>[];
  late Future<Object?> Function(MethodCall) respond;
  late AndroidCloudWorkScheduler scheduler;
  const enqueuer = AndroidCloudRetryEnqueuer(channel: channel);
  setUp(() {
    calls.clear();
    scheduler = AndroidCloudWorkScheduler(channel: channel);
    respond = (_) async => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) {
          calls.add(call);
          return respond(call);
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'schedule and enqueueNow send explicit generation and network choice',
    () async {
      await scheduler.schedule(
        generation: 4,
        schedule: CloudSchedule.weekly,
        unmeteredOnly: true,
      );
      expect(calls.single.method, 'schedule');
      expect(calls.single.arguments, {
        'generation': 4,
        'schedule': 'weekly',
        'unmeteredOnly': true,
      });
      await scheduler.enqueueNow(generation: 4, unmeteredOnly: false);
      expect(calls.last.method, 'enqueueNow');
      expect(calls.last.arguments, {'generation': 4, 'unmeteredOnly': false});
    },
  );

  test('cancelAll carries no arguments and rejects unknown data', () async {
    await scheduler.cancelAll();
    expect(calls.single.method, 'cancelAll');
    expect(calls.single.arguments, isEmpty);
    await expectLater(
      scheduler.schedule(
        generation: -1,
        schedule: CloudSchedule.daily,
        unmeteredOnly: true,
      ),
      throwsA(isA<CloudBackupFailure>()),
    );
    expect(calls, hasLength(1));
  });

  test('retry enqueueing carries durable intent without secrets', () async {
    await enqueuer.enqueueRetry(
      CloudPendingRetry(
        backupId: cloudEncode(List.filled(16, 1)),
        generation: 4,
        attempt: 2,
        dueAt: DateTime.utc(2026, 12, 15, 12),
        unmeteredOnly: true,
      ),
    );
    expect(calls.single.method, 'enqueueRetry');
    expect(calls.single.arguments, {
      'backupId': cloudEncode(List.filled(16, 1)),
      'generation': 4,
      'attempt': 2,
      'dueAtMillis': DateTime.utc(2026, 12, 15, 12).millisecondsSinceEpoch,
      'unmeteredOnly': true,
    });
    await expectLater(
      enqueuer.enqueueRetry(
        CloudPendingRetry(
          backupId: 'short',
          generation: 4,
          attempt: 2,
          dueAt: DateTime.utc(2026),
          unmeteredOnly: true,
        ),
      ),
      throwsA(isA<CloudBackupFailure>()),
    );
    respond = (_) async => throw PlatformException(code: 'temporary');
    await expectLater(
      enqueuer.enqueueRetry(
        CloudPendingRetry(
          backupId: cloudEncode(List.filled(16, 1)),
          generation: 4,
          attempt: 2,
          dueAt: DateTime.utc(2026),
          unmeteredOnly: true,
        ),
      ),
      throwsA(
        isA<CloudBackupFailure>().having(
          (failure) => failure.kind,
          'kind',
          CloudFailure.temporary,
        ),
      ),
    );
  });
}
