import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/services.dart';

import '../application/cloud_backup_contracts.dart';
import '../domain/cloud_format.dart';

/// Foreground-only bridge. OAuth credentials and private paths stay native.
class AndroidGoogleDriveProvider implements CloudBackupProvider {
  AndroidGoogleDriveProvider({
    MethodChannel? channel,
    required this.attestPersonalAccount,
    this.existingAccountRef,
  }) : _channel = channel ?? const MethodChannel('planact/cloud-google-drive');

  final MethodChannel _channel;
  final Future<bool> Function() attestPersonalAccount;
  final String? Function()? existingAccountRef;
  final _downloadDigests = <String, String>{};
  static const _chunkSize = 65536;
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  @override
  CloudProvider get provider => CloudProvider.googleDrive;

  Future<Object?> _invoke(String method, Map<String, Object> args) async {
    try {
      return await _channel.invokeMethod<Object?>(method, args);
    } on MissingPluginException {
      throw const CloudBackupFailure(CloudFailure.incompatible);
    } on PlatformException catch (error) {
      throw CloudBackupFailure(switch (error.code) {
        'cancelled' => CloudFailure.cancelled,
        'temporary' => CloudFailure.temporary,
        'rateLimited' => CloudFailure.rateLimited,
        'quota' => CloudFailure.quota,
        'deviceLocked' => CloudFailure.deviceLocked,
        'stale' => CloudFailure.stale,
        'incompatible' => CloudFailure.incompatible,
        'invalidData' => CloudFailure.invalidData,
        _ => CloudFailure.authorization,
      });
    }
  }

  Never _invalid() => throw const CloudBackupFailure(CloudFailure.invalidData);

  Map<Object?, Object?> _map(Object? value, Set<String> keys) {
    if (value is! Map || value.keys.any((key) => !keys.contains(key))) {
      _invalid();
    }
    return value;
  }

  String _text(Object? value) {
    if (value is! String || value.isEmpty || value.length > 4096) _invalid();
    return value;
  }

  String _reference(Object? value) {
    final text = _text(value);
    if (!_uuid.hasMatch(text)) _invalid();
    return text;
  }

  Map<String, Object> _account(CloudAccount account) {
    if (account.provider != provider) _invalid();
    return {'accountRef': _reference(account.accountRef)};
  }

  CloudRemoteObject _object(Object? value) {
    final map = _map(value, {'objectId', 'backupId', 'collectionId', 'bytes'});
    final length = map['bytes'];
    if (length is! int || length <= 0 || length > cloudWireLimit) _invalid();
    return CloudRemoteObject(
      objectId: _text(map['objectId']),
      backupId: _text(map['backupId']),
      collectionId: _text(map['collectionId']),
      bytes: length,
    );
  }

  void _sameObject(CloudRemoteObject actual, CloudRemoteObject expected) {
    if (actual.objectId != expected.objectId ||
        actual.backupId != expected.backupId ||
        actual.collectionId != expected.collectionId ||
        actual.bytes != expected.bytes) {
      _invalid();
    }
  }

  @override
  Future<CloudAccount?> connectPersonalAccount() async {
    if (!await attestPersonalAccount()) return null;
    final previous = existingAccountRef?.call();
    try {
      final value = _map(
        await _invoke('connect', {
          'personalAccountAttested': true,
          if (previous != null) 'accountRef': _reference(previous),
        }),
        {'accountRef'},
      );
      final reference = _reference(value['accountRef']);
      if (previous != null && previous != reference) _invalid();
      return CloudAccount(provider, reference);
    } on CloudBackupFailure catch (failure) {
      if (failure.kind == CloudFailure.cancelled) return null;
      rethrow;
    }
  }

  @override
  Future<void> disconnect(CloudAccount account) async {
    await _invoke('disconnect', _account(account));
    _downloadDigests.clear();
  }

  @override
  Future<CloudRemotePage> list(CloudAccount account, {String? pageRef}) async {
    final map = _map(
      await _invoke('list', {
        ..._account(account),
        if (pageRef != null) 'pageRef': _text(pageRef),
      }),
      {'objects', 'nextPageRef'},
    );
    final objects = map['objects'];
    if (objects is! List || objects.length > 1000) _invalid();
    final next = map['nextPageRef'];
    return CloudRemotePage(
      objects.map(_object).toList(growable: false),
      next == null ? null : _text(next),
    );
  }

  Future<String> _stage(
    CloudAccount account,
    String method,
    Map<String, Object> args,
  ) async {
    final result = _map(
      await _invoke(method, {..._account(account), ...args}),
      {'stagedRef'},
    );
    return _reference(result['stagedRef']);
  }

  Future<void> _deleteStage(CloudAccount account, String reference) async {
    await _invoke('stageDelete', {
      ..._account(account),
      'stagedRef': reference,
    });
  }

  @override
  Future<CloudRemoteObject> upload(
    CloudAccount account, {
    required String operationId,
    required CloudHeader header,
    required int length,
    required Stream<List<int>> bytes,
    required String owner,
    required int configGeneration,
    String? secureSessionRef,
  }) async {
    if (length <= 0 ||
        length > cloudWireLimit ||
        secureSessionRef != null ||
        configGeneration < 0) {
      _invalid();
    }
    final reference = await _stage(account, 'stageCreate', {});
    var failed = false;
    try {
      final digest = _DigestSink();
      final hashing = crypto.sha256.startChunkedConversion(digest);
      var offset = 0;
      await for (final chunk in bytes) {
        if (offset + chunk.length > length ||
            chunk.any((byte) => byte < 0 || byte > 255)) {
          _invalid();
        }
        for (var start = 0; start < chunk.length; start += _chunkSize) {
          final end = start + _chunkSize < chunk.length
              ? start + _chunkSize
              : chunk.length;
          final part = Uint8List.fromList(chunk.sublist(start, end));
          await _invoke('stageAppend', {
            ..._account(account),
            'stagedRef': reference,
            'offset': offset,
            'bytes': part,
          });
          hashing.add(part);
          offset += part.length;
        }
      }
      if (offset != length) _invalid();
      hashing.close();
      final object = _object(
        await _invoke('upload', {
          ..._account(account),
          'stagedRef': reference,
          'operationId': _text(operationId),
          'backupId': header.backupId,
          'collectionId': header.collectionId,
          'length': length,
          'sha256': digest.value.toString(),
          'owner': _text(owner),
          'configGeneration': configGeneration,
        }),
      );
      if (object.backupId != header.backupId ||
          object.collectionId != header.collectionId ||
          object.bytes != length) {
        _invalid();
      }
      return object;
    } catch (_) {
      failed = true;
      rethrow;
    } finally {
      try {
        await _deleteStage(account, reference);
      } catch (_) {
        // Preserve the primary failure; successful transfer cleanup errors surface.
        if (!failed) rethrow;
      }
    }
  }

  String _digestKey(CloudAccount account, CloudRemoteObject object) =>
      '${account.accountRef}/${object.objectId}/${object.backupId}/${object.collectionId}/${object.bytes}';

  @override
  Stream<List<int>> download(
    CloudAccount account,
    CloudRemoteObject object,
  ) async* {
    if (object.bytes <= 0 || object.bytes > cloudWireLimit) _invalid();
    final key = _digestKey(account, object);
    _downloadDigests.remove(key);
    final reference = await _stage(account, 'download', {
      'objectId': _text(object.objectId),
    });
    var failed = false;
    try {
      final digest = _DigestSink();
      final hashing = crypto.sha256.startChunkedConversion(digest);
      var offset = 0;
      while (true) {
        final chunk = await _invoke('stageRead', {
          ..._account(account),
          'stagedRef': reference,
          'offset': offset,
        });
        if (chunk is! Uint8List ||
            chunk.length > _chunkSize ||
            offset + chunk.length > object.bytes) {
          _invalid();
        }
        if (chunk.isEmpty) {
          if (offset != object.bytes) _invalid();
          hashing.close();
          _downloadDigests[key] = digest.value.toString();
          break;
        }
        hashing.add(chunk);
        offset += chunk.length;
        yield chunk;
      }
    } catch (_) {
      failed = true;
      rethrow;
    } finally {
      try {
        await _deleteStage(account, reference);
      } catch (_) {
        if (!failed) rethrow;
      }
    }
  }

  @override
  Future<void> publishCompletion(
    CloudAccount account,
    CloudRemoteObject object, {
    required String owner,
    required int configGeneration,
    required String backupId,
  }) async {
    // Bind native publication to the exact full download verified by the caller.
    final digest = _downloadDigests.remove(_digestKey(account, object));
    if (digest == null || configGeneration < 0) _invalid();
    final published = _object(
      await _invoke('publish', {
        ..._account(account),
        'objectId': _text(object.objectId),
        'length': object.bytes,
        'sha256': digest,
        'owner': _text(owner),
        'configGeneration': configGeneration,
        'backupId': _text(backupId),
      }),
    );
    _sameObject(published, object);
  }

  @override
  Future<void> deleteRetainedObject(
    CloudAccount account,
    CloudRemoteObject object, {
    required String owner,
    required int configGeneration,
    required String backupId,
  }) async {
    if (configGeneration < 0) _invalid();
    await _invoke('delete', {
      ..._account(account),
      'objectId': _text(object.objectId),
      'collectionId': _text(object.collectionId),
      'owner': _text(owner),
      'configGeneration': configGeneration,
      // The triggering successful operation, not the retired candidate.
      'backupId': _text(backupId),
    });
  }
}

class _DigestSink implements Sink<crypto.Digest> {
  late crypto.Digest value;
  @override
  void add(crypto.Digest data) => value = data;
  @override
  void close() {}
}
