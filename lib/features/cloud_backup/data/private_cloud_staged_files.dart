import 'dart:io';
import 'dart:typed_data';

import '../application/cloud_backup_contracts.dart';
import '../application/cloud_backup_preparation.dart';
import '../domain/cloud_format.dart';

/// The supplied directory must be credential-encrypted application-private
/// storage, outside the portable database. Native job admission owns mutations.
class PrivateCloudStagedFiles implements CloudPreparationFiles {
  PrivateCloudStagedFiles(this.directory);

  final Directory directory;
  static final _reference = RegExp(r'^cloud_stage_[A-Za-z0-9_-]{1,128}$');

  Future<String> _root() async {
    if (await FileSystemEntity.type(directory.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const CloudBackupFailure(CloudFailure.corruptState);
    }
    final resolved = await directory.resolveSymbolicLinks();
    if (directory.absolute.uri.normalizePath() !=
        Directory(resolved).uri.normalizePath()) {
      throw const CloudBackupFailure(CloudFailure.corruptState);
    }
    return resolved;
  }

  Future<File> _file(String reference) async {
    if (!_reference.hasMatch(reference)) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    final root = await _root();
    final child = Directory.fromUri(Directory(root).uri.resolve('$reference/'));
    if (await FileSystemEntity.type(child.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        Directory(await child.resolveSymbolicLinks()).uri.normalizePath() !=
            child.uri.normalizePath()) {
      throw const CloudBackupFailure(CloudFailure.corruptState);
    }
    final file = File.fromUri(child.uri.resolve('payload.pacb'));
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const CloudBackupFailure(CloudFailure.corruptState);
    }
    return file;
  }

  @override
  Future<String> writeEncrypted(Uint8List wire) async {
    if (wire.isEmpty || wire.length > cloudWireLimit) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    final root = await _root();
    // createTemp atomically claims a new private directory; retries can never
    // overwrite an earlier operation, even when two producers race.
    final child = await Directory(root).createTemp('cloud_stage_');
    final reference = child.uri.pathSegments
        .where((part) => part.isNotEmpty)
        .last;
    try {
      if (!_reference.hasMatch(reference)) {
        throw const CloudBackupFailure(CloudFailure.corruptState);
      }
      await File.fromUri(child.uri.resolve('payload.pacb'))
          .writeAsBytes(wire, flush: true);
      return reference;
    } catch (_) {
      await child.delete(recursive: true);
      rethrow;
    }
  }

  @override
  Stream<List<int>> read(String reference) async* {
    final file = await _file(reference);
    final length = await file.length();
    if (length <= 0 || length > cloudWireLimit) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    var count = 0;
    await for (final chunk in file.openRead()) {
      count += chunk.length;
      if (count > length) {
        throw const CloudBackupFailure(CloudFailure.invalidData);
      }
      yield chunk;
    }
    if (count != length) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
  }

  @override
  Future<void> delete(String reference) async {
    final file = await _file(reference);
    await file.delete();
    // Nonrecursive: unrelated files are never removed by staging cleanup.
    await file.parent.delete();
  }
}
