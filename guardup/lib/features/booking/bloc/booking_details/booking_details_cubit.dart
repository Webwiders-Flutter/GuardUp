import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/models/booking.model.dart';
import '../../data/repositories/booking.repository.dart';

/// Cubit loading full details for a single booking by ID.
class BookingDetailsCubit extends Cubit<ApiState<BookingModel>> {
  BookingDetailsCubit(this._repository) : super(const ApiState.loading());

  final BookingRepository _repository;

  Future<void> load(String bookingId) async {
    emit(const ApiState.loading());
    try {
      final booking = await asyncHandler(
        () => _repository.getDetails(bookingId),
      );
      emit(ApiState.success(booking));
    } on ApiException catch (e) {
      emit(ApiState.failure(e.message, error: e));
    }
  }
}
