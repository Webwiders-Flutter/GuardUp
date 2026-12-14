import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/providers/supabase/supabase.provider.dart';
import '/shared/states/pagination.state.dart';
import '../data/models/ad_run.model.dart';
import '../data/models/promotion.model.dart';
import '../data/models/promotion_filters.model.dart';
import '../data/repositories/promotion.repository.dart';
import '../presentation/controllers/promotion.controller.dart';
import '../presentation/controllers/promotion_form.controller.dart';
import '../presentation/controllers/promotion_status.controller.dart';

final promotionRepositoryProvider = Provider<PromotionRepository>((ref) {
  return PromotionRepository(ref.watch(supabaseClientProvider));
});

/// Admin listing of ads for one filter chip, optionally for one company.
final promotionControllerProvider =
    AsyncNotifierProvider.family<
      PromotionController,
      PaginationState<PromotionModel>,
      PromotionListKey
    >(PromotionController.new);

/// One ad with its company.
final promotionDetailsProvider = FutureProvider.autoDispose
    .family<PromotionModel, String>((ref, promotionId) {
      return ref.read(promotionRepositoryProvider).getDetails(promotionId);
    });

/// The days the ads of a company (`companies.id`) already take.
final companyAdRunsProvider = FutureProvider.autoDispose
    .family<List<AdRun>, String>((ref, companyId) {
      return ref.read(promotionRepositoryProvider).getUnexpiredRuns(companyId);
    });

/// Publishes an ad for a company.
final promotionFormControllerProvider =
    AsyncNotifierProvider.autoDispose<PromotionFormController, void>(
      PromotionFormController.new,
    );

/// Suspends or restores one ad.
final promotionStatusControllerProvider = AsyncNotifierProvider.autoDispose
    .family<PromotionStatusController, void, String>(
      PromotionStatusController.new,
    );
