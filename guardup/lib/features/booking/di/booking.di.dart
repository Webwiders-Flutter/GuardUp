import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/config/config.dart';
import '/core/constants/app_constants.dart';
import '/core/services/location/geolocator_location.service.dart';
import '/features/auth/data/repositories/auth.repository.dart';
import '/features/payments/data/services/stripe_payment.service.dart';
import '../bloc/booking_period/booking_period_cubit.dart';
import '../bloc/booking_action/booking_action_cubit.dart';
import '../bloc/booking_details/booking_details_cubit.dart';
import '../bloc/booking_count/booking_count_bloc.dart';
import '../bloc/bookings/bookings_bloc.dart';
import '../bloc/booking_tracking/booking_tracking_cubit.dart';
import '../bloc/location_share_link/location_share_link_cubit.dart';
import '../bloc/location_view_link/location_view_link_cubit.dart';
import '../bloc/location_sharing_resume/location_sharing_resume_cubit.dart';
import '../bloc/shared_location/shared_location_cubit.dart';
import '../data/models/booking_filters.model.dart';
import '../data/repositories/booking.repository.dart';
import '../data/services/live_location_tracker.service.dart';

void registerBookingDependencies(GetIt sl) {
  sl.registerLazySingleton<BookingRepository>(
    () => BookingRepository(sl<SupabaseClient>()),
  );
  sl.registerLazySingleton<LiveLocationTracker>(
    () => LiveLocationTracker(
      location: sl<GeolocatorLocationService>(),
      repository: sl<BookingRepository>(),
    ),
  );
  sl.registerFactoryParam<BookingsBloc, BookingFilters?, int?>(
    (filters, pageSize) => BookingsBloc(
      sl<BookingRepository>(),
      initialFilters: filters ?? const BookingFilters(),
      pageSize: pageSize ?? AppConstants.paginationLimit,
    ),
  );
  sl.registerFactoryParam<BookingCountBloc, BookingFilters, void>(
    (filters, _) => BookingCountBloc(sl<BookingRepository>(), filters: filters),
  );
  sl.registerFactory<BookingActionCubit>(
    () =>
        BookingActionCubit(sl<BookingRepository>(), sl<StripePaymentService>()),
  );
  sl.registerFactory<BookingDetailsCubit>(
    () => BookingDetailsCubit(sl<BookingRepository>()),
  );
  sl.registerFactory<SharedLocationCubit>(
    () => SharedLocationCubit(
      sl<BookingRepository>(),
      location: sl<GeolocatorLocationService>(),
      tracker: sl<LiveLocationTracker>(),
    ),
  );
  sl.registerFactory<BookingTrackingCubit>(
    () => BookingTrackingCubit(sl<BookingRepository>()),
  );
  sl.registerFactory<LocationShareLinkCubit>(
    () => LocationShareLinkCubit(
      sl<BookingRepository>(),
      webBaseUrl: AppEnvironment.config.webBaseUrl,
    ),
  );
  sl.registerFactory<LocationViewLinkCubit>(
    () => LocationViewLinkCubit(
      sl<BookingRepository>(),
      webBaseUrl: AppEnvironment.config.webBaseUrl,
    ),
  );
  sl.registerFactory<LocationSharingResumeCubit>(
    () => LocationSharingResumeCubit(
      sl<BookingRepository>(),
      location: sl<GeolocatorLocationService>(),
      tracker: sl<LiveLocationTracker>(),
      getUserId: () => sl<AuthRepository>().currentUserId,
    ),
  );
  sl.registerFactory<BookingPeriodCubit>(
    () => BookingPeriodCubit(sl<BookingRepository>()),
  );
}
