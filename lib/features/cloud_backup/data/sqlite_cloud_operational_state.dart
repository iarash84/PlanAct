import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto;
import 'package:sqlite3/sqlite3.dart';
import 'package:planact/core/database/database_admission.dart';

import '../application/cloud_backup_contracts.dart';
import '../domain/cloud_format.dart';
import '../application/cloud_operational_state.dart';
import '../application/cloud_retry_coordinator.dart';
import '../application/cloud_retention_coordinator.dart';

List<int> _newInstallationId() {
  final random = Random.secure();
  return List<int>.generate(16, (_) => random.nextInt(256));
}

/// Private operational DB only. Callers must supply a path outside the portable
/// personal DB and Android OS backup. Never silently recreate a rejected file.
class SqliteCloudOperationalState
    implements CloudOperationalState, CloudRetryState, CloudRetentionState {
  SqliteCloudOperationalState._(this._db, this.clock);
  final Database _db;
  final DateTime Function() clock;

  static Future<SqliteCloudOperationalState> openAndroidPrivate({
    required File personalDatabase,
    String? installationId,
    DateTime Function()? clock,
  }) async {
    final admission = DatabaseAdmission.production;
    if (admission == null) {
      throw const CloudBackupFailure(CloudFailure.incompatible);
    }
    return open(
      file: File(await admission.privateCloudPath()),
      personalDatabase: personalDatabase,
      installationId: installationId,
      clock: clock,
    );
  }

  static SqliteCloudOperationalState open({
    required File file,
    required File personalDatabase,
    String? installationId,
    DateTime Function()? clock,
  }) {
    if (installationId != null) cloudId(installationId);
    if (file.absolute.path.toLowerCase() ==
            personalDatabase.absolute.path.toLowerCase() ||
        (file.existsSync() &&
            personalDatabase.existsSync() &&
            FileSystemEntity.identicalSync(file.path, personalDatabase.path))) {
      throw const CloudBackupFailure(CloudFailure.corruptState);
    }
    final existed = file.existsSync();
    final db = sqlite3.open(file.path);
    try {
      db.execute('PRAGMA busy_timeout = 5000');
      db.execute('PRAGMA foreign_keys = ON');
      db.execute('PRAGMA synchronous = FULL');
      final store = SqliteCloudOperationalState._(
        db,
        clock ?? () => DateTime.now().toUtc(),
      );
      store._transaction(() {
        final version = db.select('PRAGMA user_version').single.values.single;
        if (!existed) {
          if (version != 0) {
            throw const CloudBackupFailure(CloudFailure.corruptState);
          }
          db.execute('''CREATE TABLE configuration (
            id INTEGER PRIMARY KEY CHECK(id=1), installation_id TEXT NOT NULL,
            generation INTEGER NOT NULL CHECK(generation>=0), enabled INTEGER NOT NULL CHECK(enabled IN(0,1)),
            unmetered INTEGER NOT NULL CHECK(unmetered IN(0,1)), schedule TEXT,
            provider TEXT, account_ref TEXT, collection_id TEXT, key_id TEXT,
            last_attempt INTEGER, last_success INTEGER)''');
          db.execute(
            'INSERT INTO configuration(id,installation_id,generation,enabled,unmetered) VALUES(1,?,0,0,1)',
            [installationId ?? cloudEncode(_newInstallationId())],
          );
          db.execute(
            'CREATE TABLE collections(collection_id TEXT PRIMARY KEY)',
          );
          db.execute(
            'CREATE TABLE accounts(provider TEXT PRIMARY KEY, account_ref TEXT NOT NULL)',
          );
          db.execute('''CREATE TABLE parameters(backup_id TEXT PRIMARY KEY,
            collection_id TEXT NOT NULL, key_id TEXT NOT NULL, salt TEXT NOT NULL,
            nonce TEXT NOT NULL, header BLOB NOT NULL,
            UNIQUE(key_id,salt), UNIQUE(key_id,nonce))''');
          db.execute(
            '''CREATE TABLE operations(backup_id TEXT PRIMARY KEY REFERENCES parameters(backup_id),
            generation INTEGER NOT NULL, owner TEXT NOT NULL, lease_until INTEGER NOT NULL,
            started_at INTEGER NOT NULL, stage TEXT NOT NULL,
            wire_bytes INTEGER, sha256 TEXT, staged_file_ref TEXT, remote_object_id TEXT)''',
          );
          db.execute(
            '''CREATE TABLE remote_cache(object_id TEXT NOT NULL,
            provider TEXT NOT NULL, account_ref TEXT NOT NULL, collection_id TEXT NOT NULL,
            backup_id TEXT NOT NULL, wire_bytes INTEGER NOT NULL,
            observed_at INTEGER NOT NULL, PRIMARY KEY(provider,account_ref,object_id))''',
          );
          db.execute('PRAGMA user_version = 1');
        } else if (version != 1 && version != 2) {
          throw const CloudBackupFailure(CloudFailure.corruptState);
        }
        if (!existed || version == 1) {
          db.execute('''CREATE TABLE retries(
            backup_id TEXT PRIMARY KEY REFERENCES operations(backup_id),
            attempt INTEGER NOT NULL CHECK(attempt>0),
            due_at INTEGER NOT NULL)''');
          db.execute('PRAGMA user_version = 2');
        }
        db.select('SELECT backup_id,attempt,due_at FROM retries LIMIT 0');
        if (db.select('PRAGMA quick_check').single.values.single != 'ok') {
          throw const CloudBackupFailure(CloudFailure.corruptState);
        }
        // Force required-table/column checks before admitting a runtime.
        db.select('SELECT * FROM parameters LIMIT 0');
        db.select('SELECT * FROM operations LIMIT 0');
        db.select('SELECT * FROM remote_cache LIMIT 0');
        db.select('SELECT * FROM collections LIMIT 0');
        store.connectedAccounts();
        final config = store.readConfiguration();
        if (installationId != null && config.installationId != installationId) {
          throw const CloudBackupFailure(CloudFailure.corruptState);
        }
      });
      return store;
    } catch (_) {
      db.close();
      throw const CloudBackupFailure(CloudFailure.corruptState);
    }
  }

  @override
  int retryCount(String backupId) {
    final rows = _db.select('SELECT attempt FROM retries WHERE backup_id=?', [
      backupId,
    ]);
    return rows.isEmpty ? 0 : rows.single['attempt'] as int;
  }

  @override
  CloudPendingRetry? pendingRetry(String backupId, DateTime now) {
    final config = readConfiguration();
    final op = operation(backupId);
    if (!config.enabled ||
        op == null ||
        op.generation != config.generation ||
        (op.stage != 'prepared' && op.stage != 'verified') ||
        now.isBefore(op.startedAt) ||
        !now.isBefore(op.startedAt.add(cloudOperationLifetime))) {
      return null;
    }
    final rows = _db.select(
      'SELECT attempt,due_at FROM retries WHERE backup_id=?',
      [backupId],
    );
    if (rows.isEmpty) return null;
    return CloudPendingRetry(
      backupId: backupId,
      generation: op.generation,
      attempt: rows.single['attempt'] as int,
      dueAt: DateTime.fromMillisecondsSinceEpoch(
        rows.single['due_at'] as int,
        isUtc: true,
      ),
      unmeteredOnly: config.unmeteredOnly,
    );
  }

  @override
  void saveRetry({
    required String backupId,
    required int generation,
    required String owner,
    required int expectedRetries,
    required DateTime now,
    required DateTime dueAt,
  }) => _transaction(() {
    final op = _owned(backupId, generation, owner, now);
    final pending = pendingRetry(backupId, now);
    if ((pending != null && now.isBefore(pending.dueAt)) ||
        (op.stage != 'prepared' && op.stage != 'verified') ||
        retryCount(backupId) != expectedRetries ||
        expectedRetries < 0 ||
        !dueAt.isAfter(now) ||
        dueAt.difference(now) > const Duration(hours: 6) ||
        !dueAt.isBefore(op.startedAt.add(cloudOperationLifetime))) {
      _stale();
    }
    _db.execute(
      'INSERT INTO retries VALUES(?,?,?) ON CONFLICT(backup_id) DO UPDATE SET attempt=excluded.attempt,due_at=excluded.due_at',
      [backupId, expectedRetries + 1, _time(dueAt)],
    );
  });

  void close() => _db.close();

  /// This foreground-only host cannot cancel or admit scheduled native work.
  /// Refuse stores that have ever configured sending until that bridge exists.
  void requireUnscheduledForegroundStore() {
    final config = readConfiguration();
    if (config.enabled ||
        config.schedule != null ||
        config.keyId != null ||
        config.collectionId != null ||
        _db.select('SELECT 1 FROM operations LIMIT 1').isNotEmpty) {
      throw const CloudBackupFailure(CloudFailure.incompatible);
    }
  }

  T _transaction<T>(T Function() action) {
    _db.execute('BEGIN IMMEDIATE');
    try {
      final result = action();
      _db.execute('COMMIT');
      return result;
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  Never _stale() => throw const CloudBackupFailure(CloudFailure.stale);
  void _generation(int expected) {
    if (readConfiguration().generation != expected) _stale();
  }

  void _reference(String value) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(value)) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
  }

  int _time(DateTime time) {
    if (!time.isUtc) throw const CloudBackupFailure(CloudFailure.invalidData);
    return time.millisecondsSinceEpoch;
  }

  @override
  CloudConfiguration readConfiguration() {
    final row = _db.select('SELECT * FROM configuration WHERE id=1').single;
    final schedule = row['schedule'] as String?;
    final provider = row['provider'] as String?;
    final config = CloudConfiguration(
      generation: row['generation'] as int,
      installationId: row['installation_id'] as String,
      enabled: row['enabled'] == 1,
      unmeteredOnly: row['unmetered'] == 1,
      schedule: schedule == null ? null : CloudSchedule.values.byName(schedule),
      provider: provider == null ? null : CloudProvider.values.byName(provider),
      accountRef: row['account_ref'] as String?,
      collectionId: row['collection_id'] as String?,
      keyId: row['key_id'] as String?,
      lastAttempt: row['last_attempt'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              row['last_attempt'] as int,
              isUtc: true,
            ),
      lastSuccess: row['last_success'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              row['last_success'] as int,
              isUtc: true,
            ),
    );
    cloudId(config.installationId);
    if (config.generation < 0 ||
        ![0, 1].contains(row['enabled']) ||
        ![0, 1].contains(row['unmetered'])) {
      throw const CloudBackupFailure(CloudFailure.corruptState);
    }
    if (config.keyId != null) cloudId(config.keyId!);
    if (config.collectionId != null) cloudId(config.collectionId!);
    if (config.accountRef != null) _reference(config.accountRef!);
    if (config.enabled &&
        (config.schedule == null ||
            config.provider == null ||
            config.accountRef == null ||
            config.collectionId == null ||
            config.keyId == null)) {
      throw const CloudBackupFailure(CloudFailure.corruptState);
    }
    if (config.enabled &&
        !connectedAccounts().any(
          (a) =>
              a.provider == config.provider &&
              a.accountRef == config.accountRef,
        )) {
      throw const CloudBackupFailure(CloudFailure.corruptState);
    }
    return config;
  }

  @override
  List<CloudAccount> connectedAccounts() => _db
      .select('SELECT * FROM accounts')
      .map(
        (r) => CloudAccount(
          CloudProvider.values.byName(r['provider'] as String),
          r['account_ref'] as String,
        ),
      )
      .toList();

  @override
  List<CloudRemoteObject> cachedObjects(CloudAccount account) => _db
      .select('SELECT * FROM remote_cache WHERE provider=? AND account_ref=?', [
        account.provider.name,
        account.accountRef,
      ])
      .map(
        (r) => CloudRemoteObject(
          objectId: r['object_id'] as String,
          backupId: r['backup_id'] as String,
          collectionId: r['collection_id'] as String,
          bytes: r['wire_bytes'] as int,
        ),
      )
      .toList();

  @override
  void cacheObjects(
    CloudAccount account,
    List<CloudRemoteObject> objects, {
    required int expectedGeneration,
    required DateTime observedAt,
  }) => _transaction(() {
    _generation(expectedGeneration);
    if (!connectedAccounts().any(
      (a) =>
          a.provider == account.provider && a.accountRef == account.accountRef,
    )) {
      _stale();
    }
    _db.execute('DELETE FROM remote_cache WHERE provider=? AND account_ref=?', [
      account.provider.name,
      account.accountRef,
    ]);
    for (final object in objects) {
      cloudId(object.backupId);
      cloudId(object.collectionId);
      if (object.bytes <= 0 ||
          object.bytes > cloudWireLimit ||
          object.objectId.isEmpty) {
        _stale();
      }
      _db.execute('INSERT OR REPLACE INTO remote_cache VALUES(?,?,?,?,?,?,?)', [
        object.objectId,
        account.provider.name,
        account.accountRef,
        object.collectionId,
        object.backupId,
        object.bytes,
        _time(observedAt),
      ]);
    }
  });

  void _pause() {
    _db.execute(
      'UPDATE configuration SET generation=generation+1, enabled=0, schedule=NULL',
    );
    _db.execute(
      "UPDATE operations SET stage='invalidated' WHERE stage!='completed'",
    );
  }

  @override
  void connect(CloudAccount account, {required int expectedGeneration}) =>
      _transaction(() {
        _generation(expectedGeneration);
        _reference(account.accountRef);
        final previous = _db.select(
          'SELECT account_ref FROM accounts WHERE provider=?',
          [account.provider.name],
        );
        if (previous.isNotEmpty &&
            previous.single['account_ref'] == account.accountRef) {
          return;
        }
        final configuration = readConfiguration();
        if (configuration.provider == account.provider &&
            configuration.accountRef != account.accountRef) {
          _pause();
        }
        _db.execute('INSERT OR REPLACE INTO accounts VALUES(?,?)', [
          account.provider.name,
          account.accountRef,
        ]);
      });
  @override
  void disconnect(CloudProvider provider, {required int expectedGeneration}) =>
      _transaction(() {
        _generation(expectedGeneration);
        if (readConfiguration().provider == provider) _pause();
        _db.execute('DELETE FROM accounts WHERE provider=?', [provider.name]);
      });
  @override
  void activate({
    required int expectedGeneration,
    required CloudAccount account,
    required String collectionId,
    required String keyId,
    required CloudSchedule schedule,
    required bool unmeteredOnly,
    required bool separateStorageAcknowledged,
    required bool secureDeviceLock,
  }) => _transaction(() {
    _generation(expectedGeneration);
    cloudId(collectionId);
    cloudId(keyId);
    if (!separateStorageAcknowledged ||
        !secureDeviceLock ||
        !connectedAccounts().any(
          (a) =>
              a.provider == account.provider &&
              a.accountRef == account.accountRef,
        )) {
      _stale();
    }
    if (_db.select('SELECT 1 FROM collections WHERE collection_id=?', [
          collectionId,
        ]).isNotEmpty ||
        readConfiguration().collectionId == collectionId) {
      _stale();
    }
    _pause();
    _db.execute('INSERT INTO collections VALUES(?)', [collectionId]);
    _db.execute(
      '''UPDATE configuration SET enabled=1, schedule=?, unmetered=?,
      provider=?, account_ref=?, collection_id=?, key_id=?''',
      [
        schedule.name,
        unmeteredOnly ? 1 : 0,
        account.provider.name,
        account.accountRef,
        collectionId,
        keyId,
      ],
    );
  });
  @override
  void pause({required int expectedGeneration}) => _transaction(() {
    _generation(expectedGeneration);
    _pause();
  });
  @override
  void invalidateAfterRestore({required int expectedGeneration}) =>
      pause(expectedGeneration: expectedGeneration);

  @override
  Future<void> reserve(CloudHeader header) async => _transaction(() {
    final config = readConfiguration();
    if (!config.enabled ||
        config.collectionId != header.collectionId ||
        config.keyId != header.keyId) {
      _stale();
    }
    try {
      _db.execute('INSERT INTO parameters VALUES(?,?,?,?,?,?)', [
        header.backupId,
        header.collectionId,
        header.keyId,
        header.salt,
        header.nonce,
        header.encode(),
      ]);
    } on SqliteException {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
  });
  @override
  List<CloudOperation> completedOperations({
    required int generation,
    required CloudAccount account,
    required String collectionId,
  }) => _transaction(() {
    final config = readConfiguration();
    if (!config.enabled ||
        config.generation != generation ||
        config.provider != account.provider ||
        config.accountRef != account.accountRef ||
        config.collectionId != collectionId) {
      _stale();
    }
    // Collection IDs are never reused; generation binds these operations to
    // this installation's destination without trusting the remote cache.
    final rows = _db.select(
      '''SELECT o.backup_id FROM operations o JOIN parameters p USING(backup_id)
      WHERE o.stage='completed' AND o.generation=? AND p.collection_id=?''',
      [generation, collectionId],
    );
    return List<CloudOperation>.unmodifiable(
      rows.map((row) {
        final op = operation(row['backup_id'] as String)!;
        final header = CloudHeader.decode(op.header);
        if (header.backupId != op.backupId ||
            header.collectionId != collectionId ||
            header.keyId != config.keyId ||
            op.remoteObjectId == null ||
            op.remoteObjectId!.isEmpty ||
            op.wireBytes == null ||
            op.wireBytes! <= 0 ||
            op.wireBytes! > cloudWireLimit ||
            op.sha256 == null ||
            !RegExp(r'^[0-9a-f]{64}$').hasMatch(op.sha256!)) {
          throw const CloudBackupFailure(CloudFailure.corruptState);
        }
        return op;
      }),
    );
  });

  @override
  CloudOperation? operation(String backupId) {
    final rows = _db.select(
      '''SELECT o.*, p.header FROM operations o
      JOIN parameters p USING(backup_id) WHERE backup_id=?''',
      [backupId],
    );
    if (rows.isEmpty) return null;
    final r = rows.single;
    return CloudOperation(
      backupId: backupId,
      generation: r['generation'] as int,
      owner: r['owner'] as String,
      leaseUntil: DateTime.fromMillisecondsSinceEpoch(
        r['lease_until'] as int,
        isUtc: true,
      ),
      startedAt: DateTime.fromMillisecondsSinceEpoch(
        r['started_at'] as int,
        isUtc: true,
      ),
      header: List<int>.unmodifiable(r['header'] as List<int>),
      stage: r['stage'] as String,
      wireBytes: r['wire_bytes'] as int?,
      sha256: r['sha256'] as String?,
      stagedFileRef: r['staged_file_ref'] as String?,
      remoteObjectId: r['remote_object_id'] as String?,
    );
  }

  @override
  CloudOperation begin({
    required String backupId,
    required int expectedGeneration,
    required String owner,
    required DateTime now,
  }) => _transaction(() {
    _generation(expectedGeneration);
    _reference(owner);
    final config = readConfiguration();
    final rows = _db.select('SELECT * FROM parameters WHERE backup_id=?', [
      backupId,
    ]);
    if (!config.enabled ||
        rows.isEmpty ||
        rows.single['collection_id'] != config.collectionId ||
        rows.single['key_id'] != config.keyId ||
        _db
            .select(
              "SELECT 1 FROM operations WHERE stage NOT IN ('completed','invalidated')",
            )
            .isNotEmpty) {
      _stale();
    }
    _db.execute(
      "INSERT INTO operations(backup_id,generation,owner,lease_until,started_at,stage) VALUES(?,?,?,?,?,'reserved')",
      [
        backupId,
        expectedGeneration,
        owner,
        _time(now.add(cloudLeaseDuration)),
        _time(now),
      ],
    );
    _db.execute('UPDATE configuration SET last_attempt=?', [_time(now)]);
    return operation(backupId)!;
  });
  CloudOperation _owned(String id, int generation, String owner, DateTime now) {
    _generation(generation);
    final op = operation(id);
    if (!readConfiguration().enabled ||
        op == null ||
        op.generation != generation ||
        op.owner != owner ||
        !now.isBefore(op.leaseUntil) ||
        now.isBefore(op.startedAt) ||
        !now.isBefore(op.startedAt.add(cloudOperationLifetime)) ||
        op.stage == 'invalidated' ||
        op.stage == 'completed') {
      _stale();
    }
    return op;
  }

  @override
  void heartbeat({
    required String backupId,
    required int generation,
    required String owner,
    required DateTime now,
  }) => _transaction(() {
    _owned(backupId, generation, owner, now);
    _db.execute('UPDATE operations SET lease_until=? WHERE backup_id=?', [
      _time(now.add(cloudLeaseDuration)),
      backupId,
    ]);
  });
  @override
  void takeOverAfterNativeAdmission({
    required String backupId,
    required int generation,
    required String previousOwner,
    required String newOwner,
    required DateTime now,
  }) => _transaction(() {
    _generation(generation);
    _reference(newOwner);
    final op = operation(backupId);
    if (!readConfiguration().enabled ||
        op == null ||
        op.generation != generation ||
        op.owner != previousOwner ||
        now.isBefore(op.leaseUntil) ||
        !now.isBefore(op.startedAt.add(cloudOperationLifetime)) ||
        op.stage == 'completed' ||
        op.stage == 'invalidated') {
      _stale();
    }
    _db.execute(
      'UPDATE operations SET owner=?, lease_until=? WHERE backup_id=?',
      [newOwner, _time(now.add(cloudLeaseDuration)), backupId],
    );
  });
  @override
  void markPrepared({
    required String backupId,
    required int generation,
    required String owner,
    required DateTime now,
    required int wireBytes,
    required String sha256,
    required String stagedFileRef,
  }) => _transaction(() {
    final op = _owned(backupId, generation, owner, now);
    _reference(stagedFileRef);
    if (op.stage != 'reserved' ||
        wireBytes <= 0 ||
        wireBytes > cloudWireLimit ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256)) {
      _stale();
    }
    _db.execute(
      "UPDATE operations SET stage='prepared',wire_bytes=?,sha256=?,staged_file_ref=? WHERE backup_id=?",
      [wireBytes, sha256, stagedFileRef, backupId],
    );
  });
  @override
  Future<void> verifyRemoteBytes({
    required String backupId,
    required int generation,
    required String owner,
    required DateTime now,
    required String remoteObjectId,
    required Stream<List<int>> bytes,
  }) async {
    final op = _owned(backupId, generation, owner, now);
    if (op.stage != 'prepared') _stale();
    var length = 0;
    final digest = await crypto.sha256
        .bind(
          bytes.map((chunk) {
            length += chunk.length;
            if (length > op.wireBytes!) {
              throw const CloudBackupFailure(CloudFailure.invalidData);
            }
            return chunk;
          }),
        )
        .single;
    if (length != op.wireBytes || digest.toString() != op.sha256) {
      throw const CloudBackupFailure(CloudFailure.invalidData);
    }
    _transaction(() {
      final current = _owned(backupId, generation, owner, clock());
      if (current.stage != 'prepared') _stale();
      _db.execute(
        "UPDATE operations SET stage='verified',remote_object_id=? WHERE backup_id=?",
        [remoteObjectId, backupId],
      );
    });
  }

  @override
  List<String> expireAfterNativeAdmission({
    required int expectedGeneration,
    required DateTime now,
  }) => _transaction(() {
    _generation(expectedGeneration);
    final expired = _db.select(
      "SELECT backup_id,staged_file_ref FROM operations WHERE stage NOT IN ('completed','invalidated') AND started_at<=?",
      [_time(now.subtract(cloudOperationLifetime))],
    );
    for (final row in expired) {
      _db.execute(
        "UPDATE operations SET stage='invalidated' WHERE backup_id=?",
        [row['backup_id']],
      );
    }
    return expired
        .map((r) => r['staged_file_ref'])
        .whereType<String>()
        .toList();
  });

  @override
  void markCompleted({
    required String backupId,
    required int generation,
    required String owner,
    required DateTime now,
  }) => _transaction(() {
    final op = _owned(backupId, generation, owner, now);
    if (op.stage != 'verified') _stale();
    _db.execute("UPDATE operations SET stage='completed' WHERE backup_id=?", [
      backupId,
    ]);
    _db.execute('UPDATE configuration SET last_success=?', [_time(now)]);
  });
}
