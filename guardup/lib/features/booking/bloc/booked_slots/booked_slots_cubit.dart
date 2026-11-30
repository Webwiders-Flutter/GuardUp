import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/models/booking_slot.model.dart';
import '../../data/repositories/booking.repository.dart';

/// Cubit loading existing [BookingSlotModel]s for selected bodyguards on a date.
class BookedSlotsCubit extends Cubit<ApiState<List<BookingSlotModel>>> {
  BookedSlotsCubit(this._repository) : super(const ApiState.success([]));

  final BookingRepository _repository;

  /// Fetches booked slots for [bodyguardIds] on [date].
  Future<void> loadForDate({
    required List<String> bodyguardIds,
    required DateTime date,
  }) async {
    if (bodyguardIds.isEmpty) {
      emit(const ApiState.success([]));
      return;
    }

    emit(const ApiState.loading());
    try {
      final slots = await asyncHandler(
        () => _repository.getBookedSlotsForDate(
          bodyguardIds: bodyguardIds,
          date: date,
        ),
      );
      emit(ApiState.success(slots));
    } on ApiException catch (e) {
      emit(ApiState.failure(e.message, error: e));
    }
  }

  /// Clears loaded booked slots.
  void clear() => emit(const ApiState.success([]));
}
