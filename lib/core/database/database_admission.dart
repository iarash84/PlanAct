import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Android OS-file-lock capability. A lease covers the entire connection
/// lifetime, including reads not routed through CommandGate. No lease stealing.
final class DatabaseAdmission {
  DatabaseAdmission({MethodChannel? channel})
    : channel = channel ?? const MethodChannel('planact/database-admission');

  final MethodChannel channel;
  static final Object _scope = Object();
  static DatabaseLease? get current => Zone.current[_scope] as DatabaseLease?;
  static String? get parentToken => current?.token;

  Future<DatabaseLease> acquire(
    String path, {
    bool exclusive = false,
    bool recovery = false,
  }) async {
    final parent = current;
    final result = await channel.invokeMapMethod<String, dynamic>('acquire', {
      'path': path,
      'exclusive': exclusive,
      'recovery': recovery,
      'parent': parent?.token,
    });
    if (result == null ||
        result['token'] is! String ||
        result['generation'] is! int) {
      throw StateError('Invalid native database admission');
    }
    return DatabaseLease._(
      this,
      result['token'] as String,
      result['generation'] as int,
    );
  }

  /// Non-Android manual backup behavior is unchanged. Android never falls back
  /// on MissingPluginException or a process-local mutex.
  static DatabaseAdmission? get production =>
      Platform.isAndroid ? DatabaseAdmission() : null;

  Future<String> privateCloudPath() async =>
      (await channel.invokeMethod<String>('privateCloudPath'))!;
}

final class DatabaseLease {
  DatabaseLease._(this.admission, this.token, this.generation);
  final DatabaseAdmission admission;
  final String token;
  final int generation;
  bool _released = false;

  Future<T> run<T>(Future<T> Function() action) {
    if (_released) throw StateError('Released database admission');
    return runZoned(action, zoneValues: {DatabaseAdmission._scope: this});
  }

  Future<int> beginReplacement() async {
    if (_released) throw StateError('Released database admission');
    return (await admission.channel.invokeMethod<int>('beginReplacement', {
      'token': token,
    }))!;
  }

  Future<void> commitReplacement() => admission.channel.invokeMethod<void>(
    'commitReplacement',
    {'token': token},
  );

  Future<void> release() async {
    if (_released) return;
    await admission.channel.invokeMethod<void>('release', {'token': token});
    _released = true;
  }
}
