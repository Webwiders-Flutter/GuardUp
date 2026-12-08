import 'dart:async';

import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide LocalStorage;

import '/features/settings/di/settings.di.dart';
import '/core/services/file_storage/file_storage.service.dart';
import '/core/services/file_storage/supabase_file_storage.service.dart';
import '/core/services/local_storage/local_storage.service.dart';
import '/core/services/local_storage/storage.dart';
import '/core/services/location/address_search_service.dart';
import '/core/services/location/current_place.service.dart';
import '/core/services/location/geolocator_location.service.dart';
import '/core/services/location/location.service.dart';
import '/core/services/location/network_location.service.dart';
import '/features/auth/di/auth.di.dart';
import '/features/body_guard/di/body_guard.di.dart';
import '/features/booking/di/booking.di.dart';
import '/features/company/di/company.di.dart';
import '/features/customer/di/customer.di.dart';
import '/features/documents/di/documents.di.dart';
import '/features/legal/di/legal.di.dart';
import '/features/notifications/di/notifications.di.dart';
import '/features/blocking/di/blocking.di.dart';
import '/features/chat/di/chat.di.dart';
import '/features/reports/di/reports.di.dart';
import '/features/notifications/notifications.dart';
import '/features/payments/di/payments.di.dart';
import '/features/promotions/di/promotions.di.dart';
import '/features/saved/di/saved.di.dart';
import '/features/services/di/services.di.dart';
import '/shared/functionalities/connectivity/connectivity.dart';
import '/shared/functionalities/language/language.dart';

/// Global service locator instance.
final sl = GetIt.instance;

/// Initializes application-wide dependencies and registers them with [GetIt].
Future<void> initDependencies() async {
  // ------------------------------------------------------------
  // Storage & Core Services
  // ------------------------------------------------------------
  sl.registerLazySingleton<SupabaseClient>(() => Supabase.instance.client);
  sl.registerLazySingleton<GoTrueClient>(() => sl<SupabaseClient>().auth);
  sl.registerLazySingleton<LocalStorage>(() => PrefsStorageService.instance);
  sl.registerLazySingleton<FileStorageService>(
    () => SupabaseFileStorageService(),
  );
  sl.registerLazySingleton<AddressSearchService>(() => AddressSearchService());
  sl.registerLazySingleton<LocationService>(
    () => const GeolocatorLocationService(),
  );
  sl.registerLazySingleton<NetworkLocationService>(
    () => NetworkLocationService(),
  );
  sl.registerLazySingleton<CurrentPlaceService>(
    () => CurrentPlaceService(
      location: sl<LocationService>(),
      network: sl<NetworkLocationService>(),
      addresses: sl<AddressSearchService>(),
    ),
  );

  // ------------------------------------------------------------
  // Connectivity & Language
  // ------------------------------------------------------------
  sl.registerLazySingleton<ConnectivityService>(
    () => ConnectivityServiceImpl(),
  );
  sl.registerLazySingleton<ConnectivityCubit>(
    () => ConnectivityCubit(service: sl<ConnectivityService>()),
  );
  sl.registerLazySingleton<LanguageCubit>(
    () => LanguageCubit(
      storage: sl<LocalStorage>(),
      onLanguageChanged: (code) =>
          unawaited(sl<UserDeviceCubit>().updateDeviceLanguage(code)),
    ),
  );

  // ------------------------------------------------------------
  // Feature dependencies
  // ------------------------------------------------------------
  registerAdminSettingsDependencies(sl);
  registerAuthDependencies(sl);
  registerServicesDependencies(sl);
  registerDocumentsDependencies(sl);
  registerSavedDependencies(sl);
  registerBodyguardDependencies(sl);
  registerBookingDependencies(sl);
  registerChatDependencies(sl);
  registerBlockingDependencies(sl);
  registerReportsDependencies(sl);
  registerCompanyDependencies(sl);
  registerCustomerDependencies(sl);
  registerPaymentsDependencies(sl);
  registerPromotionsDependencies(sl);
  registerLegalDependencies(sl);
  registerNotificationsDependencies(sl);
  // Session side effects (unread count, device token) run in
  // app/session/session_listener.dart, not here: DI only registers.
}
