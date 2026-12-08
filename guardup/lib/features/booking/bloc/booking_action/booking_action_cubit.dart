import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/create_booking_request.model.dart';
import '../../data/repositories/booking.repository.dart';

/// Cubit handling single-booking mutations (create and status updates).
class BookingActionCubit extends Cubit<ApiState<BookingModel>> {
  BookingActionCubit(this._repository) : super(const ApiState.initial());

  final BookingRepository _repository;

  /// Creates a booking and its scheduled slots.
  Future<void> createBooking(CreateBookingRequest request) async {
    emit(const ApiState.loading());
    try {
      final created = await asyncHandler(
        () => _repository.createBooking(request),
      );
      if (!isClosed) emit(ApiState.success(created));
    } on ApiException catch (e) {
      if (!isClosed) emit(ApiState.failure(e.message, error: e));
    }
  }

  /// Updates the operational status of an existing booking.
  Future<void> updateStatus({
    required String bookingId,
    required BookingStatus status,
    String? rejectionReason,
    String? cancellationReason,
    String? cancelledBy,
  }) async {
    emit(const ApiState.loading());
    try {
      final updated = await asyncHandler(
        () => _repository.updateStatus(
          bookingId: bookingId,
          status: status,
          rejectionReason: rejectionReason,
          cancellationReason: cancellationReason,
          cancelledBy: cancelledBy,
        ),
      );
      emit(ApiState.success(updated));
    } on ApiException catch (e) {
      emit(ApiState.failure(e.message, error: e));
    }
  }

  /// Returns PENDING bookings sharing a guard and overlapping slot with [bookingId].
  Future<List<BookingModel>> getConflictingPendingBookings(String bookingId) =>
      asyncHandler(() => _repository.getConflictingPendingBookings(bookingId));

  void reset() => emit(const ApiState.initial());
}
