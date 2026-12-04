import 'package:get_it/get_it.dart';

import '/core/services/location/location.service.dart';
import '/core/services/location/network_location.service.dart';
import '../bloc/customer_location/customer_location_cubit.dart';

void registerCustomerDependencies(GetIt sl) {
  // App-wide: every customer screen reads the same resolved position.
  sl.registerLazySingleton<CustomerLocationCubit>(
    () => CustomerLocationCubit(
      location: sl<LocationService>(),
      network: sl<NetworkLocationService>(),
    ),
  );
}
