import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../bloc/report_user/report_user_cubit.dart';
import '../data/repositories/user_report.repository.dart';

void registerReportsDependencies(GetIt sl) {
  sl.registerLazySingleton<UserReportRepository>(
    () => UserReportRepository(sl<SupabaseClient>()),
  );
  sl.registerFactory<ReportUserCubit>(
    () => ReportUserCubit(sl<UserReportRepository>()),
  );
}
