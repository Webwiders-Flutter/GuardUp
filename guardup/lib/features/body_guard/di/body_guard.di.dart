import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/app_constants.dart';
import '/core/services/file_storage/file_storage.service.dart';
import '/core/services/geocoding/current_place.service.dart';
import '/features/auth/bloc/auth_bloc.dart';
import '/features/auth/bloc/auth_event.dart';
import '/features/auth/data/repositories/auth.repository.dart';
import '/features/auth/data/repositories/user.repository.dart';
import '/features/blocking/data/repositories/user_block.repository.dart';
import '/features/saved/saved.dart';
import '/features/services/data/repositories/services.repository.dart';
import '/shared/models/record_owner.model.dart';
import '../bloc/availability/availability_bloc.dart';
import '../bloc/bodyguard_details/bodyguard_details_bloc.dart';
import '../bloc/bodyguards/bodyguards_bloc.dart';
import '../bloc/company_bodyguards/company_bodyguards_bloc.dart';
import '../bloc/guard_profile/guard_profile_bloc.dart';
import '../data/models/body_guard.model.dart';
import '../data/models/bodyguard_filters.model.dart';
import '../data/repositories/availability.repository.dart';
import '../data/repositories/bodyguard.repository.dart';

void registerBodyguardDependencies(GetIt sl) {
  sl.registerLazySingleton<BodyguardRepository>(
    () => BodyguardRepository(sl<SupabaseClient>()),
  );
  sl.registerLazySingleton<AvailabilityRepository>(
    () => AvailabilityRepository(sl<SupabaseClient>()),
  );
  sl.registerFactoryParam<CompanyBodyguardsBloc, String, int?>(
    (companyUserId, pageSize) => CompanyBodyguardsBloc(
      sl<BodyguardRepository>(),
      companyUserId: companyUserId,
      pageSize: pageSize ?? AppConstants.paginationLimit,
    ),
  );
  sl.registerFactoryParam<BodyguardsBloc, BodyguardFilters?, int?>(
    (initialFilters, pageSize) => BodyguardsBloc(
      sl<BodyguardRepository>(),
      blockChanges: sl<UserBlockRepository>().changes,
      savedRepository: sl<SavedRepository>(),
      getCurrentUserId: () => sl<AuthRepository>().currentUserId,
      initialFilters: initialFilters ?? BodyguardFilters.customerDefault,
      pageSize: pageSize ?? AppConstants.paginationLimit,
    ),
  );
  sl.registerFactoryParam<BodyguardDetailsBloc, String, BodyGuardModel?>(
    (bodyguardId, preview) => BodyguardDetailsBloc(
      sl<BodyguardRepository>(),
      savedRepository: sl<SavedRepository>(),
      getCurrentUserId: () => sl<AuthRepository>().currentUserId,
      bodyguardId: bodyguardId,
      preview: preview,
    ),
  );
  sl.registerFactoryParam<AvailabilityBloc, RecordOwner, void>(
    (owner, _) => AvailabilityBloc(sl<AvailabilityRepository>(), owner: owner),
  );
  sl.registerFactoryParam<GuardProfileBloc, RecordOwner, BodyGuardModel?>(
    (owner, preview) => GuardProfileBloc(
      bodyguardRepository: sl<BodyguardRepository>(),
      userRepository: sl<UserRepository>(),
      servicesRepository: sl<ServicesRepository>(),
      availabilityRepository: sl<AvailabilityRepository>(),
      fileStorageService: sl<FileStorageService>(),
      currentPlaceService: sl<CurrentPlaceService>(),
      owner: owner,
      preview: preview,
      getCurrentUserId: () => sl<AuthRepository>().currentUserId,
      onAccountUpdated: () {
        if (sl.isRegistered<AuthBloc>()) {
          sl<AuthBloc>().add(const AuthProfileRefreshRequested());
        }
      },
    ),
  );
}
