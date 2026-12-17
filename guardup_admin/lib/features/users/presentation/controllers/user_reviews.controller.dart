import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_constants.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/shared/states/pagination.state.dart';
import '../../data/models/review.model.dart';
import '../../data/models/review_filters.model.dart';
import '../../data/repositories/review.repository.dart';
import '../../di/users.providers.dart';

/// Paginated reviews controller scoped to one [reviewsKey].
class UserReviewsController
    extends AsyncNotifier<PaginationState<ReviewModel>> {
  UserReviewsController(this.reviewsKey);

  final UserReviewsKey reviewsKey;

  ReviewRepository get _repository => ref.read(reviewRepositoryProvider);

  @override
  FutureOr<PaginationState<ReviewModel>> build() {
    return asyncHandler(
      () => _load(page: 1, pageSize: AppConstants.paginationLimit),
    );
  }

  Future<void> loadPage({
    int page = 1,
    int pageSize = AppConstants.paginationLimit,
  }) async {
    final current = state.value;
    state = const AsyncLoading();

    final result = await AsyncValue.guard(
      () => asyncHandler(() => _load(page: page, pageSize: pageSize)),
    );

    if (result.hasError && current != null) {
      state = AsyncData(current.copyWith(hasError: true));
    } else {
      state = result;
    }
  }

  Future<PaginationState<ReviewModel>> _load({
    required int page,
    required int pageSize,
  }) async {
    final result = await _repository.getPaginated(
      page: page,
      pageSize: pageSize,
      filters: ReviewFilters(
        bodyguardId: reviewsKey.bodyguardId,
        companyId: reviewsKey.companyId,
        customerId: reviewsKey.customerId,
      ),
    );

    return PaginationState<ReviewModel>(
      items: result.data,
      page: page,
      pageSize: pageSize,
      total: result.total,
    );
  }
}
