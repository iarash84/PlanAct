import 'finance.dart';

/// Groups only proven complete, equal own-account transfer legs. Apply after
/// filters and before counts/pagination; focused history deliberately stays raw.
List<AccountEntry> groupFinanceTransfers(
  Iterable<AccountEntry> filtered,
  Iterable<AccountEntry> all, {
  bool focused = false,
}) {
  final rows = filtered.toList();
  if (focused) return rows;
  final groups = <String, List<AccountEntry>>{};
  for (final entry in all) {
    if (entry.transferGroupId != null &&
        (entry.type == AccountEntryType.transferOut ||
            entry.type == AccountEntryType.transferIn)) {
      groups.putIfAbsent(entry.transferGroupId!.value, () => []).add(entry);
    }
  }
  final emitted = <String>{};
  return rows.where((entry) {
    final group = entry.transferGroupId?.value;
    if (group == null ||
        (entry.type != AccountEntryType.transferOut &&
            entry.type != AccountEntryType.transferIn)) {
      return true;
    }
    final legs = groups[group]!;
    if (legs.length != 2 ||
        legs[0].type == legs[1].type ||
        legs[0].amount != legs[1].amount ||
        legs[0].accountId == legs[1].accountId) {
      return true;
    }
    return emitted.add(group);
  }).toList();
}

(FinancialAccount?, FinancialAccount?)? financeTransferAccounts(
  AccountEntry entry,
  Iterable<AccountEntry> entries,
  Iterable<FinancialAccount> accounts,
) {
  if (entry.transferGroupId == null ||
      (entry.type != AccountEntryType.transferIn &&
          entry.type != AccountEntryType.transferOut)) {
    return null;
  }
  final legs = entries
      .where(
        (e) =>
            e.transferGroupId == entry.transferGroupId &&
            (e.type == AccountEntryType.transferIn ||
                e.type == AccountEntryType.transferOut),
      )
      .toList();
  if (legs.length != 2 ||
      legs[0].type == legs[1].type ||
      legs[0].amount != legs[1].amount ||
      legs[0].accountId == legs[1].accountId) {
    return null;
  }
  final from = legs.singleWhere((e) => e.type == AccountEntryType.transferOut);
  final to = legs.singleWhere((e) => e.type == AccountEntryType.transferIn);
  return (
    accounts.where((a) => a.id == from.accountId).firstOrNull,
    accounts.where((a) => a.id == to.accountId).firstOrNull,
  );
}
