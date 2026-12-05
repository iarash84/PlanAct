import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_browser.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/data/sqlite_cloud_operational_state.dart';
import 'package:planact/features/cloud_backup/domain/cloud_format.dart';

String id(int value) => cloudEncode(Uint8List(16)..[0] = value);
CloudRemoteObject object(int value) => CloudRemoteObject(
  objectId: 'remote-$value',
  backupId: id(value),
  collectionId: id(90),
  bytes: 100,
);

class BrowserProvider implements CloudBackupProvider {
  @override
  CloudProvider get provider => CloudProvider.googleDrive;
  int calls = 0;
  late Future<CloudRemotePage> Function(String?) page;
  @override
  Future<CloudRemotePage> list(CloudAccount account, {String? pageRef}) {
    calls++;
    return page(pageRef);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory directory;
  late SqliteCloudOperationalState state;
  late BrowserProvider provider;
  late CloudBackupBrowser browser;
  bool foreground = true;
  const account = CloudAccount(CloudProvider.googleDrive, 'account');
  final time = DateTime.utc(2026, 12, 5);
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('cloud-browser-');
    state = SqliteCloudOperationalState.open(
      file: File('${directory.path}/cloud.sqlite'),
      personalDatabase: File('${directory.path}/personal.sqlite'),
      installationId: id(1),
    );
    state.connect(account, expectedGeneration: 0);
    state.cacheObjects(
      account,
      [object(9)],
      expectedGeneration: 0,
      observedAt: time,
    );
    provider = BrowserProvider();
    browser = CloudBackupBrowser(state: state, provider: provider);
    foreground = true;
  });
  tearDown(() async {
    state.close();
    await directory.delete(recursive: true);
  });
  Future<List<CloudRemoteObject>> refresh() => browser.refresh(
    account: account,
    expectedGeneration: 0,
    foregroundAuthorizationValid: () => foreground,
    now: () => time,
  );
  void oldCacheRetained() =>
      expect(state.cachedObjects(account).single.backupId, id(9));

  test('publishes only complete pagination without enabling sending', () async {
    provider.page = (page) async {
      if (page == null) {
        return CloudRemotePage([object(2)], 'second');
      }
      oldCacheRetained();
      return CloudRemotePage([object(3)], null);
    };
    expect((await refresh()).map((e) => e.backupId), [id(2), id(3)]);
    expect(state.cachedObjects(account), hasLength(2));
    expect(state.readConfiguration().enabled, isFalse);
  });

  void reopen() {
    state.close();
    state = SqliteCloudOperationalState.open(
      file: File('${directory.path}/cloud.sqlite'),
      personalDatabase: File('${directory.path}/personal.sqlite'),
      installationId: id(1),
    );
    browser = CloudBackupBrowser(state: state, provider: provider);
  }

  test(
    'empty complete listing durably removes deleted remote objects',
    () async {
      provider.page = (_) async => const CloudRemotePage([], null);
      expect(await refresh(), isEmpty);
      reopen();
      expect(state.cachedObjects(account), isEmpty);
      expect(state.readConfiguration().enabled, isFalse);
    },
  );

  test('cache replacement is isolated by provider and account', () async {
    const other = CloudAccount(CloudProvider.oneDrive, 'other-account');
    state.connect(other, expectedGeneration: 0);
    state.cacheObjects(
      other,
      [object(9)],
      expectedGeneration: 0,
      observedAt: time,
    );
    provider.page = (_) async => CloudRemotePage([object(2)], null);
    await refresh();
    reopen();
    expect(state.cachedObjects(account).single.backupId, id(2));
    expect(state.cachedObjects(other).single.backupId, id(9));
  });

  test('invalid later insert rolls back deletion and earlier inserts', () {
    expect(
      () => state.cacheObjects(
        account,
        [
          object(2),
          CloudRemoteObject(
            objectId: 'invalid',
            backupId: id(3),
            collectionId: id(90),
            bytes: 0,
          ),
        ],
        expectedGeneration: 0,
        observedAt: time,
      ),
      throwsA(isA<CloudBackupFailure>()),
    );
    reopen();
    oldCacheRetained();
  });

  test('later page error preserves previous complete cache', () async {
    provider.page = (page) async {
      if (page == null) return CloudRemotePage([object(2)], 'second');
      throw const CloudBackupFailure(CloudFailure.temporary);
    };
    await expectLater(refresh(), throwsA(isA<CloudBackupFailure>()));
    oldCacheRetained();
  });

  test('cyclic cursor and duplicate objects are rejected', () async {
    provider.page = (_) async => CloudRemotePage([], 'cycle');
    await expectLater(refresh(), throwsA(isA<CloudBackupFailure>()));
    expect(provider.calls, 2);
    oldCacheRetained();
    provider.page = (_) async => CloudRemotePage([object(2), object(2)], null);
    await expectLater(refresh(), throwsA(isA<CloudBackupFailure>()));
    oldCacheRetained();
  });

  test('malformed metadata never replaces cache', () async {
    provider.page = (_) async => const CloudRemotePage([
      CloudRemoteObject(
        objectId: 'remote',
        backupId: 'bad',
        collectionId: 'bad',
        bytes: 1,
      ),
    ], null);
    await expectLater(refresh(), throwsA(isA<CloudBackupFailure>()));
    oldCacheRetained();
  });

  test('foreground loss or generation change rejects late response', () async {
    provider.page = (_) async {
      foreground = false;
      return CloudRemotePage([object(2)], null);
    };
    await expectLater(refresh(), throwsA(isA<CloudBackupFailure>()));
    oldCacheRetained();
    foreground = true;
    provider.page = (_) async {
      state.pause(expectedGeneration: 0);
      return CloudRemotePage([object(2)], null);
    };
    await expectLater(refresh(), throwsA(isA<CloudBackupFailure>()));
    oldCacheRetained();
  });

  test('page budget fails rather than publishing a truncated list', () async {
    provider.page = (_) async => CloudRemotePage([], 'page-${provider.calls}');
    await expectLater(refresh(), throwsA(isA<CloudBackupFailure>()));
    expect(provider.calls, CloudBackupBrowser.maxPages);
    oldCacheRetained();
  });
}
