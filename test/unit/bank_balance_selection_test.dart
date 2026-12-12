import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/finance/domain/bank_balance.dart';

BankBalanceObservation report(
  String id,
  int? amount,
  DateTime? time, {
  bool active = true,
}) => BankBalanceObservation(
  id: id,
  entryId: id,
  accountId: 'account',
  irr: amount,
  sourceAmount: amount ?? 100,
  sourceUnit: amount == null ? null : 'rial',
  transactionTime: time,
  active: active,
);
BankBalanceSnapshot project(List<BankBalanceObservation> observations) =>
    projectBankBalance(
      accountId: 'account',
      observations: observations,
      entries: const [],
      token: 'token',
      activeReconciliation: false,
    );

void main() {
  final time = DateTime.utc(2026, 11, 29, 12);
  test('source time wins over input order; old conflicts do not supersede', () {
    final old = time.subtract(const Duration(days: 1));
    final reports = [
      report('new', 300, time),
      report('old-a', 100, old),
      report('old-b', 200, old),
    ];
    for (final order in [reports, reports.reversed.toList()]) {
      expect(project(order).latest!.irr, 300);
      expect(project(order).ambiguous, isFalse);
    }
  });
  test('equal instant and canonical amount agree irrespective of ordering', () {
    final reports = [report('z', 100, time), report('a', 100, time.toLocal())];
    for (final order in [reports, reports.reversed.toList()]) {
      final snapshot = project(order);
      expect(snapshot.ambiguous, isFalse);
      expect(snapshot.latest!.id, 'a');
      expect(snapshot.canReconcile, isFalse);
      expect(snapshot.reportLinkViolations.keys, unorderedEquals(['a', 'z']));
      expect(snapshot.observations, hasLength(2));
    }
  });
  test('conflicting latest amounts have no chosen winner', () {
    final snapshot = project([report('a', 100, time), report('b', 200, time)]);
    expect(snapshot.latest, isNull);
    expect(snapshot.ambiguous, isTrue);
    expect(snapshot.canReconcile, isFalse);
  });
  test(
    'unknown time or unit blocks reconciliation without receipt inference',
    () {
      for (final incomplete in [
        report('unknown-time', 100, null),
        report('unknown-unit', null, time),
      ]) {
        final snapshot = project([report('known', 200, time), incomplete]);
        expect(snapshot.latest!.irr, 200);
        expect(snapshot.ambiguous, isTrue);
        expect(snapshot.canReconcile, isFalse);
      }
      expect(
        project([
          report('known', 200, time),
          report('inactive', null, null, active: false),
        ]).ambiguous,
        isFalse,
      );
    },
  );
}
