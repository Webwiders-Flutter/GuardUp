import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/utils/callback/async_callback.handler.dart';
import '../../data/repositories/booking.repository.dart';
import '../../di/booking.providers.dart';

// TODO(bookings): will remove this. Admin cancel / delete from the details
// panel is temporary; the admin will only view bookings.
/// Cancel / delete actions for one booking (keyed by booking id).
///
/// Loading while a request runs, error with an [ApiException] on failure.
/// On success every bookings listing is refreshed (the booking may move
/// between status tabs) and, after a cancel, the booking's details.
class BookingActionController extends AsyncNotifier<void> {
  BookingActionController(this.bookingId);

  final String bookingId;

  BookingRepository get _repository => ref.read(bookingRepositoryProvider);

  @override
  FutureOr<void> build() {}

  Future<void> cancel(String reason) =>
      _run(() => _repository.cancel(bookingId, reason: reason));

  /// Deletes the booking; its slots cascade.
  Future<void> delete() =>
      _run(() => _repository.delete(bookingId), deleted: true);

  Future<void> _run(
    Future<void> Function() action, {
    bool deleted = false,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => asyncHandler(action));

    if (!state.hasError && ref.mounted) {
      if (!deleted) ref.invalidate(bookingDetailsProvider(bookingId));
      ref.invalidate(bookingControllerProvider);
    }
  }
}
