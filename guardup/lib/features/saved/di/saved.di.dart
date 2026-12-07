import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/repositories/saved.repository.dart';

void registerSavedDependencies(GetIt sl) {
  // Singleton on purpose: its `changes` stream syncs every open screen.
  sl.registerLazySingleton<SavedRepository>(
    () => SavedRepository(sl<SupabaseClient>()),
  );
}
