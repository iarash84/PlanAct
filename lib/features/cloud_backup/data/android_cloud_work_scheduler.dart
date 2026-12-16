import 'package:flutter/services.dart';

import '../application/cloud_backup_contracts.dart';
import '../application/cloud_retry_coordinator.dart';
import '../domain/cloud_format.dart';

/// Real native WorkManager scheduling. Scheduling intent is durable before the
/// OS call; a failed enqueue leaves the durable intent for cold-start repair.
/// Work data carries only non-secret identifiers.
class AndroidCloudWorkScheduler implements CloudWorkScheduler {
  AndroidCloudWorkScheduler({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('planact/cloud-work');

  final MethodChannel _channel;

  Future<void> _invoke(String method, Map<String, Object> args) async {
    try {
      await _channel.invokeMethod<Object?>(method, args);
    } on MissingPluginException {
      throw const CloudBackupFailure(CloudFailure.incompatible);
    } on PlatformException catch (error) {
      throw CloudBackupFailure(switch (error.code) {
        'temporary' => CloudFailure.temporary,
        'invalidData' => CloudFailure.invalidData,
        _ => CloudFailure.incompatible,
      });
    }
  }

  @override
  Future<void> schedule({
    required int generation,
    required CloudSchedule schedule,
    required bool unmeteredOnly,
  }) async {
    if (generation < 0) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    await _invoke('schedule', {
      'generation': generation,
      'schedule': schedule.name,
      'unmeteredOnly': unmeteredOnly,
    });
  }

  @override
  Future<void> enqueueNow({
    required int generation,
    required bool unmeteredOnly,
  }) async {
    if (generation < 0) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    await _invoke('enqueueNow', {
      'generation': generation,
      'unmeteredOnly': unmeteredOnly,
    });
  }

  @override
  Future<void> cancelAll() => _invoke('cancelAll', const {});
}

/// Durable retry intent precedes native enqueueing; a failure here leaves the
/// saved intent for the next reconcile after restart.
class AndroidCloudRetryEnqueuer implements CloudRetryScheduler {
  const AndroidCloudRetryEnqueuer({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('planact/cloud-work');

  final MethodChannel _channel;

  @override
  Future<void> enqueueRetry(CloudPendingRetry retry) async {
    try {
      cloudId(retry.backupId);
    } on CloudFormatException {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    if (retry.attempt < 1) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    try {
      await _channel.invokeMethod<Object?>('enqueueRetry', {
        'backupId': retry.backupId,
        'generation': retry.generation,
        'attempt': retry.attempt,
        'dueAtMillis': retry.dueAt.millisecondsSinceEpoch,
        'unmeteredOnly': retry.unmeteredOnly,
      });
    } on MissingPluginException {
      throw const CloudBackupFailure(CloudFailure.incompatible);
    } on PlatformException {
      throw const CloudBackupFailure(CloudFailure.temporary);
    }
  }
}
