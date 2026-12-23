import '/core/constants/app_durations.dart';
import '/core/error/api_exception.dart';
import 'async_callback.handler.dart';

/// Looks up to [attempts] times for what the payment webhook writes a moment
/// after a payment. `null` if [find] has not found it by then.
///
/// A failed look counts as "not there yet": the payment already went through,
/// so it must not be reported as failed.
Future<T?> waitForRecord<T>(
  Future<T?> Function() find, {
  int attempts = 10,
  Duration interval = AppDurations.poll,
}) async {
  for (var attempt = 1; attempt <= attempts; attempt++) {
    try {
      final record = await asyncHandler(find);
      if (record != null) return record;
    } on ApiException {
      // Logged by asyncHandler; look again.
    }
    if (attempt < attempts) await Future<void>.delayed(interval);
  }
  return null;
}
