import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_constants.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/core/utils/helpers/pagination.helper.dart';
import '/shared/states/pagination.state.dart';
import '../../data/models/promotion.model.dart';
import '../../data/models/promotion_filters.model.dart';
import '../../data/repositories/promotion.repository.dart';
import '../../di/promotion.providers.dart';

/// Paginated admin listing of ads for one [listKey]: one filter chip, optionally
/// for one company.
class PromotionController
    extends AsyncNotifier<PaginationState<PromotionModel>> {
  PromotionController(this.listKey);

  final PromotionListKey listKey;

  PromotionRepository get _repository => ref.read(promotionRepositoryProvider);

  String? _currentSearch;

  PromotionFilters get _filters => PromotionFilters(
    status: listKey.status,
    expired: listKey.expired,
    company: listKey.company,
    search: _currentSearch,
  );

  @override
  FutureOr<PaginationState<PromotionModel>> build() {
    return asyncHandler(
      () => _load(page: 1, pageSize: AppConstants.paginationLimit),
    );
  }

  Future<void> getPaginatedRecords({
    bool forceRefresh = false,
    String? search,
    int page = 1,
    int pageSize = AppConstants.paginationLimit,
  }) async {
    if (search != null) {
      _currentSearch = search.trim();
    }

    final current = state.value;

    // If data is already available for the requested page, skip the API call.
    if (!forceRefresh && current != null) {
      final hasDataForPage = PaginationHelper.hasCachedPage(
        page: page,
        pageSize: pageSize,
        totalCount: current.total,
        totalItems: current.items.length,
      );

      if (hasDataForPage) {
        state = AsyncData(current.copyWith(page: page, pageSize: pageSize));
        return;
      }
    }

    state = const AsyncLoading();

    final result = await AsyncValue.guard(
      () => asyncHandler(
        () => _load(
          page: page,
          pageSize: pageSize,
          previous: page > 1 ? current?.items : null,
        ),
      ),
    );

    if (result.hasError && current != null) {
      state = AsyncData(current.copyWith(hasError: true));
    } else {
      state = result;
    }
  }

  Future<PaginationState<PromotionModel>> _load({
    required int page,
    required int pageSize,
    List<PromotionModel>? previous,
  }) async {
    final result = await _repository.getPaginated(
      page: page,
      pageSize: pageSize,
      filters: _filters,
    );

    return PaginationState<PromotionModel>(
      items: [...?previous, ...result.data],
      page: page,
      pageSize: pageSize,
      total: result.total,
    );
  }
}
