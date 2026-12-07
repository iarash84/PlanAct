import 'cloud_backup_contracts.dart';
import 'cloud_operational_state.dart';

/// A decision only: the native coordinator owns admission and durable scheduling.
enum CloudRetryStop {
  notRetryable,
  expired,
  clockReversed,
  serviceDelayTooLong,
}

class CloudRetryDecision {
  const CloudRetryDecision.retry(this.delay) : stop = null;
  const CloudRetryDecision.stop(this.stop) : delay = null;

  final Duration? delay;
  final CloudRetryStop? stop;
}

class CloudRetryPolicy {
  const CloudRetryPolicy();

  static const initialDelay = Duration(seconds: 30);
  static const maximumDelay = Duration(hours: 6);

  /// [previousRetries] is zero for the first failed attempt. Never clamps a
  /// provider's Retry-After downward or schedules at the operation deadline.
  CloudRetryDecision decide({
    required CloudBackupFailure failure,
    required int previousRetries,
    required DateTime startedAt,
    required DateTime now,
  }) {
    if (previousRetries < 0) {
      throw ArgumentError.value(previousRetries, 'previousRetries');
    }
    if (now.isBefore(startedAt)) {
      return const CloudRetryDecision.stop(CloudRetryStop.clockReversed);
    }
    final remaining = cloudOperationLifetime - now.difference(startedAt);
    if (remaining <= Duration.zero) {
      return const CloudRetryDecision.stop(CloudRetryStop.expired);
    }
    if (failure.kind != CloudFailure.temporary &&
        failure.kind != CloudFailure.rateLimited) {
      return const CloudRetryDecision.stop(CloudRetryStop.notRetryable);
    }
    var seconds = initialDelay.inSeconds;
    // Bound the loop independently of untrusted or corrupted retry counters.
    for (
      var i = 0;
      i < previousRetries && seconds < maximumDelay.inSeconds;
      i++
    ) {
      seconds *= 2;
      if (seconds > maximumDelay.inSeconds) seconds = maximumDelay.inSeconds;
    }
    var delay = Duration(seconds: seconds);
    final requested = failure.retryAfter;
    if (requested != null && requested > maximumDelay) {
      return const CloudRetryDecision.stop(CloudRetryStop.serviceDelayTooLong);
    }
    if (requested != null && requested > delay) delay = requested;
    if (delay >= remaining) {
      return const CloudRetryDecision.stop(CloudRetryStop.expired);
    }
    return CloudRetryDecision.retry(delay);
  }
}
