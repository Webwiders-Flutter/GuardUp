import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/services/file_storage/file_storage.service.dart';
import '/features/auth/data/repositories/auth.repository.dart';
import '/features/blocking/data/repositories/user_block.repository.dart';
import '/features/payments/data/services/stripe_payment.service.dart';
import '/features/settings/bloc/admin_settings_cubit.dart';
import '../bloc/booked_ad_dates/booked_ad_dates_cubit.dart';
import '../bloc/featured_promotions/featured_promotions_bloc.dart';
import '../bloc/promotion_form/promotion_form_bloc.dart';
import '../bloc/promotions/promotions_bloc.dart';
import '../data/enums/promotion_tab.enum.dart';
import '../data/models/promotion.model.dart';
import '../data/repositories/promotion.repository.dart';

void registerPromotionsDependencies(GetIt sl) {
  sl.registerLazySingleton<PromotionRepository>(
    () => PromotionRepository(sl<SupabaseClient>()),
  );
  sl.registerFactory<FeaturedPromotionsBloc>(
    () => FeaturedPromotionsBloc(
      sl<PromotionRepository>(),
      blockChanges: sl<UserBlockRepository>().changes,
    ),
  );
  sl.registerFactoryParam<BookedAdDatesCubit, String, void>(
    (companyId, _) =>
        BookedAdDatesCubit(sl<PromotionRepository>(), companyId: companyId),
  );
  sl.registerFactoryParam<PromotionsBloc, String, PromotionTab>(
    (companyId, initialTab) => PromotionsBloc(
      sl<PromotionRepository>(),
      companyId: companyId,
      initialTab: initialTab,
    ),
  );
  sl.registerFactoryParam<
    PromotionFormBloc,
    String,
    ({PromotionModel? promotion, PromotionModel? repostOf})
  >(
    (companyId, source) => PromotionFormBloc(
      repository: sl<PromotionRepository>(),
      fileStorageService: sl<FileStorageService>(),
      stripePaymentService: sl<StripePaymentService>(),
      companyId: companyId,
      getCurrentUserId: () => sl<AuthRepository>().currentUserId,
      getAdFee: () => sl<AdminSettingsCubit>().settings.adFee,
      promotion: source.promotion,
      repostOf: source.repostOf,
    ),
  );
}
