import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/models/booking_filters.model.dart';
import '../../data/repositories/booking.repository.dart';

/// Asks for the number again (first load, pull to refresh, after a booking
/// changed).
final class BookingCountRequested extends Equatable {
  const BookingCountRequested();

  @override
  List<Object?> get props => [];
}

/// How many bookings match [BookingFilters] (the home "Bookings" stat). Counts
/// in the database; no rows are listed.
class BookingCountBloc extends Bloc<BookingCountRequested, ApiState<int>> {
  BookingCountBloc(this._repository, {required this.filters})
    : super(const ApiState.initial()) {
    on<BookingCountRequested>(_onRequested, transformer: restartable());
  }

  final BookingRepository _repository;
  final BookingFilters filters;

  Future<void> _onRequested(
    BookingCountRequested event,
    Emitter<ApiState<int>> emit,
  ) async {
    emit(ApiState.loading(previousData: state.dataOrNull));
    try {
      final count = await asyncHandler(() => _repository.count(filters));
      emit(ApiState.success(count));
    } on ApiException catch (e) {
      emit(
        ApiState.failure(e.message, error: e, previousData: state.dataOrNull),
      );
    }
  }
}
