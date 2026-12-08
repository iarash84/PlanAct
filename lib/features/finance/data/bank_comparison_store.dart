import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:planact/core/database/app_database.dart';
import 'package:planact/core/errors/app_error.dart';
import 'package:planact/core/localization/persian_copy.g.dart';
import 'package:planact/features/finance/data/bank_comparison_metadata.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/domain/bank_comparison_period.dart';

class BankComparisonStore {
  BankComparisonStore(this.database);
  final AppDatabase database;

  Future<List<BankComparisonPeriod>>
  periods() async => BankComparisonMetadata.validate(
    metadata: {
      for (final row in await (database.select(
        database.schemaMetadata,
      )..where((t) => t.key.like('${BankComparisonMetadata.prefix}%'))).get())
        row.key: row.value,
    },
    accountIds: {
      for (final row in await database.select(database.financialAccounts).get())
        row.id,
    },
  );

  Future<BankComparisonPeriod?> latest(String accountId) async =>
      (await periods()).where((p) => p.accountId == accountId).lastOrNull;

  Future<Map<String, String>> sourceIdentities() async {
    final imports = {
      for (final row in await database.select(database.stagedImports).get())
        row.id: jsonEncode([row.source, row.sourceKey]),
    };
    return {
      for (final row in await database.select(database.inboxSuggestions).get())
        row.id: imports[row.stagedImportId]!,
    };
  }

  Future<BankComparisonPeriodPreview> preview(
    BankBalanceSnapshot snapshot,
  ) async {
    final account = await (database.select(
      database.financialAccounts,
    )..where((t) => t.id.equals(snapshot.accountId))).getSingle();
    if (account.status != 0 || account.currency != 'IRR') {
      throw const ValidationError(PersianCopy.bankBalanceStale);
    }
    final prior = await latest(account.id);
    final sources = await sourceIdentities();
    final importSources = {
      for (final row in await database.select(database.stagedImports).get())
        jsonEncode([row.source, row.sourceKey]),
    };
    final rows =
        await (database.select(database.schemaMetadata)..where(
              (t) =>
                  t.key.like('bank_observation_v1:%') |
                  t.key.like('bank_observation_review_v1:%'),
            ))
            .get();
    final observations = <String>{...?prior?.observationIds};
    DateTime? through = prior?.through;
    void capture(Map<String, dynamic> value) {
      final observation = BankBalanceObservation.fromJson(value);
      observations.add(observation.id);
      final time = observation.transactionTime;
      if (observation.accountId == account.id &&
          time != null &&
          (through == null || time.isAfter(through!))) {
        through = time;
      }
    }

    for (final row in rows) {
      final value = jsonDecode(row.value) as Map<String, dynamic>;
      if (row.key.startsWith('bank_observation_v1:')) {
        capture(value);
      } else {
        capture(value['previous'] as Map<String, dynamic>);
        capture(value['snapshot'] as Map<String, dynamic>);
      }
    }
    final period = BankComparisonPeriod(
      accountId: account.id,
      revision: (prior?.revision ?? 0) + 1,
      observationIds: observations,
      inboxIds: {...?prior?.inboxIds, ...sources.keys},
      sourceIdentities: {...?prior?.sourceIdentities, ...importSources},
      through: through?.toUtc(),
    );
    final token = sha256
        .convert(
          utf8.encode(
            jsonEncode({'snapshot': snapshot.token, 'period': period.toJson()}),
          ),
        )
        .toString();
    return BankComparisonPeriodPreview(
      accountName: account.name,
      period: period,
      token: token,
    );
  }

  /// Caller must already hold SQLite writer admission and compare a fresh preview.
  Future<void> append(BankComparisonPeriodPreview preview) async {
    final period = preview.period;
    await database
        .into(database.schemaMetadata)
        .insert(
          SchemaMetadataCompanion.insert(
            key:
                '${BankComparisonMetadata.prefix}${period.accountId}:${period.revision}',
            value: jsonEncode({
              'period': period.toJson(),
              'previousRevision': period.revision - 1,
              'acceptedAt': DateTime.now().toUtc().toIso8601String(),
              'previewToken': preview.token,
            }),
          ),
        );
  }
}
