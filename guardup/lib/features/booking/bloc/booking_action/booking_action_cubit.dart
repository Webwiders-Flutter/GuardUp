import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/constants/app_durations.dart';
import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/core/utils/callback/wait_for_record.dart';
import '/features/payments/data/models/payment_request.model.dart';
import '/features/payments/data/services/payment.service.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/create_booking_request.model.dart';
import '../../data/repositories/booking.repository.dart';

/// Cubit handling single-booking mutations (create and status updates).
class BookingActionCubit extends Cubit<ApiState<BookingModel>> {
  BookingActionCubit(
    this._repository,
    this._paymentService, {
    this.pollInterval = AppDurations.poll,
  }) : super(const ApiState.initial());

  final BookingRepository _repository;
  final PaymentService _paymentService;

  /// Time between two looks for the booking the webhook marks as paid.
  final Duration pollInterval;

  /// Creates a `PAYMENT_PENDING` booking, takes the payment, waits for
  /// the webhook to mark it as paid, and cleans up the pending booking if
  /// checkout is cancelled or fails.
  Future<void> createBooking(CreateBookingRequest request) async {
    emit(const ApiState.loading());
    BookingModel? created;
    try {
      final booking = await asyncHandler(
        () => _repository.createBooking(request),
      );
      created = booking;
      final paymentResult = await asyncHandler(
        () => _paymentService.pay(BookingPayment(booking.id)),
      );

      if (paymentResult.cancelled) {
        await _cleanupPaymentPending(booking.id);
        if (!isClosed) emit(const ApiState.initial());
        return;
      }

      final paid = await waitForRecord(() async {
        final current = await _repository.getDetails(booking.id);
        return current.status.isPaymentPending ? null : current;
      }, interval: pollInterval);

      if (!isClosed) emit(ApiState.success(paid ?? booking));
    } on ApiException catch (e) {
      if (created != null) {
        await _cleanupPaymentPending(created.id);
      }
      if (!isClosed) emit(ApiState.failure(e.message, error: e));
    }
  }

  Future<void> _cleanupPaymentPending(String bookingId) async {
    try {
      await _repository.deletePaymentPendingBooking(bookingId);
    } on Object {
      // Best-effort cleanup; the database removes unpaid bookings after a day.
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
      if (!isClosed) emit(ApiState.success(updated));
    } on ApiException catch (e) {
      if (!isClosed) emit(ApiState.failure(e.message, error: e));
    }
  }

  /// Returns PENDING bookings sharing a guard and overlapping slot with [bookingId].
  Future<List<BookingModel>> getConflictingPendingBookings(String bookingId) =>
      asyncHandler(() => _repository.getConflictingPendingBookings(bookingId));

  void reset() => emit(const ApiState.initial());
}
