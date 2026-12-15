import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/features/body_guard/data/models/user_availability.model.dart';
import '../../data/models/booking_period.model.dart';
import '../../data/models/booking_range.model.dart';
import '../../data/models/booking_slot.model.dart';
import '../../data/repositories/booking.repository.dart';

/// The weekly availability of each guard, by bodyguard id.
typedef GuardAvailabilities = Map<String, List<UserAvailabilityModel>>;

/// What a booking form needs to know about its guards: the weekly availability
/// and the confirmed bookings in the chosen period.
class BookingPeriodCubit extends Cubit<ApiState<GuardAvailabilities>> {
  BookingPeriodCubit(this._repository) : super(const ApiState.loading());

  final BookingRepository _repository;

  Future<void> loadAvailabilities(List<String> bodyguardIds) async {
    emit(const ApiState.loading());
    try {
      final days = await asyncHandler(
        () => Future.wait([
          for (final id in bodyguardIds) _repository.getWeeklyAvailability(id),
        ]),
      );
      emit(
        ApiState.success({
          for (var i = 0; i < bodyguardIds.length; i++)
            bodyguardIds[i]: days[i],
        }),
      );
    } on ApiException catch (e) {
      emit(ApiState.failure(e.message, error: e));
    }
  }

  /// CONFIRMED slots of the guards that overlap [range]. Throws an
  /// [ApiException] when the check itself fails.
  Future<List<BookingSlotModel>> busyBetween({
    required List<String> bodyguardIds,
    required BookingRange range,
  }) => asyncHandler(
    () => _repository.getBusyBetween(
      bodyguardIds: bodyguardIds,
      start: range.start,
      end: range.end,
    ),
  );

  /// CONFIRMED slots around [period]; match them against its shifts.
  /// Throws an [ApiException] when the check itself fails.
  Future<List<BookingSlotModel>> busyPeriods({
    required List<String> bodyguardIds,
    required BookingPeriod period,
  }) => asyncHandler(
    () =>
        _repository.getBusyPeriods(bodyguardIds: bodyguardIds, period: period),
  );
}
