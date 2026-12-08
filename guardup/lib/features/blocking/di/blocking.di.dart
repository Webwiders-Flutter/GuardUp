import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/features/booking/data/repositories/booking.repository.dart';
import '../bloc/user_block/user_block_cubit.dart';
import '../data/repositories/user_block.repository.dart';

void registerBlockingDependencies(GetIt sl) {
  sl.registerLazySingleton<UserBlockRepository>(
    () => UserBlockRepository(sl<SupabaseClient>()),
  );
  // The parameter is the signed-in user's id.
  sl.registerFactoryParam<UserBlockCubit, String, void>(
    (userId, _) => UserBlockCubit(
      sl<UserBlockRepository>(),
      sl<BookingRepository>(),
      userId: userId,
    ),
  );
}
