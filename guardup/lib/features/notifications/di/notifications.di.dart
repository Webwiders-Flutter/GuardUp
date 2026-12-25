import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/features/auth/data/repositories/auth.repository.dart';
import '/features/settings/bloc/admin_settings_cubit.dart';
import '../bloc/notifications/notifications_bloc.dart';
import '../bloc/unread_count/unread_notification_count_cubit.dart';
import '../bloc/user_device/user_device_cubit.dart';
import '../data/repositories/notification.repository.dart';
import '../data/repositories/user_device.repository.dart';

void registerNotificationsDependencies(GetIt sl) {
  sl.registerLazySingleton<NotificationRepository>(
    () => NotificationRepository(sl<SupabaseClient>()),
  );
  sl.registerLazySingleton<UserDeviceRepository>(
    () => UserDeviceRepository(sl<SupabaseClient>()),
  );
  sl.registerLazySingleton<UnreadNotificationCountCubit>(
    () => UnreadNotificationCountCubit(
      repository: sl<NotificationRepository>(),
      getShowAds: () => sl<AdminSettingsCubit>().settings.showCompanyAd,
      showAdsChanges: sl<AdminSettingsCubit>().showCompanyAdChanges,
    ),
  );
  sl.registerLazySingleton<UserDeviceCubit>(
    () => UserDeviceCubit(
      repository: sl<UserDeviceRepository>(),
      currentUserId: () => sl<AuthRepository>().currentUserId,
    ),
  );
  sl.registerFactory<NotificationsBloc>(
    () => NotificationsBloc(
      repository: sl<NotificationRepository>(),
      getUserId: () => sl<AuthRepository>().currentUserId ?? '',
      getShowAds: () => sl<AdminSettingsCubit>().settings.showCompanyAd,
      showAdsChanges: sl<AdminSettingsCubit>().showCompanyAdChanges,
      unreadCountCubit: sl<UnreadNotificationCountCubit>(),
    ),
  );
}
