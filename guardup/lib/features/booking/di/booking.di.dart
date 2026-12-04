import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/app_constants.dart';
import '../bloc/booked_slots/booked_slots_cubit.dart';
import '../bloc/booking_action/booking_action_cubit.dart';
import '../bloc/booking_details/booking_details_cubit.dart';
import '../bloc/bookings/bookings_bloc.dart';
import '../data/models/booking_filters.model.dart';
import '../data/repositories/booking.repository.dart';

void registerBookingDependencies(GetIt sl) {
  sl.registerLazySingleton<BookingRepository>(
    () => BookingRepository(sl<SupabaseClient>()),
  );
  sl.registerFactoryParam<BookingsBloc, BookingFilters?, int?>(
    (filters, pageSize) => BookingsBloc(
      sl<BookingRepository>(),
      initialFilters: filters ?? const BookingFilters(),
      pageSize: pageSize ?? AppConstants.paginationLimit,
    ),
  );
  sl.registerFactory<BookingActionCubit>(
    () => BookingActionCubit(sl<BookingRepository>()),
  );
  sl.registerFactory<BookingDetailsCubit>(
    () => BookingDetailsCubit(sl<BookingRepository>()),
  );
  sl.registerFactory<BookedSlotsCubit>(
    () => BookedSlotsCubit(sl<BookingRepository>()),
  );
}
