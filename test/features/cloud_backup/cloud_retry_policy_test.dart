import 'package:flutter_test/flutter_test.dart';
import 'package:planact/features/cloud_backup/application/cloud_backup_contracts.dart';
import 'package:planact/features/cloud_backup/application/cloud_retry_policy.dart';

void main() {
  const policy = CloudRetryPolicy();
  final start = DateTime.utc(2026, 12, 5);
  CloudRetryDecision decide({
    CloudFailure kind = CloudFailure.temporary,
    int retries = 0,
    Duration? retryAfter,
    Duration elapsed = Duration.zero,
  }) => policy.decide(
    failure: CloudBackupFailure(kind, retryAfter: retryAfter),
    previousRetries: retries,
    startedAt: start,
    now: start.add(elapsed),
  );

  test('exponential delay starts at 30 seconds and saturates at six hours', () {
    const expected = [
      30,
      60,
      120,
      240,
      480,
      960,
      1920,
      3840,
      7680,
      15360,
      21600,
    ];
    for (var i = 0; i < expected.length; i++) {
      final result = decide(retries: i);
      expect(result.delay, Duration(seconds: expected[i]));
      expect(result.stop, isNull);
    }
    expect(decide(retries: 1000000000).delay, const Duration(hours: 6));
  });

  test('rate limit honors longer provider wait without shortening backoff', () {
    expect(
      decide(
        kind: CloudFailure.rateLimited,
        retryAfter: const Duration(minutes: 5),
      ).delay,
      const Duration(minutes: 5),
    );
    expect(
      decide(retryAfter: const Duration(seconds: 1)).delay,
      const Duration(seconds: 30),
    );
    expect(
      decide(retryAfter: const Duration(seconds: -1)).delay,
      const Duration(seconds: 30),
    );
    expect(
      decide(retryAfter: const Duration(hours: 6)).delay,
      const Duration(hours: 6),
    );
  });

  test('provider delay beyond cap stops instead of retrying too early', () {
    final result = decide(
      retryAfter: const Duration(hours: 6, microseconds: 1),
    );
    expect(result.stop, CloudRetryStop.serviceDelayTooLong);
    expect(result.delay, isNull);
  });

  for (final kind in CloudFailure.values.where(
    (kind) =>
        kind != CloudFailure.temporary && kind != CloudFailure.rateLimited,
  )) {
    test('${kind.name} never becomes an automatic retry', () {
      final result = decide(kind: kind);
      expect(result.stop, CloudRetryStop.notRetryable);
      expect(result.delay, isNull);
    });
  }

  test('deadline is exclusive including provider requested delay', () {
    expect(
      decide(elapsed: const Duration(hours: 23, minutes: 59, seconds: 29))
          .delay,
      const Duration(seconds: 30),
    );
    expect(
      decide(elapsed: const Duration(hours: 23, minutes: 59, seconds: 30)).stop,
      CloudRetryStop.expired,
    );
    expect(
      decide(elapsed: const Duration(hours: 24)).stop,
      CloudRetryStop.expired,
    );
    expect(
      decide(elapsed: const Duration(days: 2)).stop,
      CloudRetryStop.expired,
    );
    expect(
      decide(
        elapsed: const Duration(hours: 23),
        retryAfter: const Duration(hours: 1),
      ).stop,
      CloudRetryStop.expired,
    );
  });

  test('clock reversal cannot extend operation lifetime', () {
    expect(
      decide(elapsed: const Duration(microseconds: -1)).stop,
      CloudRetryStop.clockReversed,
    );
  });

  test('negative retry counters are rejected', () {
    expect(() => decide(retries: -1), throwsArgumentError);
  });
}
