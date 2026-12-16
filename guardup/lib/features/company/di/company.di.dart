import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/services/file_storage/file_storage.service.dart';
import '/core/services/geocoding/timezone.service.dart';
import '/features/auth/bloc/auth_bloc.dart';
import '/features/auth/bloc/auth_event.dart';
import '/features/auth/data/repositories/auth.repository.dart';
import '/features/auth/data/repositories/user.repository.dart';
import '/core/constants/app_constants.dart';
import '/features/blocking/data/repositories/user_block.repository.dart';
import '../bloc/companies/companies_bloc.dart';
import '../bloc/company_details/company_details_bloc.dart';
import '../bloc/company_profile/company_profile_bloc.dart';
import '../data/models/company.model.dart';
import '../data/models/company_filters.model.dart';
import '../data/repositories/company.repository.dart';

void registerCompanyDependencies(GetIt sl) {
  sl.registerLazySingleton<CompanyRepository>(
    () => CompanyRepository(sl<SupabaseClient>()),
  );
  sl.registerFactoryParam<CompaniesBloc, CompanyFilters?, int?>(
    (filters, pageSize) => CompaniesBloc(
      sl<CompanyRepository>(),
      blockChanges: sl<UserBlockRepository>().changes,
      initialFilters: filters ?? CompanyFilters.customerDefault,
      pageSize: pageSize ?? AppConstants.paginationLimit,
    ),
  );
  sl.registerFactoryParam<CompanyDetailsBloc, String, CompanyModel?>(
    (id, preview) => CompanyDetailsBloc(
      sl<CompanyRepository>(),
      companyId: id,
      preview: preview,
    ),
  );
  sl.registerFactory<CompanyProfileBloc>(
    () => CompanyProfileBloc(
      companyRepository: sl<CompanyRepository>(),
      userRepository: sl<UserRepository>(),
      fileStorageService: sl<FileStorageService>(),
      timezoneService: sl<TimezoneService>(),
      getCurrentUserId: () => sl<AuthRepository>().currentUserId,
      onAccountUpdated: () {
        if (sl.isRegistered<AuthBloc>()) {
          sl<AuthBloc>().add(const AuthProfileRefreshRequested());
        }
      },
    ),
  );
}
