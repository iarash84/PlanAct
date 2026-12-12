import 'package:planact/core/database/app_database.dart' show AppDatabase;
import 'package:planact/features/finance/data/bank_balance_store.dart';
import 'package:planact/features/finance/data/drift_finance_repository.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';
import 'package:planact/features/finance/domain/finance.dart';
import 'package:planact/features/inbox/domain/inbox.dart';
import 'package:planact/features/inbox/domain/sms_balance_acceptance.dart';

/// Must run within the Inbox caller's writer-admitted transaction.
Future<void> saveSmsBalanceConfirmation(
  AppDatabase database,
  InboxSuggestion item,
  AccountEntry entry,
  SmsBalanceAcceptance? acceptance,
) async {
  final evidence = item.extractedEvidence;
  final amount = evidence?.reportedBalanceAmount;
  if (amount == null) {
    if (acceptance != null) acceptance.validate(item);
    return;
  }
  acceptance?.validate(item);
  final unit = evidence!.reportedBalanceUnit;
  final original = BankBalanceObservation(
    id: item.id.value,
    entryId: entry.id.value,
    accountId: entry.accountId.value,
    irr: unit == null
        ? null
        : amount == 0
        ? 0
        : unit.canonicalIrr(amount),
    sourceAmount: amount,
    sourceUnit: unit?.name,
    transactionTime: evidence.occurredAt,
  );
  final store = BankBalanceStore(database);
  await store.observe(original);
  if (acceptance != null &&
      (acceptance.unit != unit ||
          acceptance.acceptedTime != evidence.occurredAt)) {
    await store.review(
      expected: original,
      accountId: original.accountId,
      sourceAmount: amount,
      sourceUnit: acceptance.unit.name,
      transactionTime: acceptance.acceptedTime,
      active: true,
      entries: await DriftFinanceRepository(database).listEntries(),
    );
  }
}
