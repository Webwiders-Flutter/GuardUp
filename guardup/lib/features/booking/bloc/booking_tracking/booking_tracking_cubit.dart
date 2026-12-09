import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/logger/app_logger.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_location_share.model.dart';
import '../../data/repositories/booking.repository.dart';

class BookingTrackingState extends Equatable {
  const BookingTrackingState({
    this.booking = const ApiState.initial(),
    this.shares = const [],
  });

  /// The booking with its guards and customer, for names and photos.
  final ApiState<BookingModel> booking;

  /// The booking's `booking_location_shares` rows, kept live.
  final List<BookingLocationShareModel> shares;

  BookingTrackingState copyWith({
    ApiState<BookingModel>? booking,
    List<BookingLocationShareModel>? shares,
  }) => BookingTrackingState(
    booking: booking ?? this.booking,
    shares: shares ?? this.shares,
  );

  @override
  List<Object?> get props => [booking, shares];
}

/// State of the tracking screen: loads the booking, then streams the rows of
/// its location shares. Closing the cubit (leaving the screen) ends the stream.
class BookingTrackingCubit extends Cubit<BookingTrackingState> {
  BookingTrackingCubit(this._repository) : super(const BookingTrackingState());

  final BookingRepository _repository;
  StreamSubscription<List<BookingLocationShareModel>>? _subscription;

  Future<void> start(String bookingId) async {
    await _subscription?.cancel();
    _subscription = null;
    emit(state.copyWith(booking: const ApiState.loading()));
    try {
      final booking = await asyncHandler(
        () => _repository.getDetails(bookingId),
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          booking: ApiState.success(booking),
          shares: booking.locationShares ?? const [],
        ),
      );
      _subscription = _repository.watchLocationShares(bookingId).listen(
        (shares) {
          if (!isClosed) emit(state.copyWith(shares: shares));
        },
        // The last known positions stay on the map; the stream reconnects
        // by itself.
        onError: (Object error) => AppLogger.w(
          'Tracking stream failed',
          tag: 'Tracking',
          error: error,
        ),
      );
    } on ApiException catch (e) {
      if (!isClosed) {
        emit(state.copyWith(booking: ApiState.failure(e.message, error: e)));
      }
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    return super.close();
  }
}
